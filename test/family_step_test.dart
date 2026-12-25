// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nyatet/data/onboarding/neon_onboarding_probe.dart';
import 'package:nyatet/data/onboarding/onboarding_store.dart';
import 'package:nyatet/data/remote/data_api_client.dart';
import 'package:nyatet/data/remote/family_service.dart';
import 'package:nyatet/data/remote/neon_auth_client.dart';
import 'package:nyatet/data/remote/sign_in_browser.dart';
import 'package:nyatet/ui/onboarding/onboarding_flow.dart';
import 'package:nyatet/ui/providers.dart';

import 'helpers/screen_harness.dart';
import 'helpers/tetes_fixture.dart';

class FakeProbe implements OnboardingProbe {
  bool signedIn = false;
  bool family = false;
  @override
  Future<bool> isSignedIn() async => signedIn;
  @override
  Future<bool> hasFamily() async => family;
  @override
  Future<bool> hasHouseholdSetup() async => true;
  @override
  Future<bool> hasNotificationAccess() async => true;
}

class FakeBrowser implements SignInBrowser {
  final opened = <Uri>[];
  String? verifier;
  @override
  Future<void> open(Uri url) async => opened.add(url);
  @override
  Future<String?> takeVerifier() async {
    final v = verifier;
    verifier = null;
    return v;
  }
}

class MemoryTokenStore implements SessionTokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String token) async => value = token;
  @override
  Future<void> clear() async => value = null;
}

const _home = 'HOME';

Future<HarnessHandle> pump(WidgetTester t, FakeProbe probe,
    {required http.Client server,
    FakeBrowser? browser,
    String? challenge,
    double scale = 1.0}) {
  final auth = NeonAuthClient(
      authBase: Uri.parse('https://auth.example/a'),
      store: MemoryTokenStore(),
      challengeStore: MemoryTokenStore()..value = challenge,
      http: server);
  return pumpScreen(t, const OnboardingFlow(child: Text(_home)),
      textScale: scale,
      seed: false,
      onboardingGate: true,
      neonBackend: true,
      prefs: {
        OnboardingStore.tutorialKey: true
      },
      overrides: [
        onboardingProbeProvider.overrideWithValue(probe),
        neonAuthProvider.overrideWithValue(auth),
        signInBrowserProvider.overrideWithValue(browser ?? FakeBrowser()),
        familyServiceProvider.overrideWithValue(FamilyService(DataApiClient(
            base: Uri.parse('https://api.example/r'),
            accessToken: () async => 'JWT',
            http: server))),
      ]);
}

http.Client serverWith(Map<String, http.Response Function(http.Request)> r) =>
    MockClient((req) async {
      for (final e in r.entries) {
        if (req.url.path.endsWith(e.key)) return e.value(req);
      }
      return http.Response('', 404);
    });

