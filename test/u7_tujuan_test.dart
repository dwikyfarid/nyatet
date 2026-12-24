// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/allocation_repository.dart';
import 'package:nyatet/domain/report_service.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/ui/screens/goals_screen.dart';
import 'package:nyatet/ui/widgets/transaction_detail.dart';

import 'helpers/screen_harness.dart';

/// Empat tujuan tetap (now = 28 Nov 2026).
Future<void> _seed(AppDatabase db) async {
  final repo = TransactionRepository(db);
  Future<void> goal(String id, String name, double target, DateTime? due,
      List<double> deposits) async {
    await db.into(db.goals).insert(GoalsCompanion.insert(
          id: id,
          name: name,
          targetAmount: target,
          dueDate: Value(due),
          monthlyAllocation: 0,
          updatedAt: DateTime.utc(2026, 11, 1),
        ));
    for (final d in deposits) {
      await repo.create(
        date: DateTime(2026, 11, 10, 9, 41),
        type: TransactionType.goalDeposit,
        amount: d,
        memberEmail: 'bapak@example.com',
        source: TransactionSource.manual,
        goalId: id,
      );
    }
  }

  await goal('g1', 'Dana darurat', 10000000, DateTime(2026, 12, 1),
      [4000000, 2200000]);
  await goal(
      'g2', 'Liburan Lebaran', 15000000, DateTime(2027, 3, 1), [4500000]);
  await goal('g3', 'Sekolah Adik', 6000000, DateTime(2026, 10, 1), [8000000]);
  await goal('g4', 'Tabungan haji', 5000000, null, []);
}

