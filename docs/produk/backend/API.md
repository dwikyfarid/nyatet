# API Nyatet — Apps Script Web App

Semua permintaan: `POST` ke Web App URL, body JSON. `Content-Type: text/plain;charset=utf-8` (menghindari preflight), ikuti redirect (`curl -L`).

```json
{
  "action": "txn.create",
  "idToken": "<Google ID token dari google_sign_in>",
  "params": { }
}
```

Balasan selalu:

```json
{ "ok": true,  "data": { }, "serverTime": "2026-01-10T04:00:00.000Z", "version": "1.0.0-fs02" }
{ "ok": false, "error": { "code": "FORBIDDEN", "message": "..." }, "serverTime": "...", "version": "..." }
```

`GET ?action=ping` hanya untuk health check.

## Kode error

| Code | Arti | Tindakan klien |
|---|---|---|
| `UNAUTHENTICATED` | Token kosong/palsu/kedaluwarsa, `aud` salah, email belum diverifikasi | login ulang |
| `CONFIG_MISSING` | Script Property `CLIENT_ID` belum diisi | perbaiki deployment |
| `NO_FAMILY` | Email belum punya buku keluarga | panggil `setup.createFamily` |
| `FORBIDDEN` | Role tidak berhak / bukan pemilik data / lewat 7 hari / anggota dicabut | tampilkan pesan, jangan ulangi |
| `NOT_FOUND` | id tidak ada atau sudah dihapus | hapus baris lokal |
| `VALIDATION` | Input salah (field/tipe/daterange/enum/nominal) | perbaiki form |
| `CONFLICT` | id duplikat, nama kategori dobel, anggota sudah ada | muat ulang data |
| `OVER_ALLOCATION` | Total alokasi bulan itu > pemasukan tercatat (F10/D-15). `error.meta` = `{pemasukan,totalAlokasi,selisih}` | kurangi alokasi; pesan menyebut selisihnya |
| `SCHEMA_MISMATCH` | Header tab diubah manual / spreadsheet masih skema v1 | perbaiki Sheet / buat buku baru |
| `LOCK_TIMEOUT` | Penulis lain sedang memegang lock >20 s | coba lagi (backoff) |
| `UNKNOWN_ACTION` | action tidak dikenal | bug klien |
| `INTERNAL` | Kesalahan tak terduga (detail hanya di log server) | kirim sebagai error generik |

## Daftar action

| Action | Auth | Param | Data balasan |
|---|---|---|---|
| `ping` | — | — | `{pong, version, schemaVersion, serverTime}` |
| `setup.createFamily` | token | `familyName?` | `{family:{id,name,url,created}, role}` — idempotent (F1). `role` = role **tersimpan di Sheet**, bukan selalu admin |
| `me` | token | — | `{email, name, role, memberId, status, joinedAt, family, needsFamilySetup}` |
| `receipt.upload` | anggota | `data` (base64/data URL), `uploadKey?`, `date?`, `txnId?` | `{fileId, url, name, mimeType, size, idempotent}` — simpan `url` ke `transactions.receipt_url` (D-42) |
| `account.delete` | token | — | `{deleted, alreadyDeleted, memberId?, transactionsAnonymized?, auditsScrubbed?}` — **hapus sungguhan** (D-33) |
| `family.delete` | token (admin terakhir) | `confirmName` | `{deleted, alreadyDeleted, familyId?, rowsRemoved?, mappingsRemoved?, fileTrashed?}` — hapus semua data keluarga (D-33) |
| `txn.list` | anggota | `month?, from?, to?, type?, categoryId?, member?, goalId?, uncategorized?, excludeType?` | `{transactions[], count}` (anggota: hanya miliknya) |
| `txn.get` | anggota | `id` | `{transaction}` |
| `txn.create` | anggota | `txn:{date,type,amount,category_id?,account?,merchant?,note?,member_email?,source?,receipt_url?,raw_text?,goal_id?,ref_no?,id?}` — `date` **wajib** `YYYY-MM-DD` (tanggal lokal WIB); `type` ∈ `in|out|transfer|goal_deposit|goal_withdrawal`; `goal_deposit` boleh anggota (D-22), `goal_withdrawal` admin | `{row, action:'create'}` |
| `txn.update` | anggota | `id, patch:{…, ref_no?}, updatedAt?` — **D-23:** transaksi `goal_deposit`/`goal_withdrawal` hanya admin | `{row, action:'update'|'stale', conflict?}` |
| `txn.delete` | anggota | `id, updatedAt?` — **D-23:** transaksi `goal_deposit`/`goal_withdrawal` hanya admin | `{row, action:'delete'}` (soft delete, admin saja) |
| `member.list` | anggota | — | `{members[]}` tanpa yang berstatus `removed` |
| `member.add` | admin | `email, name?, role?` | `{member, invited:true, alreadyInvited?}` — kirim ulang undangan = sukses idempoten; anggota `active` → `CONFLICT` |
| `member.setRole` | admin | `id, role` | `{member}` |
| `member.remove` | admin | `id` | `{member}` |
| `category.list` | anggota | `includeInactive?` | `{categories[]}` |
| `category.save` | admin | `id?, name, type, icon?, isActive?` — `id` saat create = id klien (P4a) | `{category}` |
| `category.deactivate` | admin | `id` | `{category}` |
| `budget.list` | anggota | `month?` | `{budgets[]}` — hanya kategori `type=out` yang bisa punya budget/alokasi (D-34) |
| `budget.save` | admin | `month, categoryId, type:'budget'|'alokasi', limitAmount? / allocatedAmount?, id?` — `id` hanya dipakai bila baris kunci itu belum ada | `{budget, isPlan, summary}` (upsert per bulan+kategori+type). **D-34:** kategori `type=in` ditolak `VALIDATION` |
| `goal.list` | anggota | `status?, includeDeleted?` | `{goals[]}` berisi progres (lihat §Tujuan dana) |
| `goal.save` | admin | `id?, name, targetAmount, monthlyAllocation?, dueDate?, status?` — `id` baru saat create = id klien (P4a) | `{goal}` + progres |
| `goal.delete` | admin | `id` | `{goal, collected}` (soft delete) |
| `parser.list` | anggota | — | `{parsers[]}` termasuk `bank_group` (dibaca app untuk parsing + dedup) |
| `parser.save` | admin | `packageName, bankGroup?, appName?, pattern?, fieldMap?, version?, isActive?` | `{parser}` |
| `parser.test` | admin | `parserId` **atau** `pattern`+`fieldMap`, plus `text` | `{matched, groups, fields:{amount_raw,amount,direction,merchant,category,account_last4,time}, bankGroup, appName}` |
| `dup.check` | anggota | `a{...}, b{...}, windowSec?` | `{duplicate, keep:'a'|'b'|null, reason, deltaSeconds, windowSeconds, completeness:{a,b}}` |
| `audit.list` | admin | `entityId?, limit?` | `{audit[]}` terbaru dulu |
| `report.summary` | anggota | `month?` | lihat di bawah |
| `sync.push` | anggota | `mutations:[{entity:'transactions', op:'create'|'update'|'delete', data, updatedAt?}]` ≤200 | `{results[], applied, failed, serverTime}` |
| `sync.pull` | anggota | `since?, entities?` ∈ `transactions, members, categories, budgets, goals, config_parser` | `{serverTime, since, truncated, entities:{tab:{rows[],count,truncated,nextSince}}}` |

