// Entrypoint build `sideload`: APK uji / di luar Play, memuat cek update
// GitHub (REL-03). Build Play memakai `main_play.dart` (REL-04).
//
//   flutter build apk --debug --flavor sideload -t lib/main_sideload.dart
import 'main.dart' show bootstrap;

/// Konstanta eksplisit supaya uji bisa mengunci perilaku entrypoint.
const bool kUpdateCheckerEnabled = true;
const String kDistribution = 'sideload';

/// Play Protect memblokir APK di luar Play yang bisa membaca notifikasi, jadi
/// layanannya tidak ada di manifest `sideload`. Menyalakannya lagi: pindahkan
/// `<service>` dari `android/app/src/play/` ke `src/main/`, lalu ubah ini.
const bool kAutoCaptureEnabled = false;

Future<void> main() => bootstrap(
      enableUpdateChecker: kUpdateCheckerEnabled,
      distribution: kDistribution,
      autoCapture: kAutoCaptureEnabled,
    );
