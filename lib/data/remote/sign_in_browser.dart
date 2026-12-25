import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Browser untuk halaman masuk Google di HP; dibungkus supaya tes tidak butuh
/// plugin.
abstract interface class SignInBrowser {
  /// Buka [url] di browser. Google menolak login di dalam WebView.
  Future<void> open(Uri url);

  /// Verifier dari halaman balik, sekali ambil; `null` bila pengguna belum
  /// selesai atau membatalkan.
  Future<String?> takeVerifier();
}

/// Custom Tab (tertutup sendiri saat app dibuka lagi) atau browser biasa;
/// hasilnya diterima `SignInReturnActivity` di Android.
class PlatformSignInBrowser implements SignInBrowser {
  const PlatformSignInBrowser();

  static const MethodChannel channel = MethodChannel('nyatet/sign_in');

  @override
  Future<void> open(Uri url) async {
    final tab = await supportsLaunchMode(LaunchMode.inAppBrowserView);
    final opened = await launchUrl(url,
        mode:
            tab ? LaunchMode.inAppBrowserView : LaunchMode.externalApplication);
    if (!opened) {
      throw PlatformException(
          code: 'NO_BROWSER', message: 'Browser tidak bisa dibuka');
    }
  }

  @override
  Future<String?> takeVerifier() async {
    try {
      return await channel.invokeMethod<String>('takeVerifier');
    } on MissingPluginException {
      return null; // Bukan Android.
    }
  }
}
