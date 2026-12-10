/// Pembuka koneksi SQLite per platform: file native di HP, IndexedDB/OPFS
/// (sqlite3.wasm) di browser.
library;

export 'connection_native.dart'
    if (dart.library.js_interop) 'connection_web.dart';
