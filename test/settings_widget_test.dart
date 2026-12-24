// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/settings_screen.dart';
import 'package:nyatet/config/app_links.dart';
import 'package:nyatet/update/apk_bridge.dart';
import 'package:nyatet/update/github_api.dart';
import 'package:nyatet/update/update_models.dart';
import 'package:nyatet/update/update_service.dart';

class _Offline implements NetworkProbe {
  @override
  Future<bool> isOnline() async => false;
}

class _Online implements NetworkProbe {
  @override
  Future<bool> isOnline() async => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final installed = InstalledVersion(versionName: '0.1.0', versionCode: 1);

  Widget app({required bool updateEnabled, required UpdateService service}) {
    return ProviderScope(
      overrides: [
        updateEnabledProvider.overrideWithValue(updateEnabled),
        installedVersionProvider.overrideWith((ref) async => installed),
        updateServiceProvider.overrideWithValue(service),
      ],
      child: const MaterialApp(home: SettingsScreen()),
    );
  }

  UpdateService service(UpdateStore store, {NetworkProbe? network}) =>
      UpdateService(
        api: GitHubUpdateApi(
          client: MockClient((_) async => http.Response('{}', 404)),
        ),
        bridge: _NoopBridge(),
        installedVersion: () async => installed,
        store: store,
        network: network ?? _Offline(),
      );

  testWidgets('REL-04: build play tidak punya baris "Cek pembaruan"',
      (tester) async {
    await tester.pumpWidget(
      app(updateEnabled: false, service: service(InMemoryUpdateStore())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.text('Versi aplikasi'), findsOneWidget);
    expect(find.text('0.1.0 (1)'), findsOneWidget);
    expect(find.text('Cek pembaruan'), findsNothing);
    expect(find.textContaining('Dicek'), findsNothing);
  });

  testWidgets('REL-03: build sideload menampilkan versi, tombol, dan waktu cek',
      (tester) async {
    final store = InMemoryUpdateStore()
      ..lastCheck = DateTime.now()
      ..snooze = null;
    await tester.pumpWidget(
      app(updateEnabled: true, service: service(store)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cek pembaruan'), findsOneWidget);
    expect(find.textContaining('Dicek'), findsOneWidget);
    expect(find.text('0.1.0 (1)'), findsOneWidget);
  });

  testWidgets(
      'F9/F12: Pengaturan menautkan privasi & hapus data dari konstanta',
      (tester) async {
    await tester.pumpWidget(
      app(updateEnabled: false, service: service(InMemoryUpdateStore())),
    );
    await tester.pumpAndSettle();

    // Berlaku juga di build play: privasi & hapus data bukan fitur update.
    expect(find.text('Kebijakan privasi'), findsOneWidget);
    expect(find.text('Hapus data akun'), findsOneWidget);
    expect(AppLinks.privacyPolicy, isEmpty);
    expect(AppLinks.deleteData, isEmpty);

    // D-45: URL kosong sampai halaman terbit → baris nonaktif dengan alasan.
    expect(find.text('Halaman belum terbit'), findsWidgets);
  });

  testWidgets('Cek update manual selalu memberi jawaban (bukan diam)',
      (tester) async {
    final store = InMemoryUpdateStore();
    await tester.pumpWidget(
      app(
        updateEnabled: true,
        service: service(store, network: _Online()),
      ),
    );
    await tester.pumpAndSettle();

    // Repo belum punya rilis → status upToDate, tetapi user harus melihat hasil.
    await tester.ensureVisible(find.text('Cek pembaruan'));
    await tester.pump();
    await tester.tap(find.text('Cek pembaruan'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Sudah versi terbaru'), findsOneWidget);
  });
}

class _NoopBridge implements ApkBridge {
  @override
  Future<ApkInspection> inspect(String path) async => const ApkInspection(
        packageName: '',
        installedPackageName: '',
        signatureSha256: '',
        installedSignatureSha256: '',
      );

  @override
  Future<bool> openInstaller(String path) async => false;
}