### `report.summary` — cockpit bulanan (F8 + F10)

```json
{
  "month": "2026-02", "scope": "family",
  "totals": {
    "masuk": 1000000, "terpakai": 275000, "disisihkan": 0, "sisaKas": 725000,
    "in": 1000000, "out": 275000, "net": 725000,
    "count": 4, "transfer_count": 1, "goal_deposit": 0, "goal_withdrawal": 0,
    "counts": { "masuk": 4, "terpakai": 4, "disisihkan": 0, "transfer": 1 },
    "queries": {
      "masuk":      { "month": "2026-02", "types": "in,goal_withdrawal" },
      "terpakai":   { "month": "2026-02", "type": "out", "excludeType": "goal_deposit" },
      "disisihkan": { "month": "2026-02", "type": "goal_deposit" },
      "transfer":   { "month": "2026-02", "type": "transfer" }
    }
  },
  "by_category": [
    { "category_id": "cat_makan", "name": "Makan", "type": "out", "count": 2, "total": 250000,
      "query": { "month": "2026-02", "categoryId": "cat_makan", "type": "out" } }
  ],
  "by_member": [
    { "email": "bapak@example.com", "type": "out", "count": 2, "total": 250000,
      "query": { "month": "2026-02", "member": "bapak@example.com", "type": "out" } }
  ],
  "transfers": { "count": 1, "total": 300000, "query": { "month": "2026-02", "type": "transfer" } },
  "budgets": [
    { "category_id": "cat_makan", "name": "Makan", "limit_amount": 300000, "spent": 250000,
      "remaining": 50000, "percent": 83, "level": "amber",
      "query": { "month": "2026-02", "categoryId": "cat_makan", "type": "out" } }
  ],
  "allocations": [
    { "category_id": "cat_makan", "name": "Makan", "allocated_amount": 200000, "spent": 250000,
      "remaining": -50000, "over_allocation": true, "percent": 125,
      "query": { "month": "2026-02", "categoryId": "cat_makan", "type": "out" } }
  ],
  "allocation_summary": { "pemasukan": 1000000, "totalAlokasi": 200000,
                          "belumDialokasikan": 800000, "isPlan": false },
  "goals": [
    { "id": "g1", "name": "Dana Sekolah", "target_amount": 10000000, "monthly_allocation": 1000000,
      "collected": 6400000, "remaining": 3600000, "percent": 64, "due_date": "2026-12-15",
      "months_left": 11, "required_monthly": 327273, "shortfall_monthly": null,
      "status": "on_track",
      "status_text": "on-track — 64% (Rp 6.400.000 dari Rp 10.000.000), sisa 11 bulan, …",
      "query": { "goalId": "g1" } }
  ]
}
```

