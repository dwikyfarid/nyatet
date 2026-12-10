import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nyatet/data/remote/neon_auth_client.dart';

class MemoryTokenStore implements SessionTokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String token) async => value = token;
  @override
  Future<void> clear() async => value = null;
}

String jwt(Map<String, Object> claims) {
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'EdDSA'})}.${part(claims)}.sig';
}

final authBase = Uri.parse('https://auth.example/nyatet/auth');

void main() {
  test('Google ID token → cookie sesi disimpan → JWT dari /token', () async {
    final store = MemoryTokenStore();
    final calls = <http.Request>[];
    final client = MockClient((req) async {
      calls.add(req);
      if (req.url.path.endsWith('/sign-in/social')) {
        expect(req.headers['origin'], kNativeOrigin);
        expect(jsonDecode(req.body), {
          'provider': 'google',
          'idToken': {'token': 'GID'},
        });
        return http.Response(
            jsonEncode({
              'user': {'id': 'u1', 'email': 'a@b.c', 'name': 'Ayah'}
            }),
            200,
            headers: {
              'set-cookie':
                  '__Secure-neon-auth.session_token=SESS.abc; Path=/; HttpOnly; Secure',
            });
      }
      if (req.url.path.endsWith('/token')) {
        expect(
            req.headers['cookie'], '__Secure-neon-auth.session_token=SESS.abc');
        return http.Response(
            jsonEncode({
              'token': jwt({'sub': 'u1', 'exp': 4102444800})
            }),
            200);
      }
      return http.Response('not found', 404);
    });
    final auth = NeonAuthClient(authBase: authBase, store: store, http: client);
    final user = await auth.signInWithGoogle('GID');
    expect(user.id, 'u1');
    expect(user.email, 'a@b.c');
    expect(store.value, 'SESS.abc');
    expect(await auth.hasSession(), isTrue);
    final t1 = await auth.accessToken();
    final t2 = await auth.accessToken();
    expect(t1, t2);
    expect(calls.where((c) => c.url.path.endsWith('/token')).length, 1,
        reason: 'JWT di-cache selama belum hampir kedaluwarsa');
  });

  test('JWT hampir kedaluwarsa → minta ulang /token', () async {
    final store = MemoryTokenStore()..value = 'S';
    var n = 0;
    var now = DateTime.utc(2026, 12, 8, 0, 0);
    final client = MockClient((req) async {
      n++;
      final exp =
          now.add(const Duration(minutes: 15)).millisecondsSinceEpoch ~/ 1000;
      return http.Response(
          jsonEncode({
            'token': jwt({'sub': 'u1', 'exp': exp})
          }),
          200);
    });
    final auth = NeonAuthClient(
        authBase: authBase, store: store, http: client, clock: () => now);
    await auth.accessToken();
    now = now.add(const Duration(minutes: 14, seconds: 30));
    await auth.accessToken();
    expect(n, 2);
  });

  test('/token 401 → sesi dihapus, AuthExpired', () async {
    final store = MemoryTokenStore()..value = 'S';
    final auth = NeonAuthClient(
        authBase: authBase,
        store: store,
        http: MockClient((_) async => http.Response('', 401)));
    await expectLater(auth.accessToken(), throwsA(isA<AuthExpired>()));
    expect(store.value, isNull);
    expect(await auth.hasSession(), isFalse);
  });

  test('sign-in ditolak server → AuthRejected, tidak ada sesi', () async {
    final store = MemoryTokenStore();
    final auth = NeonAuthClient(
        authBase: authBase,
        store: store,
        http: MockClient((_) async => http.Response('{"message":"x"}', 400)));
    await expectLater(
        auth.signInWithGoogle('GID'), throwsA(isA<AuthRejected>()));
    expect(store.value, isNull);
  });

  test('subject dibaca dari JWT', () {
    expect(jwtSubject(jwt({'sub': 'u9'})), 'u9');
  });

  test('sign-out mengirim Origin tepercaya', () async {
    final store = MemoryTokenStore()..value = 'SESS';
    String? origin;
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/sign-out')) origin = req.headers['origin'];
      return http.Response('{}', 200);
    });
    await NeonAuthClient(authBase: authBase, store: store, http: client)
        .signOut();
    expect(origin, 'https://localhost');
  });

  test('Mode browser: tanpa header Origin/Cookie, sesi = cookie browser',
      () async {
    final store = MemoryTokenStore();
    final client = MockClient((req) async {
      expect(req.headers.containsKey('origin'), isFalse);
      expect(req.headers.containsKey('cookie'), isFalse);
      if (req.url.path.endsWith('/sign-in/social')) {
        return http.Response(
            jsonEncode({
              'user': {'id': 'u1', 'email': 'a@b.c', 'name': 'Ayah'}
            }),
            200);
      }
      if (req.url.path.endsWith('/token')) {
        return http.Response(
            jsonEncode({
              'token': jwt({'sub': 'u1', 'exp': 4102444800})
            }),
            200);
      }
      return http.Response('', 200);
    });
    final auth = NeonAuthClient(
        authBase: authBase, store: store, http: client, browserCookies: true);
    final user = await auth.signInWithGoogle('GID');
    expect(user.id, 'u1');
    expect(store.value, kBrowserSessionMarker);
    expect(jwtSubject(await auth.accessToken()), 'u1');
    await auth.signOut();
    expect(store.value, isNull);
  });

  test('Web redirect: minta URL Google lalu tukar verifier jadi sesi',
      () async {
    final store = MemoryTokenStore();
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/sign-in/social')) {
        expect(jsonDecode(req.body), {
          'provider': 'google',
          'callbackURL': 'https://x.github.io/nyatet/app/',
        });
        return http.Response(
            jsonEncode(
                {'url': 'https://auth.example/init?token=t', 'redirect': true}),
            200);
      }
      if (req.url.path.endsWith('/get-session')) {
        expect(req.url.queryParameters[kSessionVerifierParam], 'V1');
        return http.Response(
            jsonEncode({
              'session': {'id': 's'},
              'user': {'id': 'u1', 'email': 'a@b.c', 'name': 'Ayah'}
            }),
            200);
      }
      return http.Response('', 404);
    });
    final auth = NeonAuthClient(
        authBase: authBase, store: store, http: client, browserCookies: true);
    final url = await auth
        .startBrowserSignIn(Uri.parse('https://x.github.io/nyatet/app/'));
    expect(url.toString(), 'https://auth.example/init?token=t');
    final user = await auth.completeBrowserSignIn('V1');
    expect(user.id, 'u1');
    expect(store.value, kBrowserSessionMarker);
  });

  test('Web redirect: verifier ditolak → AuthRejected, sesi tidak disimpan',
      () async {
    final store = MemoryTokenStore();
    final client = MockClient((req) async => http.Response('null', 200));
    final auth = NeonAuthClient(
        authBase: authBase, store: store, http: client, browserCookies: true);
    await expectLater(
        auth.completeBrowserSignIn('X'), throwsA(isA<AuthRejected>()));
    expect(store.value, isNull);
  });
}
