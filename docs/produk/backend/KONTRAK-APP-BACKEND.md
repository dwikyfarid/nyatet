# Kontrak app ↔ backend — hasil pencocokan FS-02

Diperiksa: `Shared/Nyatet-Backend` (skema v3 setelah F14, `APP.VERSION 1.2.0-fs02-f14`) vs repo aplikasi
`Agents/agent-d0d2dbf5-.../nyatet` (drift `schemaVersion 2`), file
`lib/data/database/app_database.dart`, `mappers.dart`, `lib/data/sync/*`, `lib/domain/allocation_repository.dart`.
Repo aplikasi **hanya dibaca**; tidak ada file di sana yang diubah.

Fixture uji transport: `docs/fixtures/` (dibuat dengan menjalankan kode backend asli, lihat `tools/make-fixtures.js`).

## Ringkasan

| Bagian | Status |
|---|---|
| Tabel `transactions`: 16 kolom (+ `ref_no` sejak F14) | **cocok** semua nama kolom; `ref_no` menunggu kolom lokal aplikasi |
| Enum `transactions.type` (`in/out/transfer/goal_deposit/goal_withdrawal`) | **cocok** |
| `members` | **beda**: aplikasi tidak punya `id` & `updated_at` (PK aplikasi = email) |
| `categories` | **beda**: aplikasi tidak punya `updated_at` |
| `budgets` | **beda**: enum `type` (`allocation/limit` vs `budget/alokasi`) + tidak ada `updated_at` |
| `goals` | **beda**: `targetDate↔due_date`, `status` tidak ada di aplikasi, `categoryId`/`createdAt` tidak ada di Sheet |
| `config_parser` | **beda**: aplikasi tidak punya `app_name`, `is_active`, `updated_at` |
| `audit_log` | **beda**: `txnId` vs `entity/entity_id`, `beforeJson/afterJson` vs `before/after` (audit aplikasi lokal saja) |
| `transaction_drafts`, `sync_queue`, `sync_meta` | **benar**: tabel lokal, tidak punya tab di Sheet |
| Kontrak `sync.push` / `sync.pull` | **beda bentuk**: nama field, `op`, bentuk balasan, asal kursor |

Kesimpulan singkat: **nama kolom hampir semua cocok, yang tidak cocok adalah format nilai, enum, kolom penanda delta (`updated_at`/`status`), dan kontrak transport.** Tidak ada tab yang hilang.

## 1. `transactions` — nama cocok, format beda

| Field aplikasi (`app_database.dart`) | Field Sheet | Status |
|---|---|---|
| `id` | `id` | cocok |
| `date` (DateTime) | `date` (teks `YYYY-MM-DD`) | **beda format** — aplikasi kirim ISO penuh (`2026-02-05T00:05:00.000Z`), server menolak: `requireDate_` hanya menerima `YYYY-MM-DD` → `VALIDATION` |
| `type` | `type` | cocok (5 nilai sama) |
| `amount` (Real/double) | `amount` (number) | cocok (server membulatkan 2 desimal) |
| `categoryId` | `category_id` | cocok |
| `account` | `account` | cocok |
| `merchant` | `merchant` | cocok |
| `note` | `note` | cocok |
| `memberEmail` | `member_email` | cocok |
| `source` | `source` | cocok (`notif/ocr/manual`) |
| `goalId` | `goal_id` | cocok |
| `receiptUrl` | `receipt_url` | cocok |
| `rawText` | `raw_text` | cocok |
| `createdAt` | `created_at` | cocok (server selalu menimpanya saat create) |
| `updatedAt` | `updated_at` | cocok |
| `isDeleted` | `is_deleted` | **beda pemakaian** — server mengabaikan `is_deleted` pada create/update; hapus hanya lewat `op:'delete'` |

Catatan tanggal: server menyimpan **tanggal lokal WIB**, bukan UTC. Aplikasi yang mengirim
`date.toUtc()` untuk transaksi pukul 00:00–06:59 WIB akan menghasilkan tanggal **satu hari lebih awal**.

## 2. `members`

