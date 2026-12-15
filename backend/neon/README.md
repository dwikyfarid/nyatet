# Backend Nyatet (Neon)

Desain: `docs/superpowers/specs/2026-12-07-backend-neon-design.md`.

- `migrations/` — SQL berurutan, dijalankan sebagai pemilik database. `0001_init.sql` = tabel, RLS, RPC.
- `tests/rls_test.sql` — satu blok `DO` yang menguji semua aturan peran lalu selalu gagal
  dengan pesan `SEMUA LULUS (n)` (rls_test 24, kantong_test 8, pribadi_test 16) supaya data uji di-rollback. Pesan lain = ada yang gagal.

Menjalankan: konektor Neon (`run_sql`) atau `psql "$DATABASE_URL" -f <file>`.
Jangan simpan connection string di repo.