Arti angka:

| Field | Arti |
|---|---|
| `totals.masuk` | uang masuk ke kas: `type=in` **+** `goal_withdrawal` |
| `totals.terpakai` | **konsumsi saja**: `type=out`. Ini yang boleh dilabeli "pengeluaran" (D-17) |
| `totals.disisihkan` | `goal_deposit` — uang pindah ke tujuan dana, **bukan** belanja |
| `totals.sisaKas` | `masuk − terpakai − disisihkan` |
| `totals.in` / `totals.out` / `totals.net` | **kompatibilitas saja**: `in` = `masuk`, `out` = keluar kas (`terpakai + disisihkan`), `net` = `sisaKas`. Jangan pakai `out` untuk label "pengeluaran" |
| `totals.counts` | jumlah transaksi penyusun tiap angka (`masuk`, `terpakai`, `disisihkan`, `transfer`) |
| `totals.queries` | query `txn.list` yang menghasilkan baris & total sama untuk tiap angka |
| `budgets[].level` | `ok` (<80%), `amber` (≥80%), `red` (≥100%) — F7 |
| `budgets[].spent_basis` | selalu `terpakai`: setoran tujuan tidak memakan budget konsumsi (D-17) |
| `allocations[]` | realisasi (`type=out`) dibanding rencana alokasi; `over_allocation` bila realisasi > alokasi |
| `by_category[].basis` | `terpakai` untuk `type=out`, `disisihkan` untuk `goal_deposit`, `masuk` untuk `in`/`goal_withdrawal` |
| `allocation_summary.pemasukan` | hanya `type=in` bulan itu (bukan `goal_withdrawal`) — dasar aturan F10 |
| `allocation_summary.isPlan` | `true` bila pemasukan bulan itu belum ada; alokasi = rencana |
| `goals[].status` | `tercapai` / `on_track` / `kurang` (status_text selalu menyertakan persen + nominal) |

**Kontrak D-16:** setiap grup agregat membawa `query`. `txn.list` dengan `query` itu **wajib** mengembalikan himpunan yang sama: jumlah baris = `count`, jumlah nominal = `total`/`spent`. Uji otomatis memeriksa ini untuk semua grup (kategori, anggota, transfer, alokasi) **dan** untuk `totals.queries`. Jangan menghitung agregat dengan rumus lain di klien.

**D-17 — "pengeluaran" ≠ setoran tujuan:** query kelompok konsumsi (`by_category` dengan `type=out`) dan query `terpakai` selalu menyertakan `excludeType=goal_deposit`, sehingga drill-down "pengeluaran" tidak pernah menarik setoran tujuan — termasuk bila setoran itu diberi kategori konsumsi yang sama. Budget (F7) memakai basis yang sama (`spent_basis: 'terpakai'`).

### Tujuan dana (F10)

- Progres **hanya** dari transaksi `goal_deposit` (menambah) dan `goal_withdrawal` (mengurangi); tidak ada angka yang ditebak.
- `months_left` = jumlah bulan kalender dari bulan berjalan sampai bulan `due_date` (inklusif). `required_monthly = ceil(sisa / months_left)`.
- `status`: `tercapai` bila terkumpul ≥ target (atau `status=done`); `on_track` bila `monthly_allocation ≥ required_monthly`; selain itu `kurang` dengan `shortfall_monthly`.
- Tanpa `due_date`, status `kurang` dan `status_text` menyebut sisa nominal.
- `goal_deposit` / `goal_withdrawal` **wajib** menyertakan `goal_id` yang ada dan belum dihapus; tipe lain **dilarang** membawa `goal_id`.
- **D-22:** setoran tujuan (`goal_deposit`) **boleh dibuat anggota** karena itu transaksi miliknya sendiri; `member_email` dipaksa ke email pemanggil, jadi anggota tidak bisa menyetor atas nama orang lain (`FORBIDDEN`). **Penarikan tujuan** (`goal_withdrawal`) dan CRUD tujuan (nama/target/tenggat/status) tetap **admin**.
- **D-23 — koreksi setoran/penarikan tujuan hanya admin:** anggota boleh **membuat** setoran (D-22) tetapi **tidak boleh mengubah atau menghapusnya**, juga bila itu miliknya sendiri dan masih ≤7 hari. Alasannya: mengecilkan setoran = menarik dana tujuan tanpa persetujuan admin, dan progres turun diam-diam. `FORBIDDEN` membawa pesan spesifik untuk aplikasi: `"Setoran tujuan hanya bisa dikoreksi admin."` (penarikan: `"Penarikan tujuan hanya bisa dikoreksi admin."`). Koreksi oleh admin tercatat di `audit_log`.

### `parser.test` dan `dup.check` (D-06/D-12)

