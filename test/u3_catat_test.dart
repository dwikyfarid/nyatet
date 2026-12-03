// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/quick_add_screen.dart';
import 'package:nyatet/ui/v2/tokens.dart';
import 'helpers/screen_harness.dart';

Future<void> _font() async {
  final f = File('test/fonts/Roboto-Regular.ttf');
  if (!f.existsSync()) return;
  final loader = FontLoader('Roboto')
    ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  await loader.load();
}

Future<AppDatabase> _pump(WidgetTester tester, {double scale = 1.0}) async {
  tester.view.physicalSize = const Size(360 * 3, 760 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final db = AppDatabase.memory();
  addTearDown(db.close);
  await db.seedDefaultCategories();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        theme: NyatetTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: const QuickAddScreen(),
        ),
      ),
    ),
  );
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
  expectNoFlutterErrors(tester);
  return db;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_font);

  for (final scale in [1.0, 1.3]) {
    testWidgets('U3: text scale $scale — keypad ≥48dp, Simpan terlihat',
        (tester) async {
      await _pump(tester, scale: scale);

      // Keypad ada dan tombolnya ≥48dp.
      final keyOne = find.widgetWithText(OutlinedButton, '1');
      expect(keyOne, findsOneWidget);
      expect(tester.getSize(keyOne).height, greaterThanOrEqualTo(48));

      // Simpan terlihat (keypad + Simpan freeze di bawah).
      expect(find.text('Simpan transaksi'), findsOneWidget);
      expect(find.byKey(const Key('quick-add-amount')), findsOneWidget);

      // Tidak ada keyboard sistem yang muncul saat layar dibuka.
      expect(tester.testTextInput.isVisible, isFalse);
    });
  }

  testWidgets('U3: keypad mengisi nominal dan Simpan menyimpan transaksi',
      (tester) async {
    final db = await _pump(tester);

    for (final k in ['3', '0', '000']) {
      await tester.tap(find.widgetWithText(OutlinedButton, k));
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.text('Rp 30.000'), findsOneWidget);

    await tester.tap(find.text('Simpan transaksi'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expectNoFlutterErrors(tester);

    final rows = await db.select(db.transactions).get();
    expect(rows, hasLength(1));
    expect(rows.single.amount, 30000);
    expect(rows.single.source, 'manual');
  });

  testWidgets(
    'U3 catat 360dp light',
    skip: Platform.isLinux,
    (tester) async {
      await _pump(tester);
      await expectLater(
        find.byType(QuickAddScreen),
        matchesGoldenFile('goldens/u3_catat_light.png'),
      );
    },
  );
}
