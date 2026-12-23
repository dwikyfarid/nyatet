// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/cockpit_screen.dart';
import 'package:nyatet/ui/screens/pocket_detail_screen.dart';
import 'package:nyatet/ui/screens/split_screen.dart';
import 'package:nyatet/ui/widgets/pocket_glass.dart';

import 'helpers/screen_harness.dart';

const _admin = AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
const _anak = Session(email: 'anak@example.com', role: 'member', name: 'Anak');
const _on = {ShowAllocationToChildNotifier.prefsKey: true};

Future<void> _txn(
  AppDatabase db,
  String id,
  String cat,
  double amount,
  String who, {
  String? merchant,
}) =>
    db.into(db.transactions).insert(TransactionsCompanion.insert(
          id: id,
          date: DateTime(2026, 11, 20),
          type: 'out',
          amount: amount,
          categoryId: Value(cat),
          merchant: Value(merchant),
          memberEmail: who,
          source: 'manual',
          createdAt: DateTime.now().toUtc(),
          updatedAt: DateTime.now().toUtc(),
        ));

/// Kantong aktif Makan + Jajan; [makanMove] dipindah ke Makan.
Future<void> Function(AppDatabase) _seed({
  double opening = 1000000,
  double makanMove = 0,
  bool extra = false,
}) =>
    (db) async {
      await db.delete(db.categories).go();
      for (final (id, name) in [('makan', 'Makan'), ('jajan', 'Jajan')]) {
        await db.into(db.categories).insert(
              CategoriesCompanion.insert(id: id, name: name, type: 'out'),
            );
      }
      await db.into(db.budgets).insert(BudgetsCompanion.insert(
            id: 'makan-2026-11',
            month: '2026-11',
            categoryId: 'makan',
            type: const Value(BudgetType.allocation),
            allocatedAmount: const Value(300000),
          ));
      final repo = PocketRepository(db, FamilySettingsRepository(db));
      await repo.startCutover(openingBalance: opening, at: DateTime(2020));
      if (makanMove > 0) {
        await repo.moveMany(_admin, {const CategoryPocket('makan'): makanMove});
      }
      if (extra) {
        await _txn(db, 'a1', 'makan', 20000, 'bapak@example.com',
            merchant: 'Milik bapak');
        await _txn(db, 'a2', 'makan', 10000, 'anak@example.com',
            merchant: 'Milik anak');
      }
    };

