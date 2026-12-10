/// Klien HTTP untuk Neon Auth per platform. Di browser, cookie sesi dikelola
/// browser sendiri (withCredentials), karena header Cookie/Set-Cookie
/// tidak bisa dibaca atau diisi dari kode web.
library;

export 'auth_http_native.dart'
    if (dart.library.js_interop) 'auth_http_web.dart';
