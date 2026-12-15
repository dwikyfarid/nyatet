// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/ui/screens/allocation_screen.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/income_average.dart';
import 'package:nyatet/ui/providers.dart';
import 'helpers/screen_harness.dart';

Transaction _t(DateTime date, double amount,
    {String type = TransactionType.inFlow, bool deleted = false}) {
  return Transaction(
    id: '${date.microsecondsSinceEpoch}-$amount-$type',
    date: date,
    type: type,
    amount: amount,
    account: '',
    memberEmail: 'bapak@example.com',
    source: TransactionSource.manual,
    isDeleted: deleted,
    createdAt: date.toUtc(),
    updatedAt: date.toUtc(),
    isPrivate: false,
  );
}

void main() {
  final now = DateTime(2026, 12, 7, 10);

  test('median of three months', () {
    final txns = [
      _t(DateTime(2026, 9, 5), 5000000),
      _t(DateTime(2026, 9, 20), 1000000), // sept 6.000.000
      _t(DateTime(2026, 10, 5), 8000000), // okt 8.000.000
      _t(DateTime(2026, 11, 5), 7000000), // nov 7.000.000
    ];
    expect(medianMonthlyIncome(txns, now), 7000000);
  });

  test('uses only the latest three months with data (even count averages)', () {
    final txns = [
      _t(DateTime(2026, 6, 5), 100000000),
      _t(DateTime(2026, 9, 5), 4000000),
      _t(DateTime(2026, 11, 5), 6000000),
    ];
    // Maks 3 bulan terakhir yang punya data: Nov, Sep, Jun -> median 6jt.
    expect(medianMonthlyIncome(txns, now), 6000000);
    expect(
      medianMonthlyIncome(
        [
          _t(DateTime(2026, 10, 5), 4000000),
          _t(DateTime(2026, 11, 5), 6000000)
        ],
        now,
      ),
      5000000,
    );
  });

  test('even count with .5 median rounds to whole rupiah', () {
    final txns = [
      _t(DateTime(2026, 10, 5), 1000001),
      _t(DateTime(2026, 11, 5), 2000000),
    ];
    expect(medianMonthlyIncome(txns, now), 1500001);
  });

  test('null without a full month', () {
    expect(medianMonthlyIncome(const [], now), isNull);
    expect(
      medianMonthlyIncome([_t(DateTime(2026, 12, 1), 9000000)], now),
      isNull,
    );
  });

  test('current month excluded, non-income and deleted ignored', () {
    final txns = [
      _t(DateTime(2026, 12, 1), 9000000),
      _t(DateTime(2026, 11, 3), 3000000),
      _t(DateTime(2026, 11, 4), 500000, type: TransactionType.outFlow),
      _t(DateTime(2026, 10, 4), 900000, deleted: true),
    ];
    expect(medianMonthlyIncome(txns, now), 3000000);
  });

  setUpScreenHarness();

  testWidgetsScaled('allocation screen suggests average income, Pakai saves it',
      (t, scale) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: scale, seed: false, seedExtra: (db) async {
      final repo = TransactionRepository(db);
      for (final (m, amt) in [(9, 5000000.0), (10, 7000000.0)]) {
        await repo.create(
          date: DateTime(2026, m, 5),
          type: TransactionType.inFlow,
          amount: amt,
          memberEmail: 'bapak@example.com',
          source: TransactionSource.manual,
        );
      }
    });
    expect(find.text('Rata-rata pemasukan Rp 6.000.000'), findsOneWidget);

    await t.tap(find.byKey(const Key('alokasi-saran-pakai')));
    await settleScreen(t, h);
    final saved =
        await t.runAsync(() => FamilySettingsRepository(h.db).incomeEstimate());
    expect(saved, 6000000);
    expect(find.text('Rata-rata pemasukan Rp 6.000.000'), findsNothing);
  });

  testWidgetsScaled('active search query does not change the suggestion',
      (t, scale) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: scale, seed: false, seedExtra: (db) async {
      final repo = TransactionRepository(db);
      for (final (m, amt) in [(9, 5000000.0), (10, 7000000.0)]) {
        await repo.create(
          date: DateTime(2026, m, 5),
          type: TransactionType.inFlow,
          amount: amt,
          memberEmail: 'bapak@example.com',
          source: TransactionSource.manual,
        );
      }
    });
    h.container.read(searchQueryProvider.notifier).state = 'tidak-ada-cocok';
    await settleScreen(t, h);
    expect(find.text('Rata-rata pemasukan Rp 6.000.000'), findsOneWidget);
  });

  testWidgetsScaled('no suggestion without a full month', (t, scale) async {
    await pumpScreen(t, const AllocationScreen(),
        textScale: scale, seed: false);
    expect(find.textContaining('Rata-rata pemasukan'), findsNothing);
  });
}
