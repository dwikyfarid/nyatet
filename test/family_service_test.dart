import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nyatet/data/remote/data_api_client.dart';
import 'package:nyatet/data/remote/family_service.dart';
import 'package:nyatet/data/remote/neon_auth_client.dart';

String jwt(Map<String, Object> claims) {
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'EdDSA'})}.${part(claims)}.sig';
}

final api = Uri.parse('https://api.example/nyatet/rest/v1');

FamilyService svc(MockClientHandler h, {Future<String> Function()? token}) =>
    FamilyService(DataApiClient(
      base: api,
      accessToken: token ?? () async => jwt({'sub': 'u1'}),
      http: MockClient(h),
    ));

void main() {
  test('myMembership: baris anggota aktif milik sub JWT', () async {
    final s = svc((req) async {
      expect(req.url.path, '/nyatet/rest/v1/members');
      expect(req.url.queryParameters['user_id'], 'eq.u1');
      expect(req.url.queryParameters['status'], 'eq.active');
      expect(req.headers['authorization'], startsWith('Bearer '));
      return http.Response(
          jsonEncode([
            {
              'family_id': 'f1',
              'role': 'admin',
              'name': 'Ayah',
              'email': 'a@b.c'
            }
          ]),
          200);
    });
    final m = await s.myMembership();
    expect(m!.familyId, 'f1');
    expect(m.isAdmin, isTrue);
    expect(m.name, 'Ayah');
  });

  test('myMembership: belum punya keluarga → null', () async {
    final s = svc((_) async => http.Response('[]', 200));
    expect(await s.myMembership(), isNull);
  });

  test('joinFamily: kode dirapikan, dikirim ke RPC', () async {
    final s = svc((req) async {
      expect(req.url.path, '/nyatet/rest/v1/rpc/join_family');
      expect(
          jsonDecode(req.body), {'p_code': 'ABC234', 'p_display_name': 'Adik'});
      return http.Response('"f1"', 200);
    });
    expect(await s.joinFamily(' abc234 ', 'Adik'), isNull);
  });

  test('galat PostgREST dipetakan ke FamilyFailure', () async {
    Future<FamilyFailure?> withCode(String code) => svc((_) async =>
            http.Response(jsonEncode({'code': code, 'message': 'x'}), 400))
        .joinFamily('ABC234', 'Adik');
    expect(await withCode('P0002'), FamilyFailure.codeInvalid);
    expect(await withCode('P0001'), FamilyFailure.alreadyInFamily);
    expect(await withCode('42501'), FamilyFailure.notAdmin);
    expect(await withCode('XX000'), FamilyFailure.unknown);
  });

  test('createFamily memanggil RPC create_family', () async {
    final s = svc((req) async {
      expect(req.url.path, '/nyatet/rest/v1/rpc/create_family');
      expect(jsonDecode(req.body),
          {'p_family_name': 'Keluarga A', 'p_display_name': 'Ayah'});
      return http.Response('"f1"', 200);
    });
    expect(await s.createFamily('Keluarga A', 'Ayah'), isNull);
  });

  test('createInvite mengembalikan kode', () async {
    final s = svc((req) async {
      expect(req.url.path, '/nyatet/rest/v1/rpc/create_invite');
      return http.Response('"ABC234"', 200);
    });
    expect((await s.createInvite()).code, 'ABC234');
  });

  test('tanpa jaringan → offline; sesi habis → signedOut', () async {
    final off = svc((_) async => throw http.ClientException('no net'));
    expect(await off.createFamily('A', 'B'), FamilyFailure.offline);
    final out = svc((_) async => http.Response('', 200),
        token: () async => throw const AuthExpired());
    expect(await out.createFamily('A', 'B'), FamilyFailure.signedOut);
  });

  test('balasan bukan JSON (portal) → unknown, bukan exception', () async {
    final s = svc((_) async => http.Response('<html>', 200));
    expect((await s.createInvite()).failure, FamilyFailure.unknown);
    final s2 = svc((_) async => http.Response('<html>', 502));
    expect(await s2.createFamily('A', 'B'), FamilyFailure.unknown);
  });
}