| Aplikasi | Sheet | Status |
|---|---|---|
| `email` (primary key) | `email` | **beda kunci** — Sheet pakai `id`, `email` hanya unik secara data |
| `name`, `role`, `status`, `joinedAt` | `name`, `role`, `status`, `joined_at` | cocok |
| — | `id` | **tidak ada di aplikasi**; dibutuhkan `member.setRole` / `member.remove` |
| — | `updated_at` | **tidak ada di aplikasi**; dibutuhkan untuk pull delta |

## 3. `categories`

| Aplikasi | Sheet | Status |
|---|---|---|
| `id`, `name`, `type`, `icon`, `isActive` | `id`, `name`, `type`, `icon`, `is_active` | cocok |
| — | `updated_at` | **tidak ada di aplikasi** — tanpa ini baris hasil `sync.pull` tidak bisa di-merge/dibandingkan |

## 4. `budgets`

| Aplikasi | Sheet | Status |
|---|---|---|
| `id`, `month`, `categoryId`, `limitAmount`, `allocatedAmount` | `id`, `month`, `category_id`, `limit_amount`, `allocated_amount` | cocok |
| `type = 'allocation' \| 'limit'` | `type = 'alokasi' \| 'budget'` | **beda enum** — `budget.save` menolak `allocation`/`limit` dengan `VALIDATION` |
| — | `updated_at` | **tidak ada di aplikasi** |
| primary key `id` (uuid lokal) | kunci unik `(month, category_id, type)` | **beda model** — server upsert per kunci itu; aplikasi bisa membuat dua baris untuk kategori+bulan yang sama |

## 5. `goals`

| Aplikasi | Sheet | Status |
|---|---|---|
| `id`, `name`, `targetAmount`, `monthlyAllocation`, `isDeleted` | `id`, `name`, `target_amount`, `monthly_allocation`, `is_deleted` | cocok |
| `targetDate` | `due_date` | **beda nama** (tipe sama: tanggal) |
| `categoryId` | — | **tidak ada di Sheet**; aplikasi menyimpan tapi tidak dipakai UI mana pun |
| `createdAt` | — | **tidak ada di Sheet** |
| — | `status` (`active`/`done`) | **tidak ada di aplikasi**; tanpa ini status "done" manual hilang saat pull |
| `updatedAt` | `updated_at` | cocok |

Progres tujuan tidak disimpan di kedua sisi (dihitung dari transaksi) — konsisten.

## 6. `config_parser`

| Aplikasi | Sheet | Status |
|---|---|---|
| `id`, `packageName`, `bankGroup`, `pattern`, `fieldMap`, `version` | `id`, `package_name`, `bank_group`, `pattern`, `field_map`, `version` | cocok |
| — | `app_name` | **tidak ada di aplikasi** (dipakai untuk label antrean draf) |
| — | `is_active` | **tidak ada di aplikasi** — aplikasi tidak bisa tahu parser mana yang boleh dipakai; 13 baris seed semuanya `is_active=false` |
| — | `updated_at` | **tidak ada di aplikasi** |
| `pattern` NOT NULL | `pattern` boleh kosong (`''` untuk yang belum punya contoh) | **beda** — baris kosong tetap masuk, jadi `is_active` wajib ada |

## 7. `audit_log`

| Aplikasi | Sheet | Status |
|---|---|---|
| `id`, `ts`, `memberEmail`, `action` | `id`, `ts`, `member_email`, `action` | cocok |
| `txnId` | `entity` + `entity_id` | **beda bentuk** |
| `beforeJson` / `afterJson` | `before` / `after` | **beda nama** |

Audit di aplikasi hanya lokal (mencatat versi yang kalah saat LWW) dan tidak pernah dikirim; Sheet punya audit server sendiri. Tidak ada jalur sinkron — lihat P6.

## 8. Kontrak transport (`sync.push` / `sync.pull`)

