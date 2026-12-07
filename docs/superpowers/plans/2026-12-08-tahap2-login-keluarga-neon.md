# Tahap 2 — Login Google + Keluarga (Neon) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans. Steps use `- [ ]`.

**Goal:** Langkah Masuk dan Keluarga di gerbang tol memakai backend Neon sungguhan: login Google → sesi Neon Auth → JWT → RPC `create_family` / `join_family` / `create_invite`; peran admin/anggota dari server.

**Architecture:** Lapisan `lib/data/remote/` (klien HTTP murni, teruji dengan `MockClient`): `NeonAuthClient` (ID token Google → cookie sesi → JWT dari `/token`), `DataApiClient` (PostgREST + RPC, galat → kode), `FamilyService` (keanggotaan, buat/gabung/undang). `NeonOnboardingProbe` menggantikan flag tiruan. Keanggotaan disimpan lokal supaya offline tetap lolos gerbang.

**Tech Stack:** `http` (sudah ada), `google_sign_in` 7, `flutter_secure_storage` (token sesi), `share_plus` (bagikan kode).

**Spec:** `docs/superpowers/specs/2026-12-05-login-gabung-izin-design.md` + `docs/superpowers/specs/2026-12-07-backend-neon-design.md`

## Global Constraints
- Auth base `https://ep-fragrant-lab-bi2myoq7.neonauth.c-5.ap-southeast-1.aws.neon.tech/nyatet/auth`; Data API `https://ep-fragrant-lab-bi2myoq7.apirest.c-5.ap-southeast-1.aws.neon.tech/nyatet/rest/v1`.
- `serverClientId` = Web client `123628447971-vjqolmdnu77l1k46m8e5bt9qprvcu8jr.apps.googleusercontent.com`. Scope Google hanya email + profil.
- Login: `POST <auth>/sign-in/social` `{provider:"google", idToken:{token}}` → cookie `__Secure-neon-auth.session_token` → `GET <auth>/token` → `{token: JWT}` (±15 mnt) → `Authorization: Bearer` ke Data API.
- RPC: `create_family(p_family_name, p_display_name)`, `join_family(p_code, p_display_name)`, `create_invite()`; galat `P0001` sudah punya keluarga, `P0002` kode tidak berlaku, `42501` hanya admin, `28000` belum masuk.
- Kode undangan 6 huruf `[A-Z2-9]`, dibagikan lewat share sheet Android tanpa tautan.
- Token sesi tidak boleh di SharedPreferences (pakai secure storage). Jangan simpan JWT ke disk.

## Review Focus
- JWT kedaluwarsa (15 mnt) di tengah pemakaian: klien minta ulang `/token` sebelum memanggil Data API, tidak gagal diam-diam.
- Sesi dicabut / cookie tidak berlaku (`/token` 401): dianggap keluar, gerbang kembali ke Masuk, data lokal tidak dihapus.
- Offline saat app dibuka setelah login: gerbang tetap lolos dari keanggotaan tersimpan.
- Kode diketik huruf kecil / spasi: diterima (server meng-uppercase + trim; app juga).
- Batal di pemilih akun Google: tidak ada pesan galat, tetap di langkah Masuk.

## Tugas
1. **`NeonAuthClient`** (`lib/data/remote/neon_auth_client.dart`, tes `test/neon_auth_client_test.dart`): `signInWithGoogle(String idToken) → AuthUser{id,email,name}`, `accessToken() → String` (cache JWT, minta ulang bila sisa < 60 dtk), `hasSession()`, `signOut()`. Token sesi lewat `SessionTokenStore` (antarmuka; `SecureSessionTokenStore` + palsu di tes). `/token` 401 → `clear()` + `AuthExpired`.
2. **`DataApiClient` + `FamilyService`** (`lib/data/remote/data_api_client.dart`, `family_service.dart`, tes `test/family_service_test.dart`): `rpc(name, args)`, `select(table, query)`; galat PostgREST → `DataApiException(code)`. `FamilyService.myMembership() → Membership?` (sub dari JWT, `members?user_id=eq.<sub>&status=eq.active`), `createFamily`, `joinFamily`, `createInvite`; kegagalan → `FamilyFailure {alreadyInFamily, codeInvalid, notAdmin, signedOut, offline, unknown}`.
3. **Probe + sesi** (`lib/data/onboarding/neon_onboarding_probe.dart`, `MembershipCache` di prefs `onb.membership`): `isSignedIn` = sesi ada; `hasFamily` = keanggotaan tersimpan (diperbarui dari server bila online); setelah keanggotaan dimuat, `sessionProvider` = email/peran/nama dari server. Tes `test/neon_onboarding_probe_test.dart`.
4. **Layar Masuk + Keluarga** (`lib/ui/onboarding/sign_in_step.dart`, `family_step.dart`, tes `test/family_step_test.dart`): Masuk dengan Google (batal = diam); Keluarga: `Buat buku keluarga baru` (nama keluarga + nama kamu) / `Gabung dengan kode` (kode + nama kamu), pesan galat per `FamilyFailure`.
5. **Undang anggota** (Pengaturan, admin): `Undang anggota` → `createInvite` → share sheet `Kode gabung Nyatet: ABC234 (berlaku 7 hari)`. Tes widget dengan share palsu.
6. **Sambung app**: `onboardingProbeProvider` = `NeonOnboardingProbe`; gerbang tetap `!kReleaseMode` kecuali `--dart-define=ONBOARDING=true` (login Google masih mode Testing, belum boleh mengunci pengguna rilis). `google_sign_in` dibungkus `GoogleIdTokenSource` supaya tes tanpa plugin.