Keduanya **tidak menulis apa pun**. `parser.test` memakai pola yang tersimpan (`parserId`) atau pola yang dikirim langsung — berguna untuk memvalidasi regex sebelum diaktifkan. `dup.check` adalah referensi aturan dedup lintas aplikasi satu bank: duplikat hanya bila `bankGroup` sama **dan** nominal persis sama **dan** arah sama **dan** selisih waktu ≤ `windowSec` (default 120). `amount` pada `dup.check` harus sudah berupa angka hasil normalisasi (bukan teks "45,800.00").

Contoh:

```json
{ "action":"parser.test", "params": { "parserId":"<id>", "text":"You spent IDR 45,800.00 at Transportation." } }
```
```json
{ "ok":true, "data": { "matched":true, "bankGroup":"bca", "appName":"myBCA",
  "groups": { "amount":"45,800.00", "merchant":"Transportation" },
  "fields": { "amount_raw":"45,800.00", "amount":45800, "direction":"out",
              "merchant":"Transportation", "category":null,
              "account_last4":null, "time":null } } }
```

Detail konvensi `field_map`, normalisasi nominal, dan `bank_group`: `docs/CONFIG-PARSER.md`.

## F1 — login Google, sesi, dan setup keluarga

Alur yang harus dilakukan aplikasi setiap kali dibuka:

1. `GET ?action=ping` — cek Web App hidup (`{pong:true, version, schemaVersion}`).
2. Login `google_sign_in` → dapat **ID token** (bukan access token).
3. `me` dengan `idToken` itu.
   - `needsFamilySetup: true` → tampilkan layar "Buat buku keluarga" → `setup.createFamily`.
   - `needsFamilySetup: false` → pakai `family`, `role`, `status` untuk memilih tampilan admin/anggota.
4. Simpan `family.id` (`spreadsheetId`) hanya untuk ditampilkan; **jangan pernah mengirim role/familyId**
   di params — server mengabaikannya dan memakai Sheet.

Tidak ada cookie/sesi server. Setiap request membawa ID token; server memverifikasinya ke Google
(`aud` harus = Script Property `CLIENT_ID`, `email_verified=true`), lalu membaca role dari tab `members`.
Token di-cache server 300 detik, tetapi status anggota tetap dibaca ulang tiap request sehingga
anggota yang dicabut langsung ditolak.

**Login pertama, belum punya keluarga**

```json
{ "action": "me", "idToken": "<token>", "params": {} }
```
```json
{ "ok": true, "data": {
  "email": "bapak@example.com", "name": "Bapak",
  "role": null, "memberId": null, "status": null, "joinedAt": null,
  "family": null, "needsFamilySetup": true
} }
```

**Buat keluarga (idempotent)**

```json
{ "action": "setup.createFamily", "idToken": "<token>", "params": { "familyName": "Keluarga Contoh" } }
```
```json
{ "ok": true, "data": {
  "family": { "id": "<spreadsheetId>", "name": "Keluarga Contoh",
              "url": "https://docs.google.com/spreadsheets/d/<spreadsheetId>/edit",
              "created": true },
  "role": "admin"
} }
```
Panggilan kedua untuk email yang sama: `created:false`, `family.id` sama, **`role` sesuai Sheet**.
Pengguna yang sudah diundang ke keluarga lain lalu memanggil endpoint ini **tidak** menjadi admin —
`role` tetap `member` dan tidak ada buku kedua yang dibuat.

**Sesudah masuk**

```json
{ "ok": true, "data": {
  "email": "ibu@example.com", "name": "Ibu", "role": "member",
  "memberId": "m_123", "status": "active", "joinedAt": "2026-12-26T02:11:00.000Z",
  "family": { "id": "<spreadsheetId>", "name": "Keluarga Contoh",
              "url": "https://docs.google.com/spreadsheets/d/<spreadsheetId>/edit",
              "schemaVersion": 3 },
  "needsFamilySetup": false
} }
```

Error yang mungkin muncul di F1:

| Code | Kapan | Tindakan aplikasi |
|---|---|---|
| `UNAUTHENTICATED` | token kosong/kedaluwarsa, `aud` bukan aplikasi ini, email Google belum diverifikasi | login ulang (`google_sign_in`), jangan retry token yang sama |
| `CONFIG_MISSING` | Script Property `CLIENT_ID` belum diisi | perbaiki deployment; bukan kesalahan user |
| `FORBIDDEN` | email sudah dicabut admin, atau pemetaan keluarga ada tapi baris `members` tidak ada | tampilkan pesan; jangan buat keluarga baru |
| `NO_FAMILY` | rute anggota dipanggil sebelum `setup.createFamily` | panggil `me`, arahkan ke setup |

## F2 — undang anggota via email

1. Admin memanggil `member.add` dengan email Google calon anggota (huruf besar/kecil tidak masalah;
   server menormalkan ke lowercase). Baris `members` dibuat dengan `status: "invited"` dan pemetaan
   email → spreadsheet disimpan, sehingga login orang itu **langsung masuk ke keluarga ini**.
