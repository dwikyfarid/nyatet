// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/onboarding/onboarding_flow.dart';
import 'package:nyatet/ui/providers.dart';
import 'helpers/screen_harness.dart';

/// P1: transaksi yang disimpan lewat jalur FAB (sama seperti user) harus
/// langsung mengubah angka cockpit — tanpa membuka ulang aplikasi.
void main() {
  setUpScreenHarness();

  testWidgets('P1: simpan dari FAB beranda → angka cockpit berubah',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.seedDefaultCategories();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Gerbang tol diuji di record_gate_test.
          onboardingGateEnabledProvider.overrideWithValue(false),
          databaseProvider.overrideWithValue(db),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SafeArea(child: HomeShell())),
        ),
      ),
    );
    // Pump terbatas: beberapa widget punya indikator animasi berulang.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expectNoFlutterErrors(tester);

    expect(find.textContaining('Rp 0'), findsWidgets);

    await tester.tap(find.byTooltip('Catat'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expectNoFlutterErrors(tester);

    // U3: layar Catat memakai keypad sendiri, bukan TextField nominal.
    for (final k in ['3', '0', '000']) {
      await tester.tap(find.widgetWithText(OutlinedButton, k));
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.tap(find.text('Simpan transaksi'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expectNoFlutterErrors(tester);

    // Angka cockpit langsung memakai data baru (hero sisa kas, nominal penuh).
    final sisa = tester.widget<Text>(find.byKey(const Key('sisa-kas'))).data;
    expect(sisa, contains('30.000'));

    final rows = await db.select(db.transactions).get();
    expect(rows.single.amount, 30000);
  });
}
