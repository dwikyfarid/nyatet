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

/// Jumlah langkah tol (untuk "Langkah N dari [kStepCount]").
final int kStepCount = OnboardingStep.values.length;

/// Status langkah saat ini.
class OnboardingStatus {
  const OnboardingStatus(
      {required this.done, this.notificationDeclined = false});

  /// Langkah yang sudah beres.
  final Set<OnboardingStep> done;

  /// Pengguna memilih "Tetap manual" pada langkah izin notifikasi.
  final bool notificationDeclined;

  @override
  bool operator ==(Object other) =>
      other is OnboardingStatus &&
      other.notificationDeclined == notificationDeclined &&
      other.done.length == done.length &&
      other.done.containsAll(done);

  @override
  int get hashCode =>
      Object.hash(notificationDeclined, Object.hashAllUnordered(done));
}

/// Langkah pertama yang belum beres, atau `null` bila siap pakai.
///
/// Izin notifikasi dianggap beres bila diberikan atau sengaja ditolak.
OnboardingStep? nextStep(OnboardingStatus s) {
  for (final step in OnboardingStep.values) {
    if (s.done.contains(step)) continue;
    if (step == OnboardingStep.notificationAccess && s.notificationDeclined) {
      continue;
    }
    return step;
  }
  return null;
}

/// Whether catat otomatis mati (izin notifikasi tidak menyala).
bool autoCaptureOff(OnboardingStatus s) =>
    !s.done.contains(OnboardingStep.notificationAccess);

/// Nomor langkah 1..[kStepCount] untuk indikator "Langkah N dari M".
int stepNumber(OnboardingStep s) => s.index + 1;
