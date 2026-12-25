/// Jalur "tol" onboarding: satu pintu masuk, langkah berurutan, satu pintu
/// keluar (siap pakai). Fungsi murni; status dibaca oleh gerbang di UI.
library;

/// Langkah onboarding, urutan enum = urutan tol.
enum OnboardingStep {
  signIn,
  family,

  /// Admin: perkiraan pemasukan + saldo awal, ≥1 tujuan, ≥1 alokasi > 0
  /// (desain kantong 2026-12-07). Anggota dianggap selesai.
  householdSetup,
  notificationAccess,
  tutorial,
}

/// Langkah yang berlaku. Build tanpa pembaca notifikasi
/// ([captureAvailable] mati) melewati langkah izinnya.
List<OnboardingStep> stepsFor({required bool captureAvailable}) => [
      for (final s in OnboardingStep.values)
        if (captureAvailable || s != OnboardingStep.notificationAccess) s,
    ];

/// Status langkah saat ini.
class OnboardingStatus {
  const OnboardingStatus(
      {required this.done,
      this.notificationDeclined = false,
      this.captureAvailable = true});

  /// Langkah yang sudah beres.
  final Set<OnboardingStep> done;

  /// Pengguna memilih "Tetap manual" pada langkah izin notifikasi.
  final bool notificationDeclined;

  /// Apakah build ini bisa membaca notifikasi (tidak di APK sideload dan web).
  final bool captureAvailable;

  @override
  bool operator ==(Object other) =>
      other is OnboardingStatus &&
      other.notificationDeclined == notificationDeclined &&
      other.captureAvailable == captureAvailable &&
      other.done.length == done.length &&
      other.done.containsAll(done);

  @override
  int get hashCode => Object.hash(
      notificationDeclined, captureAvailable, Object.hashAllUnordered(done));
}

/// Langkah pertama yang belum beres, atau `null` bila siap pakai.
///
/// Izin notifikasi dianggap beres bila diberikan atau sengaja ditolak.
OnboardingStep? nextStep(OnboardingStatus s) {
  for (final step in stepsFor(captureAvailable: s.captureAvailable)) {
    if (s.done.contains(step)) continue;
    if (step == OnboardingStep.notificationAccess && s.notificationDeclined) {
      continue;
    }
    return step;
  }
  return null;
}

/// Whether catat otomatis mati padahal bisa dinyalakan.
bool autoCaptureOff(OnboardingStatus s) =>
    s.captureAvailable && !s.done.contains(OnboardingStep.notificationAccess);