| Aplikasi (`sync_transport.dart`, `sync_engine.dart`) | Backend (`docs/API.md`) | Status |
|---|---|---|
| `SyncRecord{tableName, rowId, action, payload}` | `mutation{entity, op, data, updatedAt}` | **beda nama field** |
| `action: 'upsert'` (create/update/delete semua 'upsert') | `op: 'create' \| 'update' \| 'delete'` | **beda** — `upsert` ditolak `BAD_REQUEST` |
| `Future<void> push(...)` | balasan `{results[{index,ok,row,action,conflict}], applied, failed}` | **beda** — aplikasi menandai semua baris antrean sukses tanpa melihat hasil per mutasi |
| `pull(...) → Map<String, List<row>>` | `{serverTime, since, truncated, entities:{tab:{rows,count,truncated,nextSince}}}` | **beda bentuk** |
| kursor = `DateTime.now()` HP | kursor = `serverTime` server | **beda** — jam HP yang lebih maju membuat baris server terlewat permanen |
| `_apply` hanya menangani `transactions` | pull mengirim 6 entity | **beda** — members/categories/budgets/goals/config_parser diabaikan tanpa error |
| queue hanya untuk `transactions` | `sync.push` memang hanya menerima `transactions` | **cocok**, tapi tulisan `budgets`/`goals` di aplikasi tidak pernah masuk antrean sama sekali |
| — | `sync.push` maks 200 mutasi, `op:'create'` boleh membawa `id` klien | belum dipakai aplikasi |

## Keputusan PM (D-22) dan statusnya

**P1 — SELESAI (D-22).** `goal_deposit` kini boleh dibuat anggota bila `goal_id` valid, tujuan belum
terhapus, dan `member_email` = dirinya (`assertTxnMemberAllowed_` memaksa). `goal_withdrawal` tetap admin,
CRUD tujuan tetap admin. Diubah di `src/06_transactions.gs` **dua tempat**: `txnValidateCreate_` dan
`txnApplyPatch_` (bukan hanya `assertCanEdit_`). Kode baru memeriksa `type === 'goal_withdrawal'`,
bukan seluruh `GOAL_TYPES`.

**D-23 — sisa inkonsistensi, diputuskan: jangan dilonggarkan.** Anggota bisa membuat setoran tetapi
tetap **tidak bisa mengubah/menghapusnya**, juga bila miliknya sendiri dan ≤7 hari; batas 7 hari (D-05)
tidak berlaku untuk setoran anggota, dan koreksi hanya admin (tercatat di `audit_log`). Alasan PM:
mengecilkan setoran = menarik dana tujuan tanpa persetujuan admin, progres turun diam-diam. `FORBIDDEN`
kini spesifik: `"Setoran tujuan hanya bisa dikoreksi admin."` / `"Penarikan tujuan hanya bisa dikoreksi admin."`
Perilaku ini dikunci uji (`D-23: anggota tidak bisa mengubah/menghapus setoran tujuan, pesannya spesifik`).

**P2 — aplikasi menyesuaikan.** Server tetap ketat `YYYY-MM-DD` (lokal WIB). Pesan `VALIDATION` sekarang
menyebut `contoh: 2026-02-05`, kata `WIB`, dan nilai yang terbaca — supaya log klien langsung menunjuk
penyebabnya. Batas baca dinaikkan ke 40 karakter hanya agar ISO sampai ke pesan itu, bukan untuk diterima.

**P3 — aplikasi menyesuaikan** ke `alokasi`/`budget`; server tidak menerima alias (`allocation`/`limit`).

**P4 — `sync.push` tetap transactions saja**; master data lewat endpoint khusus. (a) **Baru dikerjakan:**
`category.save`, `goal.save`, dan `budget.save` sekarang memakai `id` klien saat create (idempoten),
sebelumnya ketiganya mengabaikannya (`category.save` menurunkan id dari hash nama, `goal.save`/`budget.save`
memakai `newId_()`). (b) `budget.save` tetap upsert per `(month, category_id, type)`; `id` baru diabaikan
bila baris kunci sudah ada. (c) Tidak ada action push gabungan.

**P5 — aplikasi** menghapus `goals.category_id`; Sheet tidak berubah.
**P6 — aplikasi** menyimpan audit lokal; Sheet tetap audit server.
**P7 — aplikasi** menambah `id` + `updated_at` anggota; email tetap PK lokal.

## Temuan awal (sebelum keputusan)