2. **Backend tidak mengirim email.** Cakupan OAuth sengaja hanya email+profile, jadi tidak ada Gmail.
   Admin memberi tahu calon anggota secara manual: "login dengan email ini".
3. Login pertama calon anggota (panggilan apa pun yang butuh token, termasuk `me`) mengubah
   `status` → `active`, mengisi `joined_at`, dan mencatat `member_activate` di `audit_log`.
4. `member.list` menampilkan `status` supaya UI bisa membedakan "menunggu bergabung" (`invited`) dan
   aktif (`active`).

**Undang**

```json
{ "action": "member.add", "idToken": "<token admin>",
  "params": { "email": "anak@example.com", "name": "Anak", "role": "member" } }
```
```json
{ "ok": true, "data": { "member": {
  "id": "m_456", "email": "anak@example.com", "name": "Anak", "role": "member",
  "status": "invited", "joined_at": "", "updated_at": "2026-12-25T03:00:00.000Z"
}, "invited": true } }
```

- Kirim ulang undangan yang masih `invited` → `alreadyInvited: true`, baris sama, tanpa duplikat.
- Email sudah `active` → `CONFLICT` (pakai `member.setRole` bila hanya ingin mengubah role).
- Email pernah `removed` → baris lama dipakai ulang, kembali `invited`, `invited: true`.

**Cabut undangan / keluarkan anggota:** `member.remove` dengan `{id}` (admin). Status menjadi `removed`;
panggilan berikutnya dari email itu → `FORBIDDEN` "Akses anggota ini sudah dicabut admin."
Pemetaan email→keluarga sengaja disimpan supaya pesannya jelas (bukan `NO_FAMILY`), dan undangan ulang
memakai baris yang sama.

**Ganti role:** `member.setRole` `{id, role}` (admin). Admin terakhir tidak bisa diturunkan/dikeluarkan
(`FORBIDDEN`). Anggota biasa yang mencoba `member.add`/`setRole`/`remove` mendapat `FORBIDDEN`.

## F12 — hapus akun & buku keluarga (D-33)

Ini **hapus sungguhan**, bukan `is_deleted` (beda tegas dari soft delete transaksi D-04).
Syarat App content Play: data pribadi harus benar-benar hilang setelah panggilan berhasil.

### `account.delete` — anggota/hapus akun sendiri

```json
{ "action": "account.delete", "idToken": "<token>", "params": {} }
```
```json
{ "ok": true, "data": {
  "deleted": true, "alreadyDeleted": false,
  "memberId": "m_456", "transactionsAnonymized": 12, "auditsScrubbed": 7
} }
```

Yang **dihapus** dari server:

| Tempat | Perlakuan |
|---|---|
| `members` | baris anggota **dihapus** (bukan ditandai) |
| `transactions.member_email` | diganti `deleted:<memberId>` — transaksi tetap ada |
| `audit_log` | baris yang memuat email/nama dibersihkan: `member_email` → tombstone, email/nama di `before`/`after` → `deleted:<memberId>` / `Anggota dihapus` |
| Script Properties | pemetaan `fam:<email>` dihapus; `meta.owner` diganti tombstone bila itu email ini |
| `categories`, `budgets`, `goals`, `config_parser` | tidak menyimpan data pribadi anggota, tidak berubah |

Yang **tetap ada (sengaja)**: transaksi milik anggota itu, termasuk nominal, tanggal, kategori,
`merchant`, `note`, `raw_text`, dan `receipt_url`. D-33: transaksi adalah data keluarga; menghapusnya
akan mengubah total, budget, dan drill-down anggota lain. Identitas pemiliknya saja yang hilang —
`member_email` menjadi `deleted:<memberId>`, dan UI disarankan menampilkan label **"Anggota dihapus"**
untuk nilai berawalan `deleted:`. Karena itu `receipt_url` (bila ada) tetap menunjuk berkas yang diunggah
anggota tersebut; hapus transaksinya lewat `txn.delete` bila admin ingin berkas itu juga hilang.

Aturan siapa boleh:

- Anggota (`role=member`): boleh kapan saja, langsung berlaku.
- `role=admin`: **ditolak** `FORBIDDEN` bila masih ada anggota lain berstatus `active`
  ("Pindahkan peran admin ke anggota lain dulu"); setelah `member.setRole` memindahkan admin,
  ia menjadi member dan bisa menghapus akun.
- Admin terakhir (tidak ada anggota aktif lain): **ditolak** `FORBIDDEN` dan diarahkan ke
  `family.delete` — supaya tidak ada buku keluarga tanpa admin.
- Idempoten: panggilan kedua dari akun yang sudah terhapus → `{deleted:true, alreadyDeleted:true}`.
  Setelah itu `me` mengembalikan `needsFamilySetup: true`; aplikasi sebaiknya keluar dari sesi lokal.

### `family.delete` — admin terakhir menghapus buku keluarga

