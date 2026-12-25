import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/main_play.dart' as play;
import 'package:nyatet/main_sideload.dart' as sideload;

/// D-38/REL-04: build yang salah tidak boleh "lolos" jadi build Play.
/// Kalau ada yang membalik konstanta ini, uji gagal sebelum dirilis.
void main() {
  test('build play mematikan cek update, build sideload menyalakannya', () {
    expect(play.kUpdateCheckerEnabled, isFalse);
    expect(sideload.kUpdateCheckerEnabled, isTrue);
    // Penanda yang muncul di logcat saat app dibuka.
    expect(play.kDistribution, 'play');
    expect(sideload.kDistribution, 'sideload');
  });

  /// Play Protect memblokir APK di luar Play yang mendeklarasikan ini.
  test('pembaca notifikasi hanya ada di build play, sama dengan manifestnya',
      () {
    bool declared(String set) {
      final f = File('android/app/src/$set/AndroidManifest.xml');
      return f.existsSync() &&
          f.readAsStringSync().contains('BIND_NOTIFICATION_LISTENER_SERVICE');
    }

    expect(declared('main') || declared('play'), play.kAutoCaptureEnabled);
    expect(
        declared('main') || declared('sideload'), sideload.kAutoCaptureEnabled);
    expect(sideload.kAutoCaptureEnabled, isFalse);
  });
}
