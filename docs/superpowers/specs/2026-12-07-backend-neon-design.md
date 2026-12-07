# Backend Nyatet di Neon — desain

Tanggal: 7 Des 2026 · Status: usulan, menunggu persetujuan Dwiky

## Keputusan
- Dwiky (7 Des): backend = **Neon Postgres**, bukan Supabase. Menggantikan bagian
  "Supabase" di `2026-12-05-login-gabung-izin-design.md`; alur login/gabung/izin di
  sana tetap berlaku.
- Cek akun Supabase 7 Des: belum pernah ada database Nyatet di sana, jadi tidak ada data
  yang dipindah. Kita mulai dari nol.

## Kenapa ini muat di Neon gratis
| Batas Free | Nilai | Taksiran Nyatet |
|---|---|---|
| Storage | 1 GB per project | 50–100 MB/tahun untuk ±100 keluarga |
| Compute | 100 CU-jam/bulan, tidur setelah 5 mnt | sync tiap 15 mnt, query kecil |
| Transfer | 5 GB/bulan | delta JSON kecil |
| Auth | 60.000 MAU | jauh di atas kebutuhan |

Bila jatah habis, compute berhenti sampai bulan berikutnya, tetapi data tidak hilang.
App tetap jalan offline (drift), jadi antrean sync hanya tertunda.
Efek tidur: permintaan pertama setelah sepi butuh ±1 dtk lebih lama. Itu bisa diterima
karena sync jalan di latar.

## Arsitektur
```
Flutter (drift lokal, offline-first)
  │ 1. google_sign_in → Google ID token
  ▼
Neon Auth (Managed Better Auth, provider Google)
  │ 2. tukar ID token → sesi → JWT pendek (±15 mnt)
  ▼
Neon Data API (HTTPS, mirip PostgREST)  ← Authorization: Bearer <JWT>
  │ 3. cek JWT via JWKS, isi auth.user_id(), jalankan RLS
  ▼
Postgres (skema nyatet, RLS per keluarga + peran)
```
- Tidak ada server sendiri. Logika khusus (buat keluarga, kode undangan, gabung)
  memakai fungsi Postgres `SECURITY DEFINER` yang dipanggil lewat Data API `/rpc/...`.
- SDK resmi Neon hanya untuk JS. Dart memanggil endpoint HTTP langsung (`dio`/`http`):
  `POST <auth>/sign-in/social` (body `provider: google`, `idToken`), lalu `GET <auth>/token`
  untuk JWT. Token sesi disimpan di `flutter_secure_storage`.
- `NeonSyncTransport` menggantikan `NoopSyncTransport` dengan kontrak `SyncTransport` yang sama
  (push transaksi, pushMaster, pull delta sejak `serverTime`).

## Skema (ringkas)
Semua tabel punya `id uuid`, `family_id uuid`, `updated_at timestamptz` (diisi trigger
server), dan `is_deleted` bila datanya bisa dihapus.
- `families(id, name, created_by, created_at)`
- `members(id, family_id, user_id → neon_auth.user, email, name, role admin|member, status)`
  dengan `unique(user_id)`: 1 akun = 1 keluarga.
- `invites(code char(6), family_id, created_by, expires_at, used_by, used_at)`
- `transactions`, `categories`, `budgets`, `goals`, `audit_log`: kolom sama dengan tabel drift
  (`app_database.dart`), plus `family_id` dan `member_user_id`. Nominal `numeric(15,0)`.
- `config_parser`: global (bukan per keluarga), hanya bisa dibaca app.
- Tabel kantong ikut desain `2026-12-07-kantong-design.md` (branch `claude/project-thread-pjku8j`).

## RLS (aturan peran di server)
Fungsi bantu: `nyatet.my_family()` dan `nyatet.my_role()` dari `members where user_id = auth.user_id()`.
| Aturan | Policy |
|---|---|
| Hanya lihat data keluarga sendiri | `family_id = my_family()` di semua tabel |
| Anggota hanya lihat transaksi miliknya | select transaksi: `my_role()='admin' or member_user_id = auth.user_id()` |
| Anggota edit milik sendiri ≤7 hari | update: milik sendiri dan `created_at > now() - interval '7 days'` |
| Anggota tidak bisa hapus | update `is_deleted` hanya admin (trigger cek) |
| Kategori, budget, undangan | tulis hanya admin |
| Tidak ada DELETE fisik | tidak ada policy delete; hapus = soft delete |

RPC: `create_family(name)`, `create_invite()` (admin, 6 huruf, 7 hari, sekali pakai),
`join_family(code)`, `leave_family()`, `delete_my_account()` (F12).

## Yang perlu disiapkan Dwiky
1. Buat akun Neon (gratis), 1 project `nyatet`, region Singapura (`aws-ap-southeast-1`).
2. Aktifkan Neon Auth dan Data API di branch `main`, lalu isi Google OAuth Client ID.
3. OAuth Client ID Android (SHA-1) + Web di Google Cloud. Ini sudah tercatat di tahap 2 rencana lama.
4. Beri saya connection string (lewat secret, bukan chat) supaya migrasi dan uji SQL bisa dijalankan.

## Tahap (menggantikan tahap 1–3 rencana 5 Des)
1. **Spike login** (paling berisiko): uji Google ID token → Neon Auth → JWT → Data API dari Flutter.
   Bila Neon Auth menolak ID token dari HP, cadangannya Data API memverifikasi JWT Google langsung
   (IdP eksternal, JWKS Google). RLS tetap sama.
2. **Skema + RLS + RPC** sebagai file migrasi SQL di `backend/neon/`, dengan uji SQL per aturan peran.
3. **Login + keluarga** di app (layar Buat/Gabung, bagikan kode).
4. **NeonSyncTransport**: push/pull, last-write-wins, versi lama ke `audit_log`.

## Risiko
- Dukungan Flutter native untuk Neon Auth belum terbukti (lihat spike).
- Neon Auth dan Data API relatif baru, jadi API bisa berubah. Kode HTTP dikumpulkan di satu kelas.
- Data ada di server milik Dwiky, bukan di Drive keluarga. Ini sama dengan keputusan Supabase.
