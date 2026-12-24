import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nyatet/data/remote/data_api_client.dart';
import 'package:nyatet/data/remote/family_service.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/ui/onboarding/invite_member.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/settings_screen.dart';

import 'helpers/screen_harness.dart';

FamilyService service(http.Response Function() res) =>
    FamilyService(DataApiClient(
        base: Uri.parse('https://api.example/r'),
        accessToken: () async => 'JWT',
        http: MockClient((_) async => res())));

void main() {
  setUpScreenHarness();

  testWidgetsScaled('admin: Undang anggota → kode dibagikan', (t, scale) async {
    final shared = <String>[];
    final h = await pumpScreen(t, const SettingsScreen(),
        textScale: scale,
        seed: false,
        neonBackend: true,
        onboardingGate: true,
        session:
            const Session(email: 'a@b.c', role: MemberRole.admin, name: 'Ayah'),
        overrides: [
          familyServiceProvider
              .overrideWithValue(service(() => http.Response('"ABC234"', 200))),
          shareTextProvider.overrideWithValue((text) async => shared.add(text)),
        ]);
    await t.tap(find.text('Undang anggota'));
    await settleScreen(t, h);
    await t.tap(find.text('Buat kode'));
    await settleScreen(t, h);
    expect(shared, isEmpty);
    await t.tap(find.text('Bagikan kode'));
    await settleScreen(t, h);
    expect(
        shared, ['Kode gabung Nyatet: ABC234 (berlaku 7 hari, sekali pakai)']);
  });

  testWidgets('anggota: tidak ada Undang anggota', (t) async {
    await pumpScreen(t, const SettingsScreen(),
        seed: false,
        neonBackend: true,
        session: const Session(
            email: 'c@b.c', role: MemberRole.member, name: 'Adik'));
    expect(find.text('Undang anggota'), findsNothing);
  });

  testWidgets('offline → pesan, tidak membagikan', (t) async {
    final shared = <String>[];
    final h = await pumpScreen(t, const SettingsScreen(),
        seed: false,
        neonBackend: true,
        onboardingGate: true,
        session:
            const Session(email: 'a@b.c', role: MemberRole.admin, name: 'Ayah'),
        overrides: [
          familyServiceProvider.overrideWithValue(
              service(() => throw http.ClientException('off'))),
          shareTextProvider.overrideWithValue((text) async => shared.add(text)),
        ]);
    await t.tap(find.text('Undang anggota'));
    await settleScreen(t, h);
    await t.tap(find.text('Buat kode'));
    await settleScreen(t, h);
    expect(shared, isEmpty);
    expect(find.text('Tidak ada internet. Coba lagi.'), findsOneWidget);
  });

  testWidgets('gerbang mati (rilis tanpa login) → tidak ada Undang anggota',
      (t) async {
    await pumpScreen(t, const SettingsScreen(),
        seed: false,
        neonBackend: true,
        onboardingGate: false,
        session: const Session(
            email: 'a@b.c', role: MemberRole.admin, name: 'Ayah'));
    expect(find.text('Undang anggota'), findsNothing);
  });
}
