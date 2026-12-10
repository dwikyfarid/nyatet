import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'platform/auth_http.dart';

/// Nama cookie sesi Neon Auth (Better Auth terkelola).
const kSessionCookie = '__Secure-neon-auth.session_token';

/// Penyimpanan token sesi (opak, berumur panjang). Jangan di prefs biasa.
abstract interface class SessionTokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// [SessionTokenStore] di Android Keystore lewat flutter_secure_storage.
class SecureSessionTokenStore implements SessionTokenStore {
  const SecureSessionTokenStore();

  static const _key = 'neon.session';
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// Pengguna yang berhasil masuk.
class AuthUser {
  const AuthUser({required this.id, required this.email, required this.name});
  final String id;
  final String email;
  final String name;
}

/// Sesi tidak berlaku lagi (dicabut/kedaluwarsa): harus masuk ulang.
class AuthExpired implements Exception {
  const AuthExpired();
}

/// Server menolak login (mis. ID token tidak cocok dengan client ID).
class AuthRejected implements Exception {
  const AuthRejected(this.status, this.body);
  final int status;
  final String body;

  /// Kode galat Better Auth dari badan JSON (`code`), bila ada.
  String? get code {
    try {
      final json = jsonDecode(body);
      if (json is Map && json['code'] is String) return json['code'] as String;
    } on FormatException {
      return null;
    }
    return null;
  }

  @override
  String toString() => 'AuthRejected($status): $body';
}

/// Batas waktu satu permintaan jaringan; lewat dari ini = dianggap offline.
const kRequestTimeout = Duration(seconds: 15);

/// Tambahkan [kRequestTimeout]; habis waktu → [http.ClientException].
Future<T> withTimeout<T>(Future<T> f) => f.timeout(kRequestTimeout,
    onTimeout: () => throw http.ClientException('timeout'));

/// Origin yang dikirim app native pada POST ke Neon Auth. Managed Better Auth
/// menolak POST tanpa Origin (400) atau dengan Origin asing (403);
/// `https://localhost` tepercaya selama allow_localhost aktif di Neon Auth.
const kNativeOrigin = 'https://localhost';

/// Subjek (`sub`, id pengguna Neon Auth) dari JWT tanpa verifikasi.
String? jwtSubject(String jwt) => _claims(jwt)?['sub'] as String?;

Map<String, dynamic>? _claims(String jwt) {
  final parts = jwt.split('.');
  if (parts.length != 3) return null;
  try {
    final json = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
    return jsonDecode(json) as Map<String, dynamic>;
  } on FormatException {
    return null;
  }
}

/// Parameter URL balik dari Google di alur redirect web Neon Auth.
const kSessionVerifierParam = 'neon_auth_session_verifier';

/// Penanda sesi tersimpan di versi web: token aslinya ada di cookie browser.
const kBrowserSessionMarker = 'browser-cookie';

/// Klien Neon Auth: tukar ID token Google dengan sesi, lalu minta JWT pendek
/// (±15 mnt) untuk Data API. Di app native token sesi disimpan app; di web
/// ([browserCookies]) sesi berupa cookie yang dikelola browser.
class NeonAuthClient {
  NeonAuthClient({
    required this.authBase,
    required this.store,
    http.Client? http,
    DateTime Function()? clock,
    bool? browserCookies,
  })  : browserCookies = browserCookies ?? kBrowserCookies,
        _http = http ?? createAuthHttpClient(),
        _clock = clock ?? DateTime.now;

  /// Whether cookie sesi dipegang browser (versi web).
  final bool browserCookies;

  /// Header Origin/Cookie hanya untuk app native; browser mengisinya sendiri.
  Map<String, String> _nativeHeaders(String? session) => browserCookies
      ? const {}
      : {
          'origin': kNativeOrigin,
          if (session != null) 'cookie': '$kSessionCookie=$session',
        };

  final Uri authBase;
  final SessionTokenStore store;
  final http.Client _http;
  final DateTime Function() _clock;

  String? _jwt;
  DateTime? _jwtExp;

  Uri _u(String path) => authBase.replace(path: '${authBase.path}/$path');

