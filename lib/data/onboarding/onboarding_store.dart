import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/onboarding/onboarding_step.dart';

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

/// Probe sementara: membaca flag lokal yang disetel layar tiruan.
class LocalOnboardingProbe implements OnboardingProbe {
  const LocalOnboardingProbe();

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
  Future<bool> hasHouseholdSetup() async =>
      (await SharedPreferences.getInstance()).getBool(householdKey) ?? false;

  @override
  Future<bool> hasNotificationAccess() async => false;
}

/// Menghitung [OnboardingStatus]: langkah luar dibaca ulang dari [probe]
/// setiap [load] (supaya izin yang dicabut terdeteksi), tutorial dan
/// pilihan "Tetap manual" disimpan di SharedPreferences.
class OnboardingStore {
  OnboardingStore(this.probe);

  final OnboardingProbe probe;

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
    );
  }

  Future<void> markTutorialDone() async =>
      (await SharedPreferences.getInstance()).setBool(tutorialKey, true);

  Future<void> setNotificationDeclined(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(declinedKey, value);
}
