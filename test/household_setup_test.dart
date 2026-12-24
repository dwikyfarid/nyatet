// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/onboarding/onboarding_store.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/allocation_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/ui/onboarding/household_setup_screen.dart';
import 'package:nyatet/ui/onboarding/onboarding_flow.dart';
import 'package:nyatet/ui/onboarding/step_screens.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/widgets/glass_picker.dart';

import 'helpers/screen_harness.dart';
import 'helpers/tetes_fixture.dart';

const _home = Text('HOME');
const _admin =
    Session(email: 'bapak@example.com', role: 'admin', name: 'Bapak');
const _member =
    Session(email: 'anak@example.com', role: 'member', name: 'Anak');

/// Masuk + keluarga sudah beres (flag lokal), sisanya dari DB.
const _prefs = <String, Object>{
  LocalOnboardingProbe.signedInKey: true,
  LocalOnboardingProbe.familyKey: true,
};

class _ThrowingAllocationRepository extends AllocationRepository {
  _ThrowingAllocationRepository(
      super.db, super.reports, super.pockets, super.settings);

  @override
  Future<String> createGoal({
    required AccessPolicy policy,
    required String name,
    required double targetAmount,
    required double monthlyAllocation,
    DateTime? dueDate,
    String rhythm = 'monthly',
    double rhythmAmount = 0,
  }) =>
      throw Exception('boom');
}

Future<HarnessHandle> _pump(
  WidgetTester t, {
  List<Override> extra = const [],
  Session session = _admin,
  double scale = 1.0,
  Future<void> Function(AppDatabase db)? seedExtra,
}) =>
    pumpScreen(
      t,
      const OnboardingFlow(child: _home),
      textScale: scale,
      seed: false,
      onboardingGate: true,
      session: session,
      prefs: _prefs,
      seedExtra: seedExtra,
      overrides: [
        householdSetupScreenProvider
            .overrideWithValue(const HouseholdSetupScreen()),
        ...extra,
      ],
    );

Future<void> _enter(WidgetTester t, String key, String text) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.enterText(f, text);
}

/// Halaman gelas: ketuk satu gelas dan ketik jatahnya.
Future<void> _fill(
    WidgetTester t, HarnessHandle h, String name, String amount) async {
  final id = await t.runAsync(() => _catId(h.db, name));
  await _tap(t, h, find.byKey(Key('setup-gelas-$id')));
  await _tap(t, h, find.byType(AmountStepper).hitTestable());
  await t.enterText(find.byKey(const Key('nominal-ketik')), amount);
  await _tap(t, h, find.text('Pakai'));
  await _tap(t, h, find.text('Selesai'));
}

Future<void> _tap(WidgetTester t, HarnessHandle h, Finder f) async {
  await t.ensureVisible(f);
  await settleScreen(t, h);
  await t.tap(f);
  await settleScreen(t, h);
}

final _next = find.byKey(const Key('setup-lanjut'));

Future<String> _catId(AppDatabase db, String name) async =>
    (await (db.select(db.categories)..where((c) => c.name.equals(name)))
            .getSingle())
        .id;