```json
{ "action": "family.delete", "idToken": "<token admin>",
  "params": { "confirmName": "Keluarga Contoh" } }
```
```json
{ "ok": true, "data": {
  "deleted": true, "alreadyDeleted": false,
  "familyId": "<spreadsheetId>", "rowsRemoved": 129,
  "mappingsRemoved": 4, "fileTrashed": true, "receiptFolderTrashed": true
} }
```

Syarat dan akibat:

- Hanya **admin** dan **admin terakhir** (tidak ada admin aktif lain). Ada admin lain → `FORBIDDEN`
  "Masih ada admin lain…turunkan admin lain dulu lewat `member.setRole`."
- `confirmName` **wajib** dan harus persis sama dengan nama keluarga (trim); salah/kosong → `VALIDATION`,
  tidak ada data yang berubah.
- Semua baris di 7 tab dihapus (header tetap, supaya file yang dipulihkan dari trash tidak rusak),
  file spreadsheet di-`setTrashed`, **semua** pemetaan `fam:<email>` yang menunjuk keluarga ini dihapus,
  `meta:<id>` dan `drive:<id>` dihapus.
- `audit_log` ikut terhapus bersama data. Jejak non-PII (`family_delete`, id keluarga, jumlah baris,
  status trash) disimpan di Script Properties `sys:audit` — tanpa email/nama.
- Semua anggota lama kehilangan akses: `me` mereka menjadi `needsFamilySetup: true`,
  dan rute anggota lain gagal `NO_FAMILY`.
- Idempoten: panggilan kedua → `{deleted:true, alreadyDeleted:true}`.
- **Folder nota ikut dihapus:** sejak F5/D-42 ada, `family.delete` men-trash folder Drive nota keluarga
  (`receiptFolderTrashed: true`) sebelum menghapus properti `drive:<id>`. Tidak ada foto nota yang
  tertinggal di Drive setelah buku keluarga dihapus.

Error F12:

| Code | Kapan | Tindakan aplikasi |
|---|---|---|
| `FORBIDDEN` | admin masih punya anggota aktif lain; bukan admin/admin terakhir; panggilan `family.delete` oleh anggota | tampilkan pesan; untuk admin, tawarkan pindahkan role dulu |
| `VALIDATION` | `confirmName` kosong/tidak cocok | minta user mengetik ulang nama keluarga |
| `UNAUTHENTICATED` | token tidak valid | login ulang |
| `NO_FAMILY` | rute anggota lain setelah keluarga/akun dihapus | arahkan ke setup/login |

## F5 — unggah foto nota ke Drive (D-42)

Aplikasi **tidak** memakai Drive API dan tidak meminta scope Drive; scope HP tetap `email` + `profile`.
Gambar dikirim ke backend, backend yang menyimpannya ke folder Drive keluarga.

### Kenapa base64 di body JSON, bukan multipart

- Apps Script `doPost` hanya memberi `e.postData.contents` sebagai string; **tidak ada parser multipart
  bawaan**. Memecah boundary sendiri rawan merusak byte biner (charset, CRLF, boundary yang muncul di
  dalam data).
- JSON + base64 memakai API resmi (`Utilities.base64Decode`), tetap satu body
  `{action,idToken,params:{data:"<base64>"}}` dengan `Content-Type: text/plain;charset=utf-8` (tanpa preflight).
- Biaya base64 ±33%: batas 1 MB menjadi ±1,4 MB teks — jauh di bawah batas body Apps Script (50 MB),
  jadi tidak menambah risiko.

### Request

```json
{ "action": "receipt.upload", "idToken": "<token>",
  "params": {
    "data": "<base64 murni atau data:image/jpeg;base64,...>",
    "uploadKey": "9f1c2e7a-...",
    "date": "2026-11-20",
    "txnId": "opsional, hanya untuk audit"
  } }
```
```json
{ "ok": true, "data": {
  "fileId": "1AbC...", "url": "https://drive.google.com/file/d/1AbC.../view",
  "name": "nota-2026-11-20-0a64610c34ac", "mimeType": "image/jpeg",
  "size": 524288, "idempotent": false
} }
```

`url` langsung sah untuk `txn.create.receipt_url` (http/https). Simpan `url` di transaksi lokal; `fileId`
boleh disimpan untuk keperluan hapus/inspeksi.

### Idempotensi (kunci yang dipakai)

- Kunci = `uploadKey` dari klien (UUID per baris antrean) **atau**, bila tidak dikirim, SHA-256 dari isi
  gambar. Kunci dicampur id keluarga, lalu di-hash: `keyHash = sha256("receipt|<familyId>|<key>")[0..12]`.
- `keyHash` disimpan di **deskripsi file** (`nyatet-receipt-key:<keyHash>`). Unggahan ulang mencari
  deskripsi itu di folder keluarga; bila ketemu, balasan memakai file yang sama dengan `idempotent: true`.
- Konsekuensi: mengirim ulang dengan `uploadKey` sama **tidak pernah** membuat file ganda, walau tanggal
  atau isi berbeda. Tanpa `uploadKey`, isi yang sama dianggap nota yang sama (dedupe by content).
