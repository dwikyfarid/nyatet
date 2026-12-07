// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/quick_add_screen.dart';
import 'package:drift/drift.dart' show Value;

import 'helpers/screen_harness.dart';

const _admin = AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);

Future<void> _seed(AppDatabase db, {bool cutover = true}) async {
  await db.into(db.goals).insert(GoalsCompanion.insert(
        id: 'g1',
        name: 'Dana darurat',
        targetAmount: 10000000,
        dueDate: const Value(null),
        monthlyAllocation: 0,
        updatedAt: DateTime.utc(2026, 11, 1),
      ));
  if (!cutover) return;
  final pockets = PocketRepository(db, FamilySettingsRepository(db));
  await pockets.startCutover(
    openingBalance: 3000000,
    at: DateTime(2026, 11, 1),
  );
  await pockets.move(
    policy: _admin,
    from: const Unallocated(),
    to: const GoalPocket('g1'),
    amount: 50000,
  );
}

Future<void> _type(WidgetTester t, List<String> keys) async {
  for (final k in keys) {
    await t.tap(find.widgetWithText(OutlinedButton, k));
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpScreenHarness();

  testWidgetsScaled('quick add shows goal pocket option for admin only',
      (t, scale) async {
    await pumpScreen(t, const QuickAddScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    expect(find.text('Dari kantong tujuan'), findsOneWidget);

    // Bukan Keluar: pilihan hilang.
    await t.tap(find.text('▲ Masuk'));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Dari kantong tujuan'), findsNothing);
  });

  testWidgetsScaled('quick add hides goal pocket before cutover',
      (t, scale) async {
    await pumpScreen(t, const QuickAddScreen(),
        textScale: scale,
        seed: false,
        seedExtra: (db) => _seed(db, cutover: false));
    expect(find.text('Dari kantong tujuan'), findsNothing);
  });

  testWidgetsScaled('quick add hides goal pocket for member', (t, scale) async {
    await pumpScreen(t, const QuickAddScreen(),
        textScale: scale,
        seed: false,
        seedExtra: _seed,
        session: const Session(
            email: 'anak@example.com', role: MemberRole.member, name: 'Anak'));
    expect(find.text('Dari kantong tujuan'), findsNothing);
  });

  testWidgets('admin spends from goal pocket; over balance is rejected',
      (t) async {
    final h = await pumpScreen(t, const QuickAddScreen(),
        seed: false, seedExtra: _seed);
    await t.tap(find.byKey(const Key('catat-dari-tujuan')));
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('catat-pilih-tujuan')));
    await settleScreen(t, h);
    await t.tap(find.textContaining('Dana darurat').last);
    await settleScreen(t, h);

    // 100.000 > saldo kantong 50.000 → ditolak dengan pesan.
    await _type(t, ['1', '000', '00']);
    await t.tap(find.text('Simpan transaksi'));
    await settleScreen(t, h);
    expect(find.text('Melebihi saldo kantong tujuan', skipOffstage: false),
        findsOneWidget);
    expect(
        await t.runAsync(() => h.db.select(h.db.transactions).get()), isEmpty);

    // 50.000 muat: tersimpan dengan goalId.
    await _type(t, ['⌫', '⌫', '⌫', '⌫', '⌫', '⌫']);
    await _type(t, ['5', '000', '0']);
    await t.tap(find.text('Simpan transaksi'));
    await t
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(milliseconds: 200));
    final rows = await t.runAsync(() => h.db.select(h.db.transactions).get());
    expect(rows!.single.goalId, 'g1');
    expect(rows.single.type, TransactionType.outFlow);
    expect(rows.single.amount, 50000);
  });
}
