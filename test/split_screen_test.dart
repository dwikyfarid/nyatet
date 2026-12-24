// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/quick_add_screen.dart';
import 'package:nyatet/ui/screens/split_screen.dart';

import 'helpers/screen_harness.dart';

Future<void> _seed(AppDatabase db, {bool cutover = true}) async {
  await db.delete(db.categories).go();
  for (final (id, name) in [('makan', 'Makan'), ('jajan', 'Jajan')]) {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(id: id, name: name, type: 'out'),
        );
  }
  await db.into(db.budgets).insert(
        BudgetsCompanion.insert(
          id: 'makan-2026-11',
          month: '2026-11',
          categoryId: 'makan',
          type: const Value(BudgetType.allocation),
          allocatedAmount: const Value(300000),
        ),
      );
  if (cutover) {
    await PocketRepository(db, FamilySettingsRepository(db))
        .startCutover(openingBalance: 1000000, at: DateTime(2020));
  }
}

Future<void> _tap(WidgetTester t, String text) async {
  await t.tap(find.widgetWithText(OutlinedButton, text));
  await t.pump(const Duration(milliseconds: 50));
}

FilledButton _simpan(WidgetTester t) =>
    t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Simpan'));

class _ThrowingCutoverSettings extends FamilySettingsRepository {
  _ThrowingCutoverSettings(super.db);

  @override
  Future<DateTime?> cutover() => throw StateError('boom');
}

void main() {
  setUpScreenHarness();

  testWidgetsScaled('prefilled from suggestedSplit', (t, scale) async {
    await pumpScreen(t, const SplitScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    expect(find.text('Rp 300.000'), findsOneWidget); // Makan terisi usulan
    expect(find.text('Rp 700.000'), findsOneWidget); // sisa Belum dibagi
    expect(_simpan(t).onPressed, isNotNull);
  });

  testWidgets('Simpan disabled when total > available', (t) async {
    await pumpScreen(t, const SplitScreen(), seed: false, seedExtra: _seed);
    // Baris pertama terpilih; tambahkan nominal besar.
    for (final k in ['9', '000', '000']) {
      await _tap(t, k);
    }
    expect(find.text('Melebihi saldo'), findsOneWidget);
    expect(_simpan(t).onPressed, isNull);
  });

  testWidgets('Simpan menyimpan pembagian ke kantong', (t) async {
    final h =
        await pumpScreen(t, const SplitScreen(), seed: false, seedExtra: _seed);
    await t.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await settleScreen(t, h);
    final b = await t.runAsync(() => h.container
        .read(pocketRepositoryProvider)
        .balances(h.container.read(accessPolicyProvider)));
    expect(b!.byPocket[const CategoryPocket('makan')], 300000);
    expect(b.unallocated, 700000);
  });

  Future<void> income(WidgetTester t) async {
    await tapDigits(t, ['5', '000']);
    await t.tap(find.byKey(const Key('catat-jenis-Masuk')));
    await t.pump(const Duration(milliseconds: 50));
    await holdToSave(t);
  }

  testWidgets('admin income opens split', (t) async {
    final h = await pumpScreen(t, const QuickAddScreen(),
        seed: false, seedExtra: _seed);
    await income(t);
    await settleScreen(t, h);
    expect(find.byType(SplitScreen), findsOneWidget);
  });

  testWidgets('split step throws after save: screen pops, one transaction',
      (t) async {
    late AppDatabase db;
    final h = await pumpScreen(
      t,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const QuickAddScreen()),
            ),
            child: const Text('buka'),
          ),
        ),
      ),
      seed: false,
      seedExtra: (d) async {
        db = d;
        await _seed(d);
      },
      overrides: [
        familySettingsProvider
            .overrideWith((ref) => _ThrowingCutoverSettings(db)),
      ],
    );
    await t.tap(find.text('buka'));
    await settleScreen(t, h);
    expect(find.byType(QuickAddScreen), findsOneWidget);
    await income(t);
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('glek')), warnIfMissed: false);
    await settleScreen(t, h);
    expect(find.byType(QuickAddScreen), findsNothing);
    expect(find.textContaining('Gagal menyimpan'), findsNothing);
    final n = await t
        .runAsync(() => db.select(db.transactions).get().then((r) => r.length));
    expect(n, 1);
  });

  testWidgets('income without cutover does not open split', (t) async {
    final h = await pumpScreen(t, const QuickAddScreen(),
        seed: false, seedExtra: (db) => _seed(db, cutover: false));
    await income(t);
    await settleScreen(t, h);
    expect(find.byType(SplitScreen), findsNothing);
  });

  testWidgets('member income does not open split', (t) async {
    final h = await pumpScreen(
      t,
      const QuickAddScreen(),
      seed: false,
      seedExtra: _seed,
      session: const Session(
          email: 'ibu@example.com', role: MemberRole.member, name: 'Ibu'),
    );
    await income(t);
    await settleScreen(t, h);
    expect(find.byType(SplitScreen), findsNothing);
  });

  testWidgets('move between pockets closes negative', (t) async {
    final h = await pumpScreen(
      t,
      const SplitScreen(from: CategoryPocket('makan')),
      seed: false,
      seedExtra: (db) async {
        await _seed(db);
        final repo = PocketRepository(db, FamilySettingsRepository(db));
        const admin =
            AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
        await repo.moveMany(admin, {const CategoryPocket('makan'): 300000});
        await db.into(db.transactions).insert(TransactionsCompanion.insert(
              id: 'x1',
              date: DateTime(2026, 11, 20),
              type: 'out',
              amount: 50000,
              categoryId: const Value('jajan'),
              memberEmail: 'bapak@example.com',
              source: 'manual',
              createdAt: DateTime.now().toUtc(),
              updatedAt: DateTime.now().toUtc(),
            ));
      },
    );
    await t.tap(find.byKey(const Key('split-row-cat:jajan')));
    await _tap(t, '5');
    await _tap(t, '000');
    await _tap(t, '0');
    expect(_simpan(t).onPressed, isNotNull);
    await t.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await settleScreen(t, h);
    final b = await t.runAsync(() => h.container
        .read(pocketRepositoryProvider)
        .balances(h.container.read(accessPolicyProvider)));
    expect(b!.byPocket[const CategoryPocket('jajan')] ?? 0, 0);
    expect(b.byPocket[const CategoryPocket('makan')], 250000);
  });
}