  /// Masuk dengan ID token Google (dari google_sign_in).
  Future<AuthUser> signInWithGoogle(String idToken) async {
    final res = await withTimeout(_http.post(
      _u('sign-in/social'),
      headers: {'content-type': 'application/json', ..._nativeHeaders(null)},
      body: jsonEncode({
        'provider': 'google',
        'idToken': {'token': idToken},
      }),
    ));
    final session = browserCookies
        ? (res.statusCode == 200 ? kBrowserSessionMarker : null)
        : _sessionFromSetCookie(res.headers['set-cookie']);
    if (res.statusCode != 200 || session == null) {
      throw AuthRejected(res.statusCode, res.body);
    }
    await store.write(session);
    _jwt = null;
    final user = (jsonDecode(res.body) as Map<String, dynamic>)['user']
        as Map<String, dynamic>;
    return AuthUser(
      id: user['id'] as String,
      email: (user['email'] as String?) ?? '',
      name: (user['name'] as String?) ?? '',
    );
  }

  /// Web langkah 1: minta URL masuk Google (alur redirect Neon Auth).
  /// Browser lalu dibawa ke URL itu dan kembali ke [callbackUrl] dengan
  /// parameter [kSessionVerifierParam].
  Future<Uri> startBrowserSignIn(Uri callbackUrl) async {
    final res = await withTimeout(_http.post(
      _u('sign-in/social'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({
        'provider': 'google',
        'callbackURL': callbackUrl.toString(),
      }),
    ));
    final url = res.statusCode == 200
        ? (jsonDecode(res.body) as Map<String, dynamic>)['url']
        : null;
    if (url is! String) throw AuthRejected(res.statusCode, res.body);
    return Uri.parse(url);
  }

  /// Web langkah 2: setelah kembali dari Google, tukar verifier dengan sesi
  /// (cookie dipasang browser untuk domain Neon Auth).
  Future<AuthUser> completeBrowserSignIn(String verifier) async {
    final res = await withTimeout(_http.get(_u('get-session')
        .replace(queryParameters: {kSessionVerifierParam: verifier})));
    final body = res.statusCode == 200 ? jsonDecode(res.body) : null;
    final user = body is Map<String, dynamic> ? body['user'] : null;
    if (user is! Map<String, dynamic>) {
      throw AuthRejected(res.statusCode, res.body);
    }
    await store.write(kBrowserSessionMarker);
    _jwt = null;
    return AuthUser(
      id: user['id'] as String,
      email: (user['email'] as String?) ?? '',
      name: (user['name'] as String?) ?? '',
    );
  }

  /// Whether ada sesi tersimpan (belum tentu masih berlaku di server).
  Future<bool> hasSession() async => (await store.read()) != null;

  /// JWT untuk Data API; diminta ulang bila sisa umurnya < 60 detik.
  Future<String> accessToken() async {
    final cached = _jwt;
    final exp = _jwtExp;
    if (cached != null &&
        exp != null &&
        exp.difference(_clock()) > const Duration(seconds: 60)) {
      return cached;
    }
    final session = await store.read();
    if (session == null) throw const AuthExpired();
    final res = await _http.get(_u('token'),
        headers:
            browserCookies ? const {} : {'cookie': '$kSessionCookie=$session'});
    if (res.statusCode == 401 || res.statusCode == 403) {
      await store.clear();
      _jwt = null;
      throw const AuthExpired();
    }
    if (res.statusCode != 200) throw AuthRejected(res.statusCode, res.body);
    final token =
        (jsonDecode(res.body) as Map<String, dynamic>)['token'] as String;
    final expSec = _claims(token)?['exp'];
    _jwt = token;
    _jwtExp = expSec is int
        ? DateTime.fromMillisecondsSinceEpoch(expSec * 1000, isUtc: true)
        : _clock().add(const Duration(minutes: 10));
    return token;
  }

  /// Keluar: cabut sesi di server (bila bisa) dan hapus token lokal.
  Future<void> signOut() async {
    final session = await store.read();
    if (session != null) {
      try {
        await withTimeout(
            _http.post(_u('sign-out'), headers: _nativeHeaders(session)));
      } on Exception {
        // Offline: token lokal tetap dihapus; sesi server habis sendiri.
      }
    }
    await store.clear();
    _jwt = null;
  }

  static String? _sessionFromSetCookie(String? header) {
    if (header == null) return null;
    final m =
        RegExp('${RegExp.escape(kSessionCookie)}=([^;,]+)').firstMatch(header);
    return m?.group(1);
  }
}
