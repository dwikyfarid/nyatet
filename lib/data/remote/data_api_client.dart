import 'dart:convert';

import 'package:http/http.dart' as http;

import 'neon_auth_client.dart' show withTimeout;

/// Galat dari Neon Data API (PostgREST): [code] = SQLSTATE/kode PostgREST.
class DataApiException implements Exception {
  const DataApiException(this.status, this.code, this.message);
  final int status;
  final String? code;
  final String message;
  @override
  String toString() => 'DataApiException($status, $code): $message';
}

/// Klien tipis Neon Data API; setiap panggilan memakai JWT terbaru.
class DataApiClient {
  DataApiClient({
    required this.base,
    required this.accessToken,
    http.Client? http,
  }) : _http = http ?? _default();

  static http.Client _default() => http.Client();

  final Uri base;

  /// Sumber JWT (mis. [NeonAuthClient.accessToken]); boleh melempar
  /// `AuthExpired` bila sesi habis.
  final Future<String> Function() accessToken;
  final http.Client _http;

  Uri _u(String path, [Map<String, String>? query]) =>
      base.replace(path: '${base.path}/$path', queryParameters: query);

  Future<Map<String, String>> _headers() async => {
        'authorization': 'Bearer ${await accessToken()}',
        'content-type': 'application/json',
        'accept': 'application/json',
      };

  /// `POST /rpc/<fn>`; hasil JSON yang sudah di-decode.
  Future<Object?> rpc(String fn, [Map<String, Object?> args = const {}]) async {
    final res = await withTimeout(_http.post(_u('rpc/$fn'),
        headers: await _headers(), body: jsonEncode(args)));
    return _decode(res);
  }

  /// `GET /<table>?<query>` (filter PostgREST, mis. `{'id': 'eq.1'}`).
  Future<List<Map<String, dynamic>>> select(
      String table, Map<String, String> query) async {
    final res = await withTimeout(
        _http.get(_u(table, query), headers: await _headers()));
    return (_decode(res) as List).cast<Map<String, dynamic>>();
  }

  Object? _decode(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return res.body.isEmpty ? null : jsonDecode(res.body);
    }
    String? code;
    var message = res.body;
    try {
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      code = j['code'] as String?;
      message = (j['message'] as String?) ?? message;
    } on Object {
      // Badan bukan JSON: biarkan apa adanya.
    }
    throw DataApiException(res.statusCode, code, message);
  }
}