void main() {
  setUpScreenHarness();
  setUpScreenshots();

  Map<String, http.Response Function(http.Request)> signInServer(
          FakeProbe probe) =>
      {
        '/sign-in/social': (_) =>
            http.Response(
                jsonEncode(
                    {'url': 'https://auth.example/init', 'redirect': true}),
                200,
                headers: {
                  'set-cookie': '__Secure-neon-auth.session_challange=C; Path=/'
                }),
        '/get-session': (_) {
          probe.signedIn = true;
          return http.Response(
              jsonEncode({
                'user': {'id': 'u1', 'email': 'a@b.c', 'name': 'Ayah'}
              }),
              200,
              headers: {'set-cookie': '$kSessionCookie=S; Path=/'});
        },
      };

  Future<void> returnToApp(WidgetTester t, HarnessHandle h) async {
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await settleScreen(t, h);
  }

  testWidgetsScaled('Masuk dengan Google → langkah Keluarga', (t, scale) async {
    final probe = FakeProbe();
    final browser = FakeBrowser();
    final h = await pump(t, probe,
        scale: scale,
        browser: browser,
        server: serverWith(signInServer(probe)));
    expect(find.bySemanticsLabel('Langkah 1 dari 5'), findsOneWidget);
    await t.tap(find.text('Masuk dengan Google'));
    await settleScreen(t, h);
    expect(browser.opened.single.toString(), 'https://auth.example/init');
    browser.verifier = 'V';
    await returnToApp(t, h);
    expect(find.bySemanticsLabel('Langkah 2 dari 5'), findsOneWidget);
  });

  testWidgets('app dimatikan saat di browser → login tetap selesai', (t) async {
    final probe = FakeProbe();
    final h = await pump(t, probe,
        browser: FakeBrowser()..verifier = 'V',
        challenge: '__Secure-neon-auth.session_challange=C',
        server: serverWith(signInServer(probe)));
    await settleScreen(t, h);
    expect(find.bySemanticsLabel('Langkah 2 dari 5'), findsOneWidget);
  });

  testWidgets('batal di browser → tetap di Masuk, tombol aktif, tanpa pesan',
      (t) async {
    final probe = FakeProbe();
    final h = await pump(t, probe, server: serverWith(signInServer(probe)));
    await t.tap(find.text('Masuk dengan Google'));
    await settleScreen(t, h);
    await returnToApp(t, h);
    expect(find.bySemanticsLabel('Langkah 1 dari 5'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });

  testWidgetsScaled('Buat keluarga → app terbuka', (t, scale) async {
    final probe = FakeProbe()..signedIn = true;
    final h = await pump(t, probe,
        scale: scale,
        server: serverWith({
          '/rpc/create_family': (req) {
            expect(jsonDecode(req.body),
                {'p_family_name': 'Keluarga Farid', 'p_display_name': 'Ayah'});
            probe.family = true;
            return http.Response('"f1"', 200);
          },
        }));
    await t.tap(find.text('Buat keluarga'));
    await settleScreen(t, h);
    await t.enterText(find.byKey(const Key('keluarga-nama')), 'Keluarga Farid');
    await t.enterText(find.byKey(const Key('keluarga-saya')), 'Ayah');
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('keluarga-lanjut')));
    await settleScreen(t, h);
    expect(find.text(_home), findsOneWidget);
  });

  testWidgets('kode tidak berlaku → pesan, tetap di langkah Keluarga',
      (t) async {
    final h = await pump(t, FakeProbe()..signedIn = true,
        server: serverWith({
          '/rpc/join_family': (_) =>
              http.Response(jsonEncode({'code': 'P0002', 'message': 'x'}), 400),
        }));
    await t.tap(find.text('Gabung'));
    await settleScreen(t, h);
    await t.enterText(find.byKey(const Key('keluarga-kode')), 'abc234');
    await t.enterText(find.byKey(const Key('keluarga-saya')), 'Adik');
    await settleScreen(t, h);
    await snapshot(t, 'kode');
    await t.tap(find.byKey(const Key('keluarga-lanjut')));
    await settleScreen(t, h);
    expect(find.text('Kode tidak berlaku atau sudah dipakai.'), findsOneWidget);
    expect(find.bySemanticsLabel('Langkah 2 dari 5'), findsOneWidget);
  });

  testWidgets('isian kosong → tombol Buat nonaktif', (t) async {
    final h =
        await pump(t, FakeProbe()..signedIn = true, server: serverWith({}));
    await t.tap(find.text('Buat keluarga'));
    await settleScreen(t, h);
    final btn =
        t.widget<FilledButton>(find.byKey(const Key('keluarga-lanjut')));
    expect(btn.onPressed, isNull);
  });

  testWidgets('Ganti akun Google → keanggotaan tersimpan dihapus', (t) async {
    final probe = FakeProbe()..signedIn = true;
    final h = await pump(t, probe, server: serverWith({}));
    await t.runAsync(() => MembershipCache().write(const Membership(
        familyId: 'f0', role: 'admin', name: 'Lama', email: 'x@y.z')));
    probe.signedIn = false;
    await t.tap(find.text('Ganti akun Google'));
    await settleScreen(t, h);
    expect(await t.runAsync(() => MembershipCache().read()), isNull);
    expect(find.bySemanticsLabel('Langkah 1 dari 5'), findsOneWidget);
  });
}
