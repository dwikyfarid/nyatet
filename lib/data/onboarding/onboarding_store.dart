import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/onboarding/onboarding_step.dart';
import '../../domain/pocket/family_settings_repository.dart';
import '../database/app_database.dart';

/// Sumber fakta langkah yang ditentukan dunia luar (sesi, keluarga, izin).
///
/// Tahap 0 memakai [LocalOnboardingProbe]; tahap login/keluarga (Supabase)
/// dan tahap baca notifikasi mengganti implementasinya.
abstract interface class OnboardingProbe {
  /// Whether pengguna sudah masuk.
  Future<bool> isSignedIn();

  /// Whether pengguna sudah tergabung di satu buku keluarga.
  Future<bool> hasFamily();

  /// Whether setup kantong selesai: dihitung dari data (≥1 tujuan aktif,
  /// ≥1 alokasi > 0, perkiraan pemasukan + saldo awal terisi). Anggota
  /// (bukan admin) selalu `true`.
  Future<bool> hasHouseholdSetup();

  /// Whether akses notifikasi Android sedang menyala.
  Future<bool> hasNotificationAccess();
}

/// Whether setup kantong keluarga di [db] selesai menurut sesi berjalan.
///
/// Anggota (bukan admin) selalu `true`: setup adalah tugas admin. Admin:
/// cutover dan perkiraan pemasukan terisi, ada ≥1 tujuan aktif, dan ada
/// ≥1 alokasi > 0 untuk kategori `out` aktif (bulan mana pun; alokasi
/// terbawa ke depan).
Future<bool> householdSetupDone(
  AppDatabase db, {
  required bool isAdmin,
}) async {
  if (!isAdmin) return true;
  final settings = FamilySettingsRepository(db);
  if (await settings.cutover() == null) return false;
  if (await settings.incomeEstimate() == null) return false;
  final goal = await (db.select(db.goals)
        ..where((g) => g.isDeleted.equals(false) & g.status.equals('active'))
        ..limit(1))
      .getSingleOrNull();
  if (goal == null) return false;
  // Hanya alokasi kategori `out` yang aktif: alokasi kategori masuk atau
  // kategori nonaktif tidak membentuk kantong.
  final outIds = await (db.selectOnly(db.categories)
        ..addColumns([db.categories.id])
        ..where(
          db.categories.type.equals(TransactionType.outFlow) &
              db.categories.isActive.equals(true),
        ))
      .map((r) => r.read(db.categories.id)!)
      .get();
  if (outIds.isEmpty) return false;
  final allocation = await (db.select(db.budgets)
        ..where(
          (b) =>
              b.type.equals(BudgetType.allocation) &
              b.allocatedAmount.isBiggerThan(const Constant(0.0)) &
              b.categoryId.isIn(outIds),
        )
        ..limit(1))
      .getSingleOrNull();
  return allocation != null;
}

/// Probe sementara: masuk/keluarga membaca flag lokal yang disetel layar
/// tiruan; setup kantong dibaca dari [household] (DB) bila diberikan.
class LocalOnboardingProbe implements OnboardingProbe {
  /// [household] = pemeriksa setup kantong dari data. Tanpa itu (tes gerbang
  /// tanpa DB) dipakai flag lokal [householdKey].
  const LocalOnboardingProbe({this.household, this.notificationAccess});

  /// Pemeriksa setup kantong; lihat [householdSetupDone].
  final Future<bool> Function()? household;

  /// Pemeriksa izin notifikasi Android; tanpa itu dianggap mati.
  final Future<bool> Function()? notificationAccess;

  static const signedInKey = 'onb.signedIn';
  static const familyKey = 'onb.family';
  static const householdKey = 'onb.household';

  @override
  Future<bool> isSignedIn() async =>
      (await SharedPreferences.getInstance()).getBool(signedInKey) ?? false;

  @override
  Future<bool> hasFamily() async =>
      (await SharedPreferences.getInstance()).getBool(familyKey) ?? false;

  @override
  Future<bool> hasHouseholdSetup() async {
    final check = household;
    if (check != null) return check();
    return (await SharedPreferences.getInstance()).getBool(householdKey) ??
        false;
  }

  @override
  Future<bool> hasNotificationAccess() async =>
      await notificationAccess?.call() ?? false;
}

/// Menghitung [OnboardingStatus]: langkah luar dibaca ulang dari [probe]
/// setiap [load] (supaya izin yang dicabut terdeteksi), tutorial dan
/// pilihan "Tetap manual" disimpan di SharedPreferences.
class OnboardingStore {
  OnboardingStore(this.probe, {this.captureAvailable = true});

  final OnboardingProbe probe;

  /// Lihat [OnboardingStatus.captureAvailable].
  final bool captureAvailable;

  static const tutorialKey = 'onb.done.tutorial';
  static const declinedKey = 'onb.notif.declined';

  Future<OnboardingStatus> load() async {
    final prefs = await SharedPreferences.getInstance();
    final done = <OnboardingStep>{
      if (await probe.isSignedIn()) OnboardingStep.signIn,
      if (await probe.hasFamily()) OnboardingStep.family,
      if (await probe.hasHouseholdSetup()) OnboardingStep.householdSetup,
      if (await probe.hasNotificationAccess())
        OnboardingStep.notificationAccess,
      if (prefs.getBool(tutorialKey) ?? false) OnboardingStep.tutorial,
    };
    return OnboardingStatus(
      done: done,
      notificationDeclined: prefs.getBool(declinedKey) ?? false,
      captureAvailable: captureAvailable,
    );
  }

  Future<void> markTutorialDone() async =>
      (await SharedPreferences.getInstance()).setBool(tutorialKey, true);

  Future<void> setNotificationDeclined(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(declinedKey, value);
}