**P1 — Setoran tujuan oleh anggota (SELESAI, D-22).**
Backlog v5 **D-20**: "setoran tujuan boleh dilakukan anggota" karena itu transaksi miliknya sendiri.
Dulu backend menolak: `txnValidateCreate_`/`txnApplyPatch_`/`assertCanEdit_` memanggil `requireAdmin_`
untuk semua `GOAL_TYPES`, dan `docs/API.md` menulis "setoran/penarikan tujuan hanya admin".
Aplikasi (`allocation_repository.dart:256 deposit`) membolehkan anggota — jadi aplikasi benar menurut D-20,
backend tertinggal. Sekarang `goal_deposit` boleh anggota; `goal_withdrawal` + CRUD tujuan tetap admin.
Lihat §Keputusan PM di atas untuk sisa inkonsistensi yang belum dilonggarkan.

**P2 — Format `date` (diputuskan).** Aplikasi mengirim `YYYY-MM-DD` tanggal lokal WIB; server tetap
ketat dan menolak ISO. Pesan `VALIDATION` menyebut contoh format + nilai terbaca (dikerjakan backend).

**P3 — Enum `budgets.type` (diputuskan).** Aplikasi menyesuaikan ke `alokasi`/`budget`; server tidak
menerima alias.

**P4 — Sinkronisasi master data (diputuskan).** `sync.push` tetap `transactions` saja; antrean aplikasi
memanggil endpoint khusus (`budget.save`, `goal.save`, `category.save`, `member.*`). Ketiga endpoint tulis
sekarang menerima `id` klien saat create (dikerjakan), `budget.save` tetap upsert per kunci, dan tidak ada
action push gabungan.

**P5 — `goals.category_id` (diputuskan).** Dihapus dari aplikasi; Sheet tidak berubah.

**P6 — `audit_log` (diputuskan).** Tetap lokal di aplikasi; Sheet tetap audit server.

**P7 — Identitas anggota (diputuskan).** Aplikasi menyimpan `id` server + `updated_at` anggota; email
tetap PK lokal. Kontrak server tidak berubah.

## F1/F2 — siap dipakai Flutter Dev (kontrak lengkap di `docs/API.md`)

Tidak ada endpoint baru: F1 memakai `ping`/`me`/`setup.createFamily`, F2 memakai
`member.add`/`member.list`/`member.remove`/`member.setRole`. Yang berubah di backend:

| Hal | Sebelum | Sekarang |
|---|---|---|
| `setup.createFamily` pada anggota terundang | balasan selalu `role:"admin"` (salah) | `role` dibaca dari Sheet; anggota tetap `member`, tidak ada buku kedua |
| `me` | `{email,name,role,memberId,family,needsFamilySetup}` | + `status` (`active`/`invited`) + `joinedAt`, dan `memberId`/`status`/`joinedAt` bernilai `null` saat belum punya keluarga |
| `member.add` untuk undangan yang masih `invited` | `CONFLICT` (retry gagal) | sukses idempoten `alreadyInvited:true`, baris sama, tanpa duplikat |

Alur singkat: `ping` → login Google → `me` (`needsFamilySetup`?) → `setup.createFamily` →
`me` lengkap. Undangan: admin `member.add` (status `invited`) → orang itu login dengan email tersebut
(status jadi `active`, `joined_at` terisi, audit `member_activate`) → `member.list` menampilkan status.
Backend **tidak mengirim email** (scope OAuth hanya email+profile); admin memberi tahu secara manual.
Sesi tidak disimpan server: setiap request membawa ID token baru; `UNAUTHENTICATED` = login ulang,
bukan retry. Anggota yang dicabut langsung `FORBIDDEN` karena status dibaca ulang tiap request.

## F12 — hapus akun (D-33): kontrak siap, aplikasi belum punya jalur

Dua action baru, keduanya hapus sungguhan (bukan `is_deleted`) dan idempoten:

