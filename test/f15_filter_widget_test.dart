// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/seed/dev_seeder.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/transactions_screen.dart';
import 'helpers/screen_harness.dart';

/// F15 L3: panel filter, chip aktif, posisi gulir, dan label Semantics.
Future<(ProviderContainer, AppDatabase)> pumpTransactions(
  WidgetTester tester, {
  String? type,
  String? source,
  double offset = 0,
  bool seed = false,
}) async {
  final db = AppDatabase.memory();
  addTearDown(db.close);
  await db.seedDefaultCategories();
  if (seed) await DevSeeder(db).seedTransactions();

  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      if (type != null) txTypeFilterProvider.overrideWith((ref) => type),
      if (source != null) txSourceFilterProvider.overrideWith((ref) => source),
      txScrollOffsetProvider.overrideWith((ref) => offset),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: TransactionsScreen()),
    ),
  );
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
  expectNoFlutterErrors(tester);
  return (container, db);
}

void main() {
  setUpScreenHarness();

  testWidgets('L15(a): panel filter terbuka, keadaan kosong, lalu tertutup',
      (tester) async {
    await pumpTransactions(tester);

    await tester.tap(find.byKey(const Key('tx-filter')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expectNoFlutterErrors(tester);

    expect(find.text('Lihat 0 transaksi'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Reset'))
          .onPressed,
      isNull,
      reason: 'belum ada filter',
    );

    await tester.tap(find.byTooltip('Tutup panel filter'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expectNoFlutterErrors(tester);

    expect(find.byKey(const Key('filter-lihat')), findsNothing);
  });

  testWidgets('L15(b)/D-70: ringkasan filter satu baris, Reset semua kosongkan',
      (tester) async {
    final (container, _) = await pumpTransactions(
      tester,
      type: TransactionType.outFlow,
      source: TransactionSource.notif,
    );

    // Keluar sudah terlihat di tab; yang dihitung hanya Notifikasi.
    expect(find.byTooltip('Filter, 1 aktif'), findsOneWidget);
    // D-70 #9: tidak ada chip yang dilepas satu per satu.
    expect(find.byType(InputChip), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('tx-filter-summary'))).data,
      'Notifikasi',
    );

    await tester.tap(find.byKey(const Key('tx-filter')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expectNoFlutterErrors(tester);

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Reset'));
    await tester.tap(find.widgetWithText(FilledButton, 'Reset'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expectNoFlutterErrors(tester);
    await tester.ensureVisible(find.byKey(const Key('filter-lihat')));
    await tester.tap(find.byKey(const Key('filter-lihat')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expectNoFlutterErrors(tester);

    expect(container.read(txSourceFilterProvider), isNull);
    expect(container.read(txTypeFilterProvider), isNull);
    expect(find.byKey(const Key('tx-filter-summary')), findsNothing);
  });

  testWidgets('L15(c): posisi gulir dipulihkan saat L3 dibuka dari hasil cari',
      (tester) async {
    await pumpTransactions(tester, seed: true, offset: 420);

    final scrollable = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    );
    expect(scrollable, findsWidgets);
    final position = tester.state<ScrollableState>(scrollable.first).position;
    expect(position.pixels, closeTo(420, 1));
  });

  testWidgets('L15(d): ikon cari dan tombol filter punya label Semantics',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pumpTransactions(tester, source: TransactionSource.notif);

    expect(find.byTooltip('Cari transaksi'), findsOneWidget);
    await tester.tap(find.byTooltip('Cari transaksi'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.bySemanticsLabel('Cari transaksi'), findsAtLeastNWidgets(1));
    expect(
      find.byTooltip('Filter, 1 aktif'),
      findsOneWidget,
    );
    handle.dispose();
  });
}
