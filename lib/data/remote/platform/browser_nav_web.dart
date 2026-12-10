import 'package:web/web.dart' as web;

/// Alamat halaman saat ini.
Uri currentPageUrl() => Uri.parse(web.window.location.href);

/// Pindah ke halaman lain (mis. halaman masuk Google).
void redirectPage(Uri url) => web.window.location.assign(url.toString());

/// Ganti alamat di bilah browser tanpa memuat ulang.
void replacePageUrl(Uri url) =>
    web.window.history.replaceState(null, '', url.toString());
