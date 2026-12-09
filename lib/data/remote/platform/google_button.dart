/// Tombol "Sign in with Google" bawaan Google Identity Services (web saja).
/// Di HP tidak dipakai: login lewat Credential Manager.
library;

export 'google_button_native.dart'
    if (dart.library.js_interop) 'google_button_web.dart';
