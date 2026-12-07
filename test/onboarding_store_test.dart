import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/onboarding/onboarding_store.dart';
import 'package:nyatet/data/seed/dev_seeder.dart';
import 'package:nyatet/domain/onboarding/onboarding_step.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:shared_preferences/shared_preferences.dart';

class FakeProbe implements OnboardingProbe {
  bool signedIn = false;
  bool family = false;
  bool household = false;
  bool notif = false;
  @override
  Future<bool> isSignedIn() async => signedIn;
  @override
  Future<bool> hasFamily() async => family;
  @override
  Future<bool> hasHouseholdSetup() async => household;
  @override
  Future<bool> hasNotificationAccess() async => notif;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('probe semua false → done kosong', () async {
    final s = await OnboardingStore(FakeProbe()).load();
    expect(s.done, isEmpty);
    expect(s.notificationDeclined, isFalse);
  });

  test('izin dicabut → tidak lagi done', () async {
    final probe = FakeProbe()
      ..signedIn = true
      ..family = true
      ..household = true
      ..notif = true;
    final store = OnboardingStore(probe);
    expect(
        (await store.load()).done, contains(OnboardingStep.notificationAccess));
    probe.notif = false;
    expect((await store.load()).done,
        isNot(contains(OnboardingStep.notificationAccess)));
  });

  test('tutorial & tolak izin bertahan di store baru (app dibunuh)', () async {
    await OnboardingStore(FakeProbe()).markTutorialDone();
    await OnboardingStore(FakeProbe()).setNotificationDeclined(true);
    final s = await OnboardingStore(FakeProbe()).load();
    expect(s.done, contains(OnboardingStep.tutorial));
    expect(s.notificationDeclined, isTrue);
  });

  test('LocalOnboardingProbe membaca flag lokal; notifikasi selalu false',
      () async {
    SharedPreferences.setMockInitialValues(
        {'onb.signedIn': true, 'onb.family': true});
    const p = LocalOnboardingProbe();
    expect(await p.isSignedIn(), isTrue);
    expect(await p.hasFamily(), isTrue);
    expect(await p.hasHouseholdSetup(), isFalse);
    expect(await p.hasNotificationAccess(), isFalse);
  });

  test('controller: tolak izin & tutorial memajukan langkah', () async {
    final probe = FakeProbe()
      ..signedIn = true
      ..family = true
      ..household = true;
    final c = ProviderContainer(
        overrides: [onboardingProbeProvider.overrideWithValue(probe)]);
    addTearDown(c.dispose);
    expect(nextStep(await c.read(onboardingStatusProvider.future)),
        OnboardingStep.notificationAccess);
    await c.read(onboardingStatusProvider.notifier).declineNotification();
    expect(nextStep(c.read(onboardingStatusProvider).requireValue),
        OnboardingStep.tutorial);
    await c.read(onboardingStatusProvider.notifier).completeTutorial();
    expect(nextStep(c.read(onboardingStatusProvider).requireValue), isNull);
  });

  test('pengguna lama: data tetap, diarahkan ke Masuk', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await DevSeeder(db).seedTransactions();
    final before = (await db.select(db.transactions).get()).length;
    SharedPreferences.setMockInitialValues({'show_allocation_to_child': true});
    final s = await OnboardingStore(const LocalOnboardingProbe()).load();
    expect(nextStep(s), OnboardingStep.signIn);
    expect((await db.select(db.transactions).get()).length, before);
    expect(before, greaterThan(0));
  });

  group('householdSetupDone hanya menghitung alokasi kategori out aktif', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase.memory();
      await FamilySettingsRepository(db)
          .save(incomeEstimate: 8000000, cutover: DateTime.utc(2026, 12, 1));
      await db.into(db.goals).insert(GoalsCompanion.insert(
            id: 'g1',
            name: 'Umroh',
            targetAmount: 1000000,
            monthlyAllocation: 0,
            updatedAt: DateTime.utc(2026, 12, 1),
          ));
      for (final (id, type, active) in [
        ('gaji', 'in', true),
        ('lama', 'out', false),
        ('makan', 'out', true),
      ]) {
        await db.into(db.categories).insert(CategoriesCompanion.insert(
              id: id,
              name: id,
              type: type,
              isActive: Value(active),
            ));
      }
    });

    tearDown(() => db.close());

    Future<void> allocate(String cat) =>
        db.into(db.budgets).insert(BudgetsCompanion.insert(
              id: 'b-$cat',
              month: '2026-12',
              categoryId: cat,
              type: const Value(BudgetType.allocation),
              allocatedAmount: const Value(500000),
            ));

    test('alokasi kategori in atau nonaktif tidak dihitung', () async {
      await allocate('gaji');
      await allocate('lama');
      expect(await householdSetupDone(db, isAdmin: true), isFalse);
    });

    test('alokasi kategori out aktif dihitung', () async {
      await allocate('makan');
      expect(await householdSetupDone(db, isAdmin: true), isTrue);
    });
  });
}