| Action | Siapa | Param | Balasan sukses |
|---|---|---|---|
| `account.delete` | anggota mana pun untuk akunnya sendiri; admin hanya bila tidak ada anggota aktif lain (admin terakhir → arahkan ke `family.delete`) | — | `{deleted, alreadyDeleted:false, memberId, transactionsAnonymized, auditsScrubbed}` |
| `family.delete` | admin terakhir | `confirmName` = nama keluarga persis | `{deleted, alreadyDeleted:false, familyId, rowsRemoved, mappingsRemoved, fileTrashed}` |

Data pribadi yang benar-benar hilang saat `account.delete`: baris `members`, email di
`transactions.member_email` (jadi `deleted:<memberId>`), email/nama di `audit_log`, pemetaan
`fam:<email>` di Script Properties, dan `meta.owner` bila itu email tersebut. Transaksi **tidak**
dihapus (D-33: data keluarga, total/budget anggota lain tidak boleh berubah) — UI menampilkan
"Anggota dihapus" untuk `member_email` berawalan `deleted:`. `family.delete` menghapus semua baris
7 tab, trash file, hapus semua pemetaan + meta, dan menyimpan jejak non-PII di `sys:audit`.

Yang perlu Flutter Dev siapkan: tombol hapus akun + konfirmasi, penanganan `needsFamilySetup:true`
sesudahnya (keluar dari sesi lokal), serta dialog "ketik nama keluarga" untuk admin terakhir.
Detail lengkap: `docs/API.md` §F12.

## D-34 — budget hanya untuk kategori pengeluaran (sudah ditegakkan)

`budget.save` menolak **budget** dan **alokasi** untuk kategori `type='in'` dengan `VALIDATION`
dan pesan yang menyebut nama + tipe kategori (`error.meta.categoryType`). Seed/template tetap tidak
membuat baris budget; kategori keluar tidak berubah (regresi lulus). Aplikasi tidak perlu memanggil
`budget.save` untuk kategori pemasukan.

## F5/D-42 — unggah foto nota: siap dipakai aplikasi

`receipt.upload` (auth anggota, base64 di body JSON, bukan multipart) → `{fileId, url, name, mimeType,
size, idempotent}`. Simpan `url` ke `transactions.receipt_url`; `fileId` boleh disimpan untuk inspeksi.
Kunci idempotensi = `uploadKey` klien (UUID baris antrean) atau hash isi gambar; unggahan ulang
mengembalikan file yang sama (`idempotent:true`), tidak pernah membuat file ganda. Nama file
`nota-<tanggal>-<hash12>`, tanpa email/nama. Batas 1 MB, tipe ditentukan dari isi (JPEG/PNG/WEBP/HEIC).
Anggota dicabut `FORBIDDEN`. Folder per keluarga; `family.delete` ikut men-trash folder nota.

Yang perlu aplikasi lakukan: kirim base64 (bukan path file), sertakan `uploadKey` yang stabil per baris
antrean, tangani `idempotent:true` sebagai sukses, dan **jangan** menandai antrean sukses sebelum menerima
`fileId`. Timeout eksekusi = gagal sementara, bukan sukses. Detail + angka waktu: `docs/API.md` §F5.

## F14 — nomor referensi transaksi: backend siap, aplikasi perlu kolom lokal

`transactions.ref_no` (teks, nullable, maks 64) ada di **akhir** header. `txn.create`/`txn.update`
menerima `ref_no`; `txn.list`/`txn.get`/`sync.pull` mengembalikannya; baris lama = `null`. Nilai tidak
diubah hurufnya, hanya spasi tepi dibuang; **tidak unik dan tidak dipakai dedup D-12**. Sheet v2
di-migrasi otomatis saat dibaca (header ditambahkan di kanan, kolom lama tidak bergeser).

Parser notifikasi: `field_map.ref` = nama capture group; `parser.test.fields.ref_no` mengembalikan
nilainya. Key-nya `ref`, bukan `ref_no`.

Yang perlu aplikasi: tambah kolom lokal `ref_no` (opsional) + kirim lewat payload/halaman detail; tidak
ada perubahan kontrak transport. Fixture: `docs/fixtures/12-f14-ref-no.json`.

## Perbaikan di sisi aplikasi (untuk Flutter Dev, saya tidak mengubahnya)

