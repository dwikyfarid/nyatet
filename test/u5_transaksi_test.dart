// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/seed/dev_seeder.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/transaction_service.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/global_search_screen.dart';
import 'package:nyatet/ui/screens/transactions_screen.dart';

import 'helpers/screen_harness.dart';

Transaction _tx(String type, double amount, DateTime date) => Transaction(
      id: '$type$amount',
      date: date,
      type: type,
      amount: amount,
      memberEmail: 'a@b.c',
      source: TransactionSource.manual,
      account: '',
      createdAt: date,
      updatedAt: date,
      isDeleted: false,
      isPrivate: false,
    );

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpScreenHarness();

  test('header hari: Hari ini / Kemarin / tanggal saja', () {
    final now = DateTime(2026, 11, 28, 10);
    expect(
        dayHeaderLabel(DateTime(2026, 11, 28), now: now), 'Hari ini, 28 Nov');
    expect(dayHeaderLabel(DateTime(2026, 11, 27), now: now), 'Kemarin, 27 Nov');
    expect(dayHeaderLabel(DateTime(2026, 11, 26), now: now), '26 Nov');
    expect(dayHeaderLabel(DateTime(2025, 12, 1), now: now), '1 Des 2025');
  });

  test('total harian = masuk − keluar − disisihkan, transfer netral', () {
    final d = DateTime(2026, 11, 27);
    expect(
      dayNet([
        _tx(TransactionType.inFlow, 5000000, d),
        _tx(TransactionType.goalDeposit, 500000, d),
        _tx(TransactionType.outFlow, 150000, d),
        _tx(TransactionType.transfer, 999, d),
      ]),
      4350000,
    );
  });

  test('kata cari dipisah koma', () {
    expect(searchTerms(' makan , , raka'), ['makan', 'raka']);
  });

  test('koma = AND di daftar transaksi', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await DevSeeder(db).seedTransactions();
    final c = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(c.dispose);
    final service = c.read(transactionServiceProvider);
    const admin = AccessPolicy(email: 'bapak@example.com', role: 'admin');
    final one = await service.listVisible(admin, query: 'indomaret');
    final both = await service.listVisible(admin, query: 'indomaret, anak');
    expect(one, isNotEmpty);
    expect(both.length, lessThan(one.length));
    expect(both.every((t) => t.memberEmail.contains('anak')), isTrue);
  });

  testWidgets('daftar dikelompokkan per hari, ketuk total = asal angkanya',
      (t) async {
    t.view.physicalSize = const Size(360 * 3, 760 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await DevSeeder(db).seedTransactions();
    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: TransactionsScreen()),
    ));
    await _settle(t);
    expect(t.takeException(), isNull);
    expect(find.byType(SliverMainAxisGroup), findsWidgets);
    expect(find.textContaining(RegExp(r'^\d+ transaksi$')), findsOneWidget);
    expect(find.byType(InputChip), findsNothing);

    await t.tap(find.byKey(const Key('tx-result-summary')));
    await _settle(t);
    expect(find.textContaining('Keluar · '), findsOneWidget);
    expect(find.text('Buka di Transaksi'), findsNothing);
  });

  testWidgets('0 hasil cari → Cari di semua membuka cari global', (t) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await DevSeeder(db).seedTransactions();
    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: TransactionsScreen()),
    ));
    await _settle(t);
    await t.tap(find.byTooltip('Cari transaksi'));
    await _settle(t);
    await t.enterText(find.byKey(const Key('tx-search')), 'zzzz-tidak-ada');
    await _settle(t);
    await t.tap(find.text('Cari di semua'));
    await _settle(t);
    expect(find.byType(GlobalSearchScreen), findsOneWidget);
  });
}
