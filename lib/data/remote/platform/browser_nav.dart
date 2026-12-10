/// Navigasi halaman untuk login redirect di versi web; tidak dipakai di HP.
library;

export 'browser_nav_native.dart'
    if (dart.library.js_interop) 'browser_nav_web.dart';