- Nama file: `nota-<YYYY-MM-DD>-<keyHash>` — tanggal + id acak, **tanpa email/nama anggota**. Nama dari
  klien tidak pernah dipakai.

### Batas tegas

| Aturan | Perilaku |
|---|---|
| Ukuran > 1 MB (1.048.576 byte isi) | `VALIDATION` "Ukuran gambar N KB melebihi batas 1024 KB (1 MB)…"; tidak ada file dibuat |
| Ukuran < 64 byte | `VALIDATION` "File terlalu kecil…" |
| Bukan gambar | `VALIDATION` "Isi berkas bukan gambar yang didukung (JPEG, PNG, WEBP, HEIC)…" |
| Tipe ditentukan | dari **magic bytes** isi berkas, bukan nama/ekstensi/klaim klien |
| Base64 tidak valid | `VALIDATION` "data bukan base64 valid…" |
| Folder | satu folder per keluarga: `Nyatet Nota <hash8 familyId>`; id-nya disimpan di Script Properties |
| Audit | `receipt_upload` / `receipt_upload_reuse` (ukuran, mime, `txn_id`) — tanpa email/nama |

Tipe yang diterima: JPEG (`FF D8 FF`), PNG, WEBP (`RIFF…WEBP`), HEIC (`ftyp heic/heix/hevc/mif1/msf1`).

### Otorisasi

Rute `auth: 'member'`: hanya anggota keluarga yang statusnya aktif (atau undangan yang baru login) yang
bisa mengunggah. Anggota yang dicabut tetap `FORBIDDEN` karena status dibaca ulang tiap request. Semua
tulisan dibungkus `LockService` supaya dua unggahan berkunci sama tidak berlomba membuat dua file.

### Kuota & waktu eksekusi

- Diukur di mock GAS (`node tools/bench-receipt.js`, payload 500 KB JPEG): **median 89 ms**
  (min 56 ms, maks 99 ms) untuk base64 decode + deteksi tipe + hash + createFile tiruan. Angka ini
  **bukan** waktu Apps Script asli: latensi Drive + jaringan belum termasuk. Ukur ulang setelah deploy
  dengan `receipt.upload` 500 KB dari HP; perkiraan realistis 0,5–3 detik.
- Batas Apps Script yang relevan: eksekusi Web App maksimum **6 menit** per panggilan (akun consumer;
  Workspace lebih longgar), total waktu eksekusi harian 90 menit, dan `LockService` menunggu maksimum
  20 detik (di backend ini) sebelum `LOCK_TIMEOUT`.
- Bila eksekusi terpotong batas waktu: klien menerima halaman error/HTML, bukan JSON `ok:false`.
  Transport harus memperlakukannya sebagai **gagal sementara** dan mencoba lagi; karena `uploadKey`
  idempoten, percobaan ulang tidak menggandakan file — termasuk kasus file sempat dibuat sebelum timeout.
  Jangan menandai baris antrean `synced` sebelum menerima `{ok:true, data.fileId}`.

## F14 — nomor referensi transaksi (`ref_no`)

Transaksi bank/e-wallet sering punya nomor referensi (mis. `FT26/BCA/00123`). Nomor itu disimpan di
kolom terakhir `transactions`, **nullable**, maksimum 64 karakter.

Aturan:

- Nilai disimpan **apa adanya** (huruf besar/kecil tidak diubah, tanda `/`/`-` dipertahankan), hanya spasi
  tepi yang dibuang.
- Tidak ada constraint unik: dua transaksi boleh punya nomor referensi sama (mis. notifikasi ganda beda
  aplikasi), dan **`ref_no` tidak dipakai dedup** — D-12 tetap grup bank + nominal persis + arah sama +
  selisih ≤2 menit.
- Baris lama tanpa kolom ini dibaca sebagai `null` (bukan `""`, `-`, atau `0`); header baru ditambahkan
  otomatis di akhir saat tab pertama kali dibaca, tanpa menggeser kolom lama.
- `ref_no` >64 karakter → `VALIDATION` "ref_no maksimal 64 karakter".

```json
{ "action": "txn.create", "idToken": "<token>",
  "params": { "txn": { "date": "2026-11-20", "type": "out", "amount": 18000,
                       "category_id": "cat_makan", "ref_no": "INV/BCA/2026-0001 aB" } } }
```
```json
{ "ok": true, "data": { "row": {
  "id": "...", "date": "2026-11-20", "type": "out", "amount": 18000,
  "category_id": "cat_makan", "ref_no": "INV/BCA/2026-0001 aB", "is_deleted": false, "...": "…"
}, "action": "create" } }
```

`txn.list` / `txn.get` mengembalikan `ref_no` (atau `null`); `txn.update` menerima `patch.ref_no`.
`sync.push`/`sync.pull` membawa `ref_no` seperti kolom lain.