void main() {
  setUpScreenHarness();

  testWidgetsScaled('unallocated > 0 shows water card + Bagi, opens split',
      (t, s) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        textScale: s, seed: false, seedExtra: _seed());
    expect(find.byKey(const Key('total-kas')), findsOneWidget);
    expect(find.text('Rp 1.000.000'), findsWidgets);
    final card =
        t.widget<UnallocatedWaterCard>(find.byType(UnallocatedWaterCard));
    expect(card.minus, isFalse);
    expect(card.ratio, 1.0);
    await t.tap(find.byKey(const Key('bagi')));
    await settleScreen(t, h);
    expect(find.byType(SplitScreen), findsOneWidget);
  });

  testWidgetsScaled('negative unallocated is red and opens move from a pocket',
      (t, s) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        textScale: s,
        seed: false,
        seedExtra: _seed(opening: 100000, makanMove: 300000));
    final card =
        t.widget<UnallocatedWaterCard>(find.byType(UnallocatedWaterCard));
    expect(card.minus, isTrue);
    expect(find.byKey(const Key('bagi')), findsNothing);
    expect(find.text('Minus — pindahkan dari kantong'), findsOneWidget);
    expect(find.text('-Rp 200.000'), findsOneWidget);
    await t.tap(find.byKey(const Key('belum-dibagi')));
    await settleScreen(t, h);
    final sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);
    await t.tap(find.descendant(of: sheet, matching: find.text('Makan')));
    await settleScreen(t, h);
    final split = t.widget<SplitScreen>(find.byType(SplitScreen));
    expect(split.from, const CategoryPocket('makan'));
  });

  testWidgetsScaled('negative pocket red', (t, s) async {
    await pumpScreen(t, const CockpitScreen(), textScale: s, seed: false,
        seedExtra: (db) async {
      await _seed()(db);
      await _txn(db, 'x', 'jajan', 50000, 'bapak@example.com');
    });
    expect(find.text('MINUS'), findsOneWidget);
    expect(find.textContaining('−50 rb'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Jajan, sisa -Rp 50\.000.*Minus$')),
        findsOneWidget);
  });

  testWidgetsScaled('pocket at 20% amber', (t, s) async {
    await pumpScreen(t, const CockpitScreen(),
        textScale: s, seed: false, seedExtra: _seed(makanMove: 60000));
    expect(find.text('HAMPIR'), findsOneWidget);
    expect(
        find.bySemanticsLabel(
            'Makan, sisa Rp 60.000 dari alokasi Rp 300.000, Hampir habis'),
        findsOneWidget);
  });

  testWidgets('pocket above 20% is neutral with status text', (t) async {
    await pumpScreen(t, const CockpitScreen(),
        seed: false, seedExtra: _seed(makanMove: 61000));
    expect(
        find.bySemanticsLabel(
            'Makan, sisa Rp 61.000 dari alokasi Rp 300.000, Aman'),
        findsOneWidget);
    expect(find.text('HAMPIR'), findsNothing);
  });

  testWidgetsScaled('tap pocket shows its transactions and moves',
      (t, s) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        textScale: s, seed: false, seedExtra: (db) async {
      await _seed(makanMove: 300000, extra: true)(db);
    });
    await t.tap(find.text('Makan'));
    await settleScreen(t, h);
    await t.tap(find.text('Riwayat'));
    await settleScreen(t, h);
    expect(find.byType(PocketDetailScreen), findsOneWidget);
    expect(find.text('Milik bapak'), findsOneWidget);
    expect(find.text('Milik anak'), findsOneWidget);
    expect(find.text('Pindah dari Belum dibagi'), findsOneWidget);
  });

  testWidgetsScaled('child without switch sees no pockets', (t, s) async {
    await pumpScreen(t, const CockpitScreen(),
        textScale: s,
        seed: false,
        session: _anak,
        seedExtra: _seed(makanMove: 300000));
    expect(find.textContaining('Total kas'), findsNothing);
    expect(find.text('Belum dibagi'), findsNothing);
    expect(find.text('Makan'), findsNothing);
  });

  testWidgetsScaled('child with switch sees pockets but not other rows',
      (t, s) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        textScale: s,
        seed: false,
        session: _anak,
        prefs: _on,
        seedExtra: _seed(makanMove: 300000, extra: true));
    expect(find.textContaining('Total kas'), findsOneWidget);
    expect(find.text('Makan'), findsOneWidget);
    await t.tap(find.text('Makan'));
    await settleScreen(t, h);
    await t.tap(find.text('Riwayat'));
    await settleScreen(t, h);
    expect(find.text('Milik anak'), findsOneWidget);
    expect(find.text('Milik bapak'), findsNothing);
    expect(find.text('Pindahkan'), findsNothing);
  });

  testWidgets('member sees pockets when the synced family setting is on',
      (t) async {
    await pumpScreen(t, const CockpitScreen(), seed: false, session: _anak,
        seedExtra: (db) async {
      await _seed(makanMove: 300000)(db);
      await FamilySettingsRepository(db).save(showPocketsToMembers: true);
    });
    expect(find.textContaining('Total kas'), findsOneWidget);
    expect(find.text('Makan'), findsOneWidget);
  });

  testWidgets('Total kas sheet counts transactions since cutover', (t) async {
    await pumpScreen(t, const CockpitScreen(),
        seed: false, seedExtra: _seed(makanMove: 300000, extra: true));
    await t.tap(find.byKey(const Key('total-kas-tap')));
    await t.pumpAndSettle();
    // Rentang sejak awal kantong, bukan bulan terpilih.
    expect(find.text('Total kas · saat ini'), findsOneWidget);
    expect(find.text('2 transaksi · sejak awal pemakaian kantong'),
        findsOneWidget);
    expect(find.textContaining('2 transaksi'), findsOneWidget);
    expect(find.text('Milik bapak'), findsOneWidget);
    expect(find.text('Milik anak'), findsOneWidget);
  });

  testWidgets('Total kas sheet load failure shows a snackbar', (t) async {
    await pumpScreen(t, const CockpitScreen(),
        seed: false,
        seedExtra: _seed(),
        overrides: [
          totalKasActivityProvider.overrideWith((ref) => Future.error('boom')),
        ]);
    await t.tap(find.byKey(const Key('total-kas-tap')));
    await t.pumpAndSettle();
    expect(find.text('Rincian Total kas gagal dimuat: boom'), findsOneWidget);
  });

  testWidgets('member with switch off sees legacy own-summary content',
      (t) async {
    await pumpScreen(t, const CockpitScreen(),
        seed: false, session: _anak, seedExtra: _seed(makanMove: 300000));
    expect(find.byKey(const Key('sisa-kas')), findsOneWidget);
    expect(find.textContaining('Total kas'), findsNothing);
    expect(find.text('Makan'), findsNothing);
  });

  testWidgets('cutover loading shows skeleton', (t) async {
    final never = Completer<DateTime?>();
    await pumpScreen(t, const CockpitScreen(),
        seed: false,
        overrides: [cutoverProvider.overrideWith((ref) => never.future)]);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('cutover error shows error banner', (t) async {
    await pumpScreen(t, const CockpitScreen(), seed: false, overrides: [
      cutoverProvider.overrideWith((ref) => Future.error('boom')),
    ]);
    await t.pump();
    await t.pump();
    expect(find.textContaining('Data belum bisa dimuat: boom'), findsOneWidget);
  });
}