| # | File:baris | Masalah |
|---|---|---|
| F1 | `lib/data/database/mappers.dart:9` | `date` dikirim `toUtc().toIso8601String()`; server butuh `YYYY-MM-DD` lokal WIB (P2: server tidak akan melonggar) |
| F2 | `lib/data/repository/transaction_repository.dart:74, 126, 161` | semua mutasi ber-`action:'upsert'`; soft delete harus `op:'delete'`, update `op:'update'` |
| F3 | `lib/data/sync/sync_transport.dart:5-28` | bentuk `SyncRecord` ≠ `mutation{entity,op,data,updatedAt}`; `push` harus mengembalikan hasil per mutasi; `pull` harus mengembalikan `{entities,serverTime,truncated}` |
| F4 | `lib/data/sync/sync_engine.dart:33-39, 62` | tandai antrean sukses hanya bila `results[i].ok`; baris `stale` → timpa lokal dengan `row`; kursor = `serverTime`, bukan jam HP |
| F5 | `lib/data/sync/sync_engine.dart:44-52` | `_apply` membuang members/categories/budgets/goals/config_parser tanpa jejak |
| F6 | `lib/data/database/app_database.dart:88-92` | enum `BudgetType` (`allocation`/`limit`) ≠ Sheet (`alokasi`/`budget`) |
| F7 | `lib/data/database/app_database.dart:113-126` | `targetDate`→`due_date`; tambah `status`; putuskan `categoryId`/`createdAt` (P5) |
| F8 | `lib/data/database/app_database.dart:64-74` | `members` tanpa `id` & `updated_at` (P7) |
| F9 | `lib/data/database/app_database.dart:76-86, 98-109, 128-139` | `categories`/`budgets` tanpa `updated_at`; `config_parser` tanpa `app_name`, `is_active`, `updated_at` |
| F10 | `lib/domain/allocation_repository.dart:138, 173, 239` | tulis `budgets`/`goals` langsung ke DB tanpa `enqueueSync` → tidak pernah tersinkron |
| F11 | `lib/domain/allocation_repository.dart:256, 282` | `deposit`/`withdraw` tidak memeriksa role; D-22: deposit anggota sah, `withdraw` admin. D-23: jangan sediakan jalan edit/hapus setoran bagi anggota; tampilkan pesan `Setoran tujuan hanya bisa dikoreksi admin.` dari server |
| F12 | `lib/data/database/app_database.dart:133` | `pattern` NOT NULL; parser nonaktif dari Sheet ber-`pattern:''` — wajib gate dengan `is_active` |

## Fixture uji transport

`docs/fixtures/` — semua `response` adalah keluaran nyata `handleRequest_` (bukan contoh karangan):

| File | Isi |
|---|---|
| `01-setup-createFamily.json` | `setup.createFamily` sukses (idempotent) |
| `02-sync-push-batch.json` | satu batch create + update + delete, `applied:3 failed:0` |
| `03-sync-pull-since.json` | `sync.pull` dengan `since`, 6 entity + `nextSince` |
| `04-error-over-allocation.json` | `OVER_ALLOCATION` + `meta{pemasukan,totalAlokasi,selisih}` |
| `05-error-schema-mismatch.json` | `SCHEMA_MISMATCH` saat header diubah manual |
| `06-budget-save-allocation-ok.json` | alokasi tersimpan (`isPlan:false`) + `summary` |
| `07-f1-login-setup-family.json` | F1: `me` tanpa keluarga → setup → `me` lengkap → setup idempotent |
| `08-f2-invite-member.json` | F2: undang → kirim ulang → login pertama aktif → `member.list` |
| `09-f12-delete-account.json` | F12: anggota hapus akun → transaksi tetap berpenanda → `me` terputus → idempoten |
| `10-f12-delete-family.json` | F12: konfirmasi salah ditolak → hapus keluarga → idempoten → anggota lain terputus |
| `11-f5-receipt-upload.json` | F5: unggah nota → ulang dengan kunci sama (`idempotent:true`) → bukan gambar ditolak |
| `12-f14-ref-no.json` | F14: create dengan/tanpa `ref_no` → list → update → >64 ditolak |

Buat ulang: `node tools/make-fixtures.js`.