void main() {
  setUpScreenHarness();
  setUpScreenshots();

  testWidgets('member skips household step', (t) async {
    final h = await _pump(t, session: _member);
    expect(find.bySemanticsLabel('Langkah 4 dari 5'), findsOneWidget);
    expect(
      await t.runAsync(
          () => h.container.read(onboardingProbeProvider).hasHouseholdSetup()),
      isTrue,
    );
  });

  testWidgetsScaled('admin without goal blocked at household step',
      (t, scale) async {
    final h = await _pump(t, scale: scale, seedExtra: (db) async {
      // Semua beres kecuali tujuan.
      final now = DateTime(2026, 11, 1);
      await db.into(db.familySettings).insert(FamilySettingsCompanion.insert(
          key: 'income_estimate', value: '8000000', updatedAt: now));
      await db.into(db.familySettings).insert(FamilySettingsCompanion.insert(
          key: 'pocket_cutover',
          value: now.toUtc().toIso8601String(),
          updatedAt: now));
      await db.into(db.budgets).insert(BudgetsCompanion.insert(
            id: 'b1',
            month: '2026-11',
            categoryId: await _catId(db, 'Makan'),
            type: const Value(BudgetType.allocation),
            allocatedAmount: const Value(1000000),
          ));
    });
    expect(find.bySemanticsLabel('Langkah 3 dari 5'), findsOneWidget);
    expect(find.text('Mulai dari sini'), findsOneWidget);
    expect(find.text('Uang masuk per bulan'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);
    expect(
      await t.runAsync(
          () => h.container.read(onboardingProbeProvider).hasHouseholdSetup()),
      isFalse,
    );
  });

  testWidgetsScaled('saving setup sets cutover and unallocated = opening',
      (t, scale) async {
    final h = await _pump(t, scale: scale);
    // Tanpa setoran tujuan lama: tidak ada keterangan tabungan terbawa.
    expect(find.textContaining('sudah untuk impian'), findsNothing);
    await _enter(t, 'setup-income', '8000000');
    await _enter(t, 'setup-opening', '3000000');
    await _enter(t, 'setup-goal-name', 'Dana darurat');
    await _enter(t, 'setup-goal-target', '20000000');
    await _enter(t, 'setup-goal-monthly', '500000');
    await _tap(t, h, _next);
    await _fill(t, h, 'Makan', '2000000');
    expect(find.text('Rp 5.500.000'), findsOneWidget);
    await _tap(t, h, _next);

    expect(find.bySemanticsLabel('Langkah 4 dari 5'), findsOneWidget);
    final settings = h.container.read(familySettingsProvider);
    expect(await t.runAsync(settings.cutover), isNotNull);
    expect(await t.runAsync(settings.incomeEstimate), 8000000);
    final balances = await t.runAsync(() => h.container
        .read(pocketRepositoryProvider)
        .balances(h.container.read(accessPolicyProvider)));
    expect(balances!.unallocated, 3000000);
    final goals = await t.runAsync(() => h.db.select(h.db.goals).get());
    expect(goals!.single.name, 'Dana darurat');
    expect(goals.single.monthlyAllocation, 500000);
  });

  testWidgets(
      'existing family with old goal deposits keeps progress after setup',
      (t) async {
    final h = await _pump(t, seedExtra: (db) async {
      final now = DateTime(2026, 10, 1);
      await db.into(db.goals).insert(GoalsCompanion.insert(
            id: 'g1',
            name: 'Umroh',
            targetAmount: 30000000,
            monthlyAllocation: 1000000,
            updatedAt: now,
          ));
      await TransactionRepository(db).create(
        date: now,
        type: TransactionType.goalDeposit,
        amount: 1500000,
        memberEmail: _admin.email,
        source: TransactionSource.manual,
        goalId: 'g1',
      );
    });
    expect(find.bySemanticsLabel('Langkah 3 dari 5'), findsOneWidget);
    expect(
      find.text('Rp 1.500.000 di antaranya sudah untuk impian'),
      findsOneWidget,
    );
    // Sudah ada impian aktif: tidak ditanya lagi.
    expect(find.byKey(const Key('setup-goal-name')), findsNothing);
    await _enter(t, 'setup-income', '8000000');
    await _enter(t, 'setup-opening', '4000000');
    await _tap(t, h, _next);
    await _fill(t, h, 'Makan', '1500000');
    await _tap(t, h, _next);

    expect(find.bySemanticsLabel('Langkah 4 dari 5'), findsOneWidget);
    final policy = h.container.read(accessPolicyProvider);
    final balances = await t.runAsync(
        () => h.container.read(pocketRepositoryProvider).balances(policy));
    // Spec: saldo pembuka = Total kas diketik; setoran lama pindah ke
    // kantong tujuan, jadi Belum dibagi = 4 jt - 1,5 jt.
    expect(balances!.totalKas, 4000000);
    expect(balances.unallocated, 2500000);
    expect(balances.byPocket[const GoalPocket('g1')], 1500000);
    final goals = await t.runAsync(() => h.container
        .read(allocationRepositoryProvider)
        .goalsWithProgress(policy));
    expect(goals!.single.collected, 1500000);
    expect((await t.runAsync(() => h.db.select(h.db.goals).get()))!.length, 1);
  });

  testWidgets('generic repository failure shows inline error and re-enables',
      (t) async {
    final h = await _pump(t, extra: [
      allocationRepositoryProvider.overrideWith(
        (ref) => _ThrowingAllocationRepository(
          ref.watch(databaseProvider),
          ref.watch(reportServiceProvider),
          ref.watch(pocketRepositoryProvider),
          ref.watch(familySettingsProvider),
        ),
      ),
    ]);
    await _enter(t, 'setup-income', '8000000');
    await _enter(t, 'setup-opening', '3000000');
    await _enter(t, 'setup-goal-name', 'Dana darurat');
    await _enter(t, 'setup-goal-target', '20000000');
    await _tap(t, h, _next);
    await _fill(t, h, 'Makan', '2000000');
    await _tap(t, h, _next);

    expect(find.textContaining('Gagal menyimpan'), findsOneWidget);
    expect(
      t.widget<FilledButton>(find.byKey(const Key('setup-lanjut'))).onPressed,
      isNotNull,
    );
    expect(find.bySemanticsLabel('Langkah 3 dari 5'), findsOneWidget);
  });

  testWidgets(
      'allocation above typed income estimate still saves when no '
      'income is recorded', (t) async {
    final h = await _pump(t);
    await _enter(t, 'setup-income', '1000000');
    await _enter(t, 'setup-opening', '0');
    await _enter(t, 'setup-goal-name', 'Dana darurat');
    await _enter(t, 'setup-goal-target', '20000000');
    await _tap(t, h, _next);
    await _fill(t, h, 'Makan', '2500000');
    await _tap(t, h, _next);

    expect(find.textContaining('Gagal'), findsNothing);
    expect(find.bySemanticsLabel('Langkah 4 dari 5'), findsOneWidget);
    expect(await t.runAsync(h.container.read(familySettingsProvider).cutover),
        isNotNull);
  });

  testWidgetsScaled('Pilih gelasmu: ganti bentuk, buang, dan tambah gelas',
      (t, scale) async {
    final h = await _pump(t, scale: scale);
    if (scale == 1) await snapshot(t, 'awal');
    // Belum lengkap: tetap di halaman pertama dengan pesan.
    await _tap(t, h, _next);
    expect(find.text('Isi uang masuk per bulan.'), findsOneWidget);
    await _enter(t, 'setup-income', '9500000');
    await _enter(t, 'setup-opening', '0');
    await _enter(t, 'setup-goal-name', 'Dana sekolah');
    await _enter(t, 'setup-goal-target', '10000000');
    await _tap(t, h, _next);

    final makan = await t.runAsync(() => _catId(h.db, 'Makan'));
    final cicilan = await t.runAsync(() => _catId(h.db, 'Cicilan'));
    await _tap(t, h, find.byKey(Key('setup-gelas-$makan')));
    await _tap(t, h, find.byKey(const Key('bentuk-kucing')));
    if (scale == 1) await snapshot(t, 'pilih-bentuk');
    await _tap(t, h, find.text('Selesai'));
    await _fill(t, h, 'Makan', '2000000');
    await _tap(t, h, find.byKey(Key('setup-gelas-$cicilan')));
    await _tap(t, h, find.text('Buang'));
    expect(find.byKey(Key('setup-gelas-$cicilan')), findsNothing);
    await _tap(t, h, find.byKey(const Key('setup-gelas-baru')));
    await _tap(t, h, find.byKey(const Key('bentuk-gopay')));
    await _tap(t, h, find.text('Selesai'));
    expect(find.text('Rp 7.500.000'), findsOneWidget);
    if (scale == 1) await snapshot(t, 'pilih-gelas');

    // Kembali ke halaman uang tidak menghilangkan gelasnya.
    await _tap(t, h, find.byType(BackButton));
    expect(find.text('Mulai dari sini'), findsOneWidget);
    await _tap(t, h, _next);
    expect(find.text('Rp 7.500.000'), findsOneWidget);

    await _tap(t, h, _next);
    expect(find.bySemanticsLabel('Langkah 4 dari 5'), findsOneWidget);
    final cats = {
      for (final c
          in (await t.runAsync(() => h.db.select(h.db.categories).get()))!)
        c.name: c,
    };
    expect(cats['Makan']!.icon, startsWith('kucing'));
    expect(cats['Cicilan']!.isActive, isFalse);
    expect(cats['GoPay']!.icon, 'gopay');
  });
}
