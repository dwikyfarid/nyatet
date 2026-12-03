// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/goals_screen.dart';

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

class _DenyDeposit extends AccessPolicy {
  const _DenyDeposit() : super(email: 'anak@example.com', role: 'member');

  @override
  AccessDecision canDepositToGoal() => const AccessDecision.deny('Tidak boleh');
}

void main() {
  setUpScreenHarness();

  testWidgetsScaled('Tujuan: kartu ringkas, kartu tujuan, tanpa filter',
      (t, scale) async {
    await pumpScreen(t, const GoalsScreen(),
        textScale: scale, seed: false, seedExtra: _seed);

    // Terkumpul 6,2 + 4,5 + 8 + 0 = 18,7 jt; target 10 + 15 + 6 + 5 = 36 jt.
    expect(find.text('Rp 18.700.000'), findsOneWidget);
    expect(find.text('dari target Rp 36.000.000'), findsOneWidget);
    expect(find.text('4 tujuan'), findsOneWidget);

    expect(find.byType(FilterChip), findsNothing);
    expect(find.byType(DropdownButton<Object>), findsNothing);
    expect(find.byTooltip('Buat tujuan'), findsOneWidget);

    // Dana darurat: kurang 3,8 jt, tenggat Des 2026 → 2 bulan → 1,9 jt.
    expect(find.text('Des 2026'), findsOneWidget);
    expect(find.text('Rp 6.200.000 / Rp 10.000.000'), findsOneWidget);
    expect(find.text('62%'), findsOneWidget);
    expect(find.text('Kurang Rp 3.800.000 · perlu Rp 1.900.000/bln'),
        findsOneWidget);
    // Liburan: kurang 10,5 jt, Nov..Mar = 5 bulan → 2,1 jt.
    expect(find.text('Kurang Rp 10.500.000 · perlu Rp 2.100.000/bln'),
        findsOneWidget);
    // Tanpa tenggat: tanpa "perlu".
    expect(find.text('tanpa tenggat'), findsOneWidget);
    expect(find.text('Kurang Rp 5.000.000'), findsOneWidget);

    // Bar netral: warna primary tanpa amber/merah.
    final bar = t.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator).first);
    expect(bar.color, const Color(0xFF39579C));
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

  testWidgetsScaled('Tujuan tercapai: ✓ tercapai tanpa tombol Setor',
      (t, scale) async {
    await pumpScreen(t, const GoalsScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    expect(find.text('✓ tercapai', skipOffstage: false), findsOneWidget);
    expect(find.byKey(const Key('goal-deposit-g3'), skipOffstage: false),
        findsNothing);
    // 3 tujuan belum tercapai → 3 tombol.
    expect(find.text('◆ Setor', skipOffstage: false), findsNWidgets(3));
  });

  testWidgetsScaled('Role tanpa hak setor: tidak ada ◆ Setor',
      (t, scale) async {
    await pumpScreen(t, const GoalsScreen(),
        textScale: scale,
        seed: false,
        seedExtra: _seed,
        overrides: [
          accessPolicyProvider.overrideWithValue(const _DenyDeposit()),
        ]);
    expect(find.text('◆ Setor'), findsNothing);
    expect(find.text('Dana darurat'), findsOneWidget);
  });

  testWidgetsScaled('Ketuk kartu → detail tujuan → ketuk setoran → detail',
      (t, scale) async {
    final h = await pumpScreen(t, const GoalsScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    await t.tap(find.text('Dana darurat'));
    await settleScreen(t, h);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.textContaining('◆ Rp 4.000.000'), findsOneWidget);
    expect(find.textContaining('◆ Rp 2.200.000'), findsOneWidget);

    await t.tap(find.textContaining('◆ Rp 4.000.000'));
    await settleScreen(t, h);
    expect(find.textContaining('No. transaksi'), findsOneWidget);
  });

  testWidgetsScaled('Riwayat detail segar setelah setor', (t, scale) async {
    final h = await pumpScreen(t, const GoalsScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    await t.tap(find.text('Dana darurat'));
    await settleScreen(t, h);
    expect(find.textContaining('◆ Rp 123.000'), findsNothing);
    await t.pageBack();
    await settleScreen(t, h);

    await t.tap(find.byKey(const Key('goal-deposit-g1')));
    await settleScreen(t, h);
    await t.enterText(find.byType(TextField), '123000');
    await t.tap(find.text('Simpan setoran'));
    await settleScreen(t, h);

    await t.tap(find.text('Dana darurat'));
    await settleScreen(t, h);
    expect(find.textContaining('◆ Rp 123.000'), findsOneWidget);
  });

  testWidgetsScaled('Wizard buat tujuan punya tenggat bulan', (t, scale) async {
    final h = await pumpScreen(t, const GoalsScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    await t.tap(find.byTooltip('Buat tujuan'));
    await settleScreen(t, h);
    expect(find.text('Pakai tenggat'), findsOneWidget);
    await t.tap(find.byType(Switch));
    await settleScreen(t, h);
    expect(find.bySemanticsLabel(RegExp('^Tenggat \\(bulan\\): ')),
        findsOneWidget);
  });

  testWidgetsScaled('Tujuan kosong: tidak overflow', (t, scale) async {
    await pumpScreen(t, const GoalsScreen(), textScale: scale, seed: false);
    expect(find.text('Belum ada tujuan'), findsOneWidget);
  });
}
