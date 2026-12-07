import 'package:http/http.dart' as http;

import 'data_api_client.dart';
import 'neon_auth_client.dart';

/// Keanggotaan akun ini di satu buku keluarga.
class Membership {
  const Membership({
    required this.familyId,
    required this.role,
    required this.name,
    required this.email,
  });

  factory Membership.fromJson(Map<String, dynamic> j) => Membership(
        familyId: j['family_id'] as String,
        role: j['role'] as String,
        name: (j['name'] as String?) ?? '',
        email: (j['email'] as String?) ?? '',
      );

  final String familyId;

  /// `admin` atau `member` (sama dengan `MemberRole`).
  final String role;
  final String name;
  final String email;

  bool get isAdmin => role == 'admin';

  Map<String, Object> toJson() =>
      {'family_id': familyId, 'role': role, 'name': name, 'email': email};
}

/// Alasan gagal yang ditampilkan ke pengguna.
enum FamilyFailure {
  alreadyInFamily,
  codeInvalid,
  notAdmin,
  signedOut,
  offline,
  unknown
}

/// Hasil [FamilyService.createInvite].
class InviteResult {
  const InviteResult({this.code, this.failure});
  final String? code;
  final FamilyFailure? failure;
}

/// Buat/gabung keluarga dan undangan lewat RPC Neon.
class FamilyService {
  FamilyService(this.api);

  final DataApiClient api;

  /// Keanggotaan aktif akun ini, atau `null` bila belum punya keluarga.
  Future<Membership?> myMembership() async {
    final sub = jwtSubject(await api.accessToken());
    if (sub == null) throw const AuthExpired();
    final rows = await api.select('members', {
      'select': 'family_id,role,name,email',
      'user_id': 'eq.$sub',
      'status': 'eq.active',
    });
    return rows.isEmpty ? null : Membership.fromJson(rows.first);
  }

  /// Buat buku keluarga baru; akun ini jadi admin. `null` = berhasil.
  Future<FamilyFailure?> createFamily(String familyName, String displayName) =>
      _guard(() => api.rpc('create_family', {
            'p_family_name': familyName.trim(),
            'p_display_name': displayName.trim(),
          }));

  /// Gabung dengan kode undangan; akun ini jadi anggota. `null` = berhasil.
  Future<FamilyFailure?> joinFamily(String code, String displayName) =>
      _guard(() => api.rpc('join_family', {
            'p_code': normalizeInviteCode(code),
            'p_display_name': displayName.trim(),
          }));

  /// Buat kode undangan (admin): 6 huruf, 7 hari, sekali pakai.
  Future<InviteResult> createInvite() async {
    String? code;
    final f = await _guard(
        () async => code = await api.rpc('create_invite') as String?);
    return InviteResult(code: code, failure: f);
  }

  Future<FamilyFailure?> _guard(Future<Object?> Function() call) async {
    try {
      await call();
      return null;
    } on AuthExpired {
      return FamilyFailure.signedOut;
    } on http.ClientException {
      return FamilyFailure.offline;
    } on DataApiException catch (e) {
      return switch (e.code) {
        'P0001' => FamilyFailure.alreadyInFamily,
        'P0002' => FamilyFailure.codeInvalid,
        '42501' => FamilyFailure.notAdmin,
        '28000' => FamilyFailure.signedOut,
        _ => FamilyFailure.unknown,
      };
    } on Object {
      // Balasan tak terduga (HTML portal, JSON rusak, TLS): jangan lempar.
      return FamilyFailure.unknown;
    }
  }
}

/// Kode undangan seperti yang disimpan server: tanpa spasi, huruf besar.
String normalizeInviteCode(String raw) =>
    raw.replaceAll(RegExp(r'\s'), '').toUpperCase();