void main() {
  setUpScreenHarness();

  testWidgetsScaled('Tujuan: total dan kartu tujuan', (t, scale) async {
    await pumpScreen(t, const GoalsScreen(),
        textScale: scale, seed: false, seedExtra: _seed);

    // Terkumpul 6,2 + 4,5 + 8 + 0 = 18,7 jt; target 10 + 15 + 6 + 5 = 36 jt.
    expect(find.text('Rp 18.700.000'), findsOneWidget);
    expect(find.text('dari Rp 36.000.000'), findsOneWidget);
    expect(find.byTooltip('Tambah impian'), findsOneWidget);

    expect(find.text('62%'), findsOneWidget);
    expect(find.text('Kurang Rp 3.800.000'), findsOneWidget);
    expect(
        find.text('Kurang Rp 10.500.000', skipOffstage: false), findsOneWidget);
  });

  testWidgetsScaled('Detail tujuan: tenggat dan perlu per bulan',
      (t, scale) async {
    // Dana darurat: kurang 3,8 jt, tenggat Des 2026 → 2 bulan → 1,9 jt.
    await pumpScreen(t, const GoalDetailScreen(goalId: 'g1'),
        textScale: scale, seed: false, seedExtra: _seed);
    expect(find.text('Des 2026'), findsOneWidget);
    expect(find.text('Rp 6.200.000'), findsOneWidget);
    expect(find.text('Kurang Rp 3.800.000 dari Rp 10.000.000'), findsOneWidget);
    expect(find.text('Perlu Rp 1.900.000 per bulan'), findsOneWidget);
    // Tanpa nominal timba: tanpa tombol timba.
    expect(find.byKey(const Key('wish-timba')), findsNothing);
  });

  testWidgetsScaled('Detail tujuan tanpa tenggat', (t, scale) async {
    await pumpScreen(t, const GoalDetailScreen(goalId: 'g4'),
        textScale: scale, seed: false, seedExtra: _seed);
    expect(find.text('tanpa tenggat'), findsOneWidget);
    expect(find.textContaining('per bulan'), findsNothing);
    expect(find.text('Belum ada timba', skipOffstage: false), findsOneWidget);
  });

  testWidgetsScaled('Tujuan: urutan belum tercapai dulu, tercapai terakhir',
      (t, scale) async {
    await pumpScreen(t, const GoalsScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    double y(String name) =>
        t.getTopLeft(find.text(name, skipOffstage: false)).dy;
    expect(y('Dana darurat'), lessThan(y('Liburan Lebaran')));
    expect(y('Liburan Lebaran'), lessThan(y('Tabungan haji')));
    expect(y('Tabungan haji'), lessThan(y('Sekolah Adik')));
  });

  testWidgetsScaled('Tujuan tercapai: Tercapai!, tanpa tombol Setor',
      (t, scale) async {
    await pumpScreen(t, const GoalsScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    expect(find.text('Tercapai!', skipOffstage: false), findsOneWidget);
    expect(find.text('◆ Setor', skipOffstage: false), findsNothing);
    expect(find.byKey(const Key('goal-deposit-g1'), skipOffstage: false),
        findsNothing);
  });

  testWidgetsScaled('Ketuk kartu → detail tujuan → ketuk setoran → detail',
      (t, scale) async {
    final h = await pumpScreen(t, const GoalsScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    await t.tap(find.text('Dana darurat'));
    await settleScreen(t, h);
    await t.scrollUntilVisible(find.text('+Rp 2.200.000'), 200,
        scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(find.text('+Rp 4.000.000'));
    await settleScreen(t, h);

    await t.tap(find.text('+Rp 4.000.000'));
    await settleScreen(t, h);
    expect(find.byType(TransactionDetailScreen), findsOneWidget);
  });

  testWidgetsScaled('Form impian: ritme mingguan tersimpan + padanan bulan',
      (t, scale) async {
    final h = await pumpScreen(t, const GoalsScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    await t.tap(find.byTooltip('Tambah impian'));
    await settleScreen(t, h);
    await t.enterText(find.byKey(const Key('wish-name')), 'Sepeda');
    await t.enterText(find.byKey(const Key('wish-price')), '6000000');
    await t.ensureVisible(find.byKey(const Key('wish-rhythm-Minggu')));
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('wish-rhythm-Minggu')));
    await settleScreen(t, h);
    await t.enterText(find.byKey(const Key('wish-rhythm-amount')), '100000');
    await settleScreen(t, h);
    expect(find.text('60 minggu lagi (± 1 tahun 2 bulan)'), findsOneWidget);
    expect(
        find.bySemanticsLabel(RegExp('^Tercapai: Jan 2028')), findsOneWidget);
    await t.tap(find.byKey(const Key('wish-save')));
    await settleScreen(t, h);
    final g = await (h.db.select(h.db.goals)
          ..where((g) => g.name.equals('Sepeda')))
        .getSingle();
    expect(g.rhythm, 'weekly');
    expect(g.rhythmAmount, 100000);
    expect(g.monthlyAllocation, 433334);
  });

  testWidgetsScaled('Tujuan kosong: tidak overflow', (t, scale) async {
    await pumpScreen(t, const GoalsScreen(), textScale: scale, seed: false);
    expect(find.text('Mau nabung buat apa?'), findsOneWidget);
  });

  testWidgetsScaled('goal progress equals goal pocket balance',
      (t, scale) async {
    await pumpScreen(t, const GoalsScreen(), textScale: scale, seed: false,
        seedExtra: (db) async {
      await _seed(db);
      final pockets = PocketRepository(db, FamilySettingsRepository(db));
      // Total kas diketik sudah termasuk tabungan tujuan lama (6,2 jt).
      await pockets.startCutover(
        openingBalance: 10000000,
        at: DateTime(2026, 11, 20),
      );
      await pockets.move(
        policy: const AccessPolicy(
            email: 'bapak@example.com', role: MemberRole.admin),
        from: const Unallocated(),
        to: const GoalPocket('g1'),
        amount: 500000,
      );
    });
    // Setoran lama g1 (6,2 jt) terbawa + 0,5 jt dibagi = 6,7 jt.
    expect(find.text('67%'), findsOneWidget);
    expect(find.text('Kurang Rp 3.300.000'), findsOneWidget);
  });

  test('goal history lists legacy rows and out rows with the goal id',
      () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.seedDefaultCategories();
    await _seed(db);
    final repo = TransactionRepository(db);
    await repo.create(
      date: DateTime(2026, 11, 15, 9),
      type: TransactionType.outFlow,
      amount: 300000,
      memberEmail: 'bapak@example.com',
      source: TransactionSource.manual,
      goalId: 'g1',
    );
    // Pengeluaran biasa tanpa goalId tidak ikut.
    await repo.create(
      date: DateTime(2026, 11, 16, 9),
      type: TransactionType.outFlow,
      amount: 1000,
      memberEmail: 'bapak@example.com',
      source: TransactionSource.manual,
    );
    final settings = FamilySettingsRepository(db);
    final alloc = AllocationRepository(
        db, ReportService(db), PocketRepository(db, settings), settings);
    const admin =
        AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
    final rows = await alloc.goalTransactions(admin, 'g1');
    expect(rows.first.amount, 300000);
    expect(rows.map((t) => t.amount).toSet(), {300000, 2200000, 4000000});
    expect(rows, hasLength(3));
    expect(rows.first.type, TransactionType.outFlow);
    // Anggota hanya melihat miliknya sendiri.
    const anak =
        AccessPolicy(email: 'anak@example.com', role: MemberRole.member);
    expect(await alloc.goalTransactions(anak, 'g1'), isEmpty);
  });
}
