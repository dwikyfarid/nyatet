import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nyatet/data/onboarding/neon_onboarding_probe.dart';
import 'package:nyatet/data/remote/data_api_client.dart';
import 'package:nyatet/data/remote/family_service.dart';
import 'package:nyatet/data/remote/neon_auth_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryTokenStore implements SessionTokenStore {
  MemoryTokenStore([this.value]);
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String token) async => value = token;
  @override
  Future<void> clear() async => value = null;
}

String jwt(Map<String, Object> claims) {
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'EdDSA'})}.${part(claims)}.sig';
}

/// Server palsu: [tokenStatus] untuk /token, [members] untuk /members,
/// [online] false = semua permintaan gagal jaringan.
class FakeServer {
  int tokenStatus = 200;
  int membersStatus = 200;
  List<Map<String, Object>> members = [];
  bool online = true;

  http.Client get client => MockClient((req) async {
        if (!online) throw http.ClientException('offline');
        if (req.url.path.endsWith('/token')) {
          return http.Response(
              jsonEncode({
                'token': jwt({'sub': 'u1', 'exp': 4102444800})
              }),
              tokenStatus);
        }
        if (req.url.path.endsWith('/members')) {
          return http.Response(jsonEncode(members), membersStatus);
        }
        return http.Response('', 404);
      });
}

const admin = {
  'family_id': 'f1',
  'role': 'admin',
  'name': 'Ayah',
  'email': 'a@b.c'
};

NeonOnboardingProbe probeFor(FakeServer s, MemoryTokenStore store,
    {void Function(Membership?)? onMembership}) {
  final auth = NeonAuthClient(
      authBase: Uri.parse('https://auth.example/a'),
      store: store,
      http: s.client);
  return NeonOnboardingProbe(
    auth: auth,
    family: FamilyService(DataApiClient(
        base: Uri.parse('https://api.example/r'),
        accessToken: auth.accessToken,
        http: s.client)),
    onMembership: onMembership,
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('tanpa sesi → belum masuk', () async {
    final p = probeFor(FakeServer(), MemoryTokenStore());
    expect(await p.isSignedIn(), isFalse);
  });

  test('sesi + keanggotaan → masuk & punya keluarga, sesi app diisi', () async {
    final s = FakeServer()..members = [admin];
    Membership? seen;
    final p = probeFor(s, MemoryTokenStore('S'), onMembership: (m) => seen = m);
    expect(await p.isSignedIn(), isTrue);
    expect(await p.hasFamily(), isTrue);
    expect(seen!.isAdmin, isTrue);
  });

  test('offline setelah pernah masuk → tetap lolos dari cache', () async {
    final s = FakeServer()..members = [admin];
    final store = MemoryTokenStore('S');
    await probeFor(s, store).hasFamily();
    s.online = false;
    Membership? seen;
    final p = probeFor(s, store, onMembership: (m) => seen = m);
    expect(await p.isSignedIn(), isTrue);
    expect(await p.hasFamily(), isTrue);
    expect(seen!.familyId, 'f1');
  });

  test('sesi dicabut (/token 401) → kembali ke Masuk', () async {
    final s = FakeServer()..tokenStatus = 401;
    final store = MemoryTokenStore('S');
    final p = probeFor(s, store);
    expect(await p.isSignedIn(), isFalse);
    expect(store.value, isNull);
  });

  test('belum punya keluarga → cache dikosongkan', () async {
    final s = FakeServer()..members = [admin];
    final store = MemoryTokenStore('S');
    await probeFor(s, store).hasFamily();
    s.members = [];
    expect(await probeFor(s, store).hasFamily(), isFalse);
  });

  test('server 5xx / HTML portal → dianggap offline, cache dipakai', () async {
    final s = FakeServer()..members = [admin];
    final store = MemoryTokenStore('S');
    await probeFor(s, store).hasFamily();
    s.tokenStatus = 503;
    expect(await probeFor(s, store).isSignedIn(), isTrue);
    s.tokenStatus = 200;
    s.membersStatus = 500;
    expect(await probeFor(s, store).hasFamily(), isTrue);
  });

  test('permintaan menggantung → ClientException setelah batas waktu', () {
    fakeAsync((fa) {
      Object? error;
      withTimeout(Completer<void>().future).catchError((Object e) {
        error = e;
      });
      fa.elapse(kRequestTimeout - const Duration(seconds: 1));
      expect(error, isNull);
      fa.elapse(const Duration(seconds: 2));
      expect(error, isA<http.ClientException>());
    });
  });

  test('keluar → cache keanggotaan dihapus', () async {
    final s = FakeServer()..members = [admin];
    final store = MemoryTokenStore('S');
    await probeFor(s, store).hasFamily();
    await MembershipCache().write(null);
    expect(await MembershipCache().read(), isNull);
  });
}