**Parser notifikasi (F14):** `field_map.ref` berisi nama capture group nomor referensi;
`parser.test` mengembalikan `fields.ref_no` (huruf tidak diubah). Contoh dan aturan: `docs/CONFIG-PARSER.md`.

## Protokol sinkronisasi klien

1. `sync.pull` tanpa `since` (instalasi baru). Simpan `serverTime` sebagai `cursor`.
2. Perubahan lokal masuk `sync_queue` (FS-01) → `sync.push` maksimal 200 mutasi.
3. Untuk setiap hasil `ok:false` dengan `code` `VALIDATION`/`FORBIDDEN`/`NOT_FOUND`: keluarkan dari antrean, tandai untuk ditampilkan ke user. `LOCK_TIMEOUT`/`INTERNAL`: pertahankan, coba lagi nanti.
4. `action:'stale'` + `conflict:true` → timpa baris lokal dengan `row` dari server (server menang, LWW).
5. `sync.pull` dengan `since = cursor`, lalu `cursor = serverTime`. Kalau `truncated:true`, ulangi dengan `since = nextSince` per entity.
6. Baris `is_deleted:true` pada pull = hapus lokal (soft delete), bukan abaikan.

## Contoh

```bash
curl -sL -X POST "$URL" -H 'Content-Type: text/plain;charset=utf-8' -d '{
  "action":"txn.create",
  "idToken":"'"$TOKEN"'",
  "params":{"txn":{"type":"out","amount":25000,"date":"2026-01-05",
                    "category_id":"cat_makan","merchant":"Warung","note":"sarapan"}}
}'
```

```json
{ "ok": true, "data": { "row": {
  "id": "2f1c…", "date": "2026-01-05", "type": "out", "amount": 25000,
  "category_id": "cat_makan", "account": "", "merchant": "Warung", "note": "sarapan",
  "member_email": "bapak@example.com", "source": "manual", "receipt_url": "", "raw_text": "",
  "ref_no": null,
  "created_at": "2026-01-05T04:12:00.000Z", "updated_at": "2026-01-05T04:12:00.000Z",
  "is_deleted": false }, "action": "create" }, "serverTime": "…", "version": "1.0.0-fs02" }
```

## Aturan yang ditegakkan server (tidak bisa dilewati klien)

- `id` buku keluarga & role tidak pernah diterima dari klien; keduanya hasil verifikasi token + tab `members`.
- `created_at` selalu dari server (mencegah manipulasi batas 7 hari).
- `member_email` anggota dipaksa ke email pemanggil; admin boleh mencatat atas nama anggota aktif.
- Kategori harus ada, aktif, dan tipenya cocok dengan `type` transaksi.
- `is_deleted` tidak bisa di-set lewat create/update; hanya `txn.delete` (soft delete) yang mengubahnya.
- Semua tulis lewat `LockService`; semua tulis tercatat di `audit_log`.
- Baris `config_parser` hanya bisa diaktifkan bila punya `pattern`, `bank_group`, dan `field_map.amount` — mencegah aplikasi memakai konfigurasi setengah jadi.
- **Alokasi (F10/D-15):** total alokasi satu bulan tidak boleh melebihi pemasukan (`type=in`) bulan itu → `OVER_ALLOCATION` + `error.meta.selisih`; bila pemasukan belum ada, alokasi tetap disimpan sebagai rencana dengan `isPlan: true`. Alokasi juga tidak boleh melebihi budget kategori yang sama, dan budget tidak boleh diturunkan di bawah alokasi yang sudah ada.
- **Tujuan dana:** admin membuat/mengubah/menghapus tujuan dan menetapkan target/tenggat/alokasi; **setoran boleh anggota** (D-22, atas namanya sendiri), **penarikan tetap admin**. Penghapusan tujuan = soft delete; transaksi setoran lamanya tetap ada (untuk audit + drill-down).
- **D-34 (budget = pengeluaran):** `budget.save` menolak `type='budget'` **dan** `type='alokasi'` untuk kategori `type='in'` (mis. Gaji) dengan `VALIDATION`; batas pada pemasukan tidak mengukur apa pun, dan alokasi pemakaian untuk pemasukan tidak punya arti. Seed/template tidak membuat baris budget untuk kategori masuk.
- **Tanggal (P2):** `date`/`from`/`to`/`dueDate` hanya menerima `YYYY-MM-DD` tanggal lokal WIB (contoh `2026-02-05`). Tanggal+jam/ISO ditolak `VALIDATION` dengan pesan yang menyebut contoh formatnya; tidak ada toleransi ISO.
- **Id buatan klien (P4a):** `txn.create`, `category.save`, `goal.save`, dan `budget.save` menerima `id` dari klien saat create, supaya antrean offline bisa merujuk baris yang belum ada di Sheet. Ulang dengan `id` sama = update (idempoten), bukan duplikat; `id` yang sudah dipakai baris lain = `CONFLICT` (kecuali `budget.save`, yang upsert per kunci `(month, category_id, type)` dan mengabaikan `id` baru).
