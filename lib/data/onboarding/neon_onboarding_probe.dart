import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../remote/family_service.dart';
import '../remote/neon_auth_client.dart';
import 'onboarding_store.dart';

/// Keanggotaan terakhir yang diketahui, supaya gerbang lolos saat offline.
class MembershipCache {
  static const key = 'onb.membership';

  Future<Membership?> read() async {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw == null) return null;
    return Membership.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> write(Membership? m) async {
    final prefs = await SharedPreferences.getInstance();
    if (m == null) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, jsonEncode(m.toJson()));
    }
  }
}

/// Probe gerbang dari backend Neon: masuk = sesi Neon Auth masih berlaku,
/// keluarga = baris `members` aktif (cache lokal bila offline).
class NeonOnboardingProbe implements OnboardingProbe {
  NeonOnboardingProbe({
    required this.auth,
    required this.family,
    MembershipCache? cache,
    this.household,
    this.notificationAccess,
    this.onMembership,
  }) : cache = cache ?? MembershipCache();

  final NeonAuthClient auth;
  final FamilyService family;
  final MembershipCache cache;

  /// Pemeriksa setup kantong dari DB lokal (lihat `householdSetupDone`).
  final Future<bool> Function()? household;

  /// Pemeriksa izin notifikasi Android; tanpa itu dianggap mati.
  final Future<bool> Function()? notificationAccess;

  /// Dipanggil tiap keanggotaan diketahui (untuk mengisi sesi app).
  final void Function(Membership?)? onMembership;

  @override
  Future<bool> isSignedIn() async {
    if (!await auth.hasSession()) return false;
    try {
      await auth.accessToken();
      return true;
    } on AuthExpired {
      await cache.write(null);
      return false;
    } on Object {
      // Offline, server galat, portal: percayai sesi tersimpan.
      return true;
    }
  }

  @override
  Future<bool> hasFamily() async {
    Membership? m;
    try {
      m = await family.myMembership();
      await cache.write(m);
    } on AuthExpired {
      m = null;
    } on Object {
      // Offline/server galat: pakai keanggotaan terakhir yang diketahui.
      m = await cache.read();
    }
    onMembership?.call(m);
    return m != null;
  }

  @override
  Future<bool> hasHouseholdSetup() async => await household?.call() ?? false;

  @override
  Future<bool> hasNotificationAccess() async =>
      await notificationAccess?.call() ?? false;
}
