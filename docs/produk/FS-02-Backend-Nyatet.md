# FS-02 — Backend Apps Script + Template Sheet + Role di Server

Status: **kode selesai & teruji secara lokal (61/61 uji lulus)**. Skema **v2 / D-08 v4** (7 tab: goals, alokasi, setoran tujuan) + revisi **D-12** (dedup lintas bank). Belum diuji terhadap Google asli — butuh akun Google admin + OAuth client ID Android.

Kode & dokumentasi lengkap: [`Nyatet-Backend/`](Nyatet-Backend/) · arsip: `Nyatet-Backend/Nyatet-Backend-FS02.zip`
Template Sheet siap unggah: `Nyatet-Backend/template/Nyatet-Template.xlsx`

## Isi paket

| Bagian | File |
|---|---|
| API Apps Script | `src/00_constants` … `src/12_parser_ref` (13 file, ±2.700 baris) + `src/appsscript.json` |
| Template Sheet | `template/Nyatet-Template.xlsx` (6 tab) + `template/*.csv` + `template/template-spec.json` |
| Instruksi deploy | `docs/DEPLOY.md` |
| Kontrak API | `docs/API.md` |
| Aturan parsing & dedup | `docs/CONFIG-PARSER.md` |
| Uji otomatis | `test/run.js` + `test/mock-gas.js` (`node test/run.js`) |

## Kriteria terima FS-02

- [x] **7 tab + header sesuai D-08 v4**: `transactions` (16, ada `goal_id`), `members` (7), `categories` (6), `budgets` (7, ada `type`+`allocated_amount`), `goals` (8), `config_parser` (9, ada `bank_group`), `audit_log` (8). Template: `Nyatet-Backend/template/Nyatet-Template.xlsx`. Dibuat otomatis oleh `setup.createFamily`; `verifyTemplate()` mencetak status header. Uji: header dibandingkan literal dengan PRD; `Sheet1` bawaan dihapus.
- [x] **API transaksi + LockService**: `txn.list/get/create/update/delete`, `sync.push` (batch ≤200), `sync.pull` (delta sejak cursor). Semua endpoint tulis lewat `LockService.getScriptLock()` + `tryLock(20 dtk)`; bila lock tidak didapat → `LOCK_TIMEOUT` dan **tidak ada** baris ditulis (diuji).
- [x] **Role divalidasi di server**: klien hanya mengirim Google ID token; server verifikasi ke `tokeninfo` (cek `aud` = `CLIENT_ID`, `email_verified`) lalu ambil role dari tab `members`. Parameter email/role dari klien tidak pernah dipercaya. Anggota: hanya lihat miliknya, edit miliknya ≤7 hari (168 jam), tidak bisa hapus, tidak bisa kelola kategori/budget/parser/anggota.
- [x] **Scope OAuth HP hanya `email` + `profile`**: backend hanya butuh ID token; akses Sheet/Drive dijalankan Apps Script atas nama akun deployer (PRD hlm. 6).
- [x] **Batasan tabel D-03 di API**: filter baca per anggota termasuk di `sync.pull` dan `report.summary`; hapus = soft delete + entri `audit_log`; `created_at` selalu dari server supaya batas 7 hari tidak bisa diakali.

Tambahan yang ikut selesai (dibutuhkan F1/F2/F7/F8): setup keluarga idempotent, undang/keluarkan/ubah role anggota (undangan aktif otomatis saat login pertama), kategori + budget dengan indikator ok/amber/merah, ringkasan bulanan per kategori & per anggota, `config_parser` baca-untuk-semua/tulis-admin.

## Bukti uji (lokal, bukan Google)

`node test/run.js` → **61/61 lulus**, mencakup: skema 6 tab, token kosong/palsu/`aud` salah/email belum verifikasi ditolak, `CONFIG_MISSING` bila `CLIENT_ID` kosong, undangan→aktif, pencabutan akses, admin terakhir tidak bisa diturunkan, 8 kasus penegakan role, batas edit 7 hari, soft delete + isi `audit_log` before/after, LWW (`stale` + audit), pull delta, batch >200 ditolak, item batch gagal sebagian, formula injection, budget amber/merah, dan lock (akuisisi, pelepasan, timeout tanpa tulis).

Uji berjalan di Node dengan mock `SpreadsheetApp`/`LockService`/`PropertiesService`/`CacheService`/`UrlFetchApp`. **Yang belum terbukti:** perilaku Google asli (redirect Web App, izin OAuth, kuota, urutan sel, validasi data Sheet, latensi `tokeninfo`).

## Revisi D-17 — "pengeluaran" ≠ setoran tujuan

PM menemukan celah: `totals.out` (out + goal_deposit) dipakai UI sebagai "pengeluaran", sehingga belanja terlihat lebih besar padahal uangnya pindah ke dana tujuan.

- `report.summary.totals` sekarang membawa empat angka terpisah: **`masuk`** (`in` + `goal_withdrawal`), **`terpakai`** (`out` saja = konsumsi), **`disisihkan`** (`goal_deposit`), **`sisaKas`** (`masuk − terpakai − disisihkan`).
- `in`/`out`/`net` tetap ada hanya untuk kompatibilitas (`out` = keluar kas = terpakai + disisihkan; `net` = `sisaKas`). Dokumentasi API menandainya eksplisit "jangan dipakai untuk label pengeluaran".
- Ditambah `counts` (jumlah transaksi per angka) dan `queries` (`txn.list` untuk `masuk`/`terpakai`/`disisihkan`/`transfer`) supaya drill-down D-16 berlaku juga untuk kartu beranda.
- F7 budget: realisasi dihitung dari `terpakai` saja (`spent_basis: 'terpakai'`). Setoran tujuan **tidak** memakan budget konsumsi walau memakai kategori yang sama — diuji dengan budget Rp 1.000.000, konsumsi Rp 250.000, setoran Rp 7.000.000 → `spent` tetap Rp 250.000 (25%), bukan 725%.
- Query kelompok konsumsi (`by_category` dengan `type=out`, budget, alokasi) sekarang menyertakan `excludeType: 'goal_deposit'` secara eksplisit; `txn.list` menerima `types` (daftar tipe) dan `excludeType`.
- Uji tambahan (4): empat angka + alias `net`, budget tidak termakan setoran, konsistensi `totals.queries`/`by_category.query` dengan `txn.list` (termasuk grup `disisihkan`), dan aturan yang sama untuk scope anggota.

## Revisi D-08 v4 — alokasi & tujuan dana (F10, D-13/D-15/D-16)

- **Skema v2.** `budgets` dapat `type` (`budget`|`alokasi`) + `allocated_amount`; kunci unik `(month, category_id, type)`. Tab baru **`goals`** (`id, name, target_amount, monthly_allocation, due_date, status, updated_at, is_deleted`). `transactions` dapat `goal_id` + tipe `goal_deposit`/`goal_withdrawal`. Total 7 tab.
- **Endpoint baru:** `goal.list`, `goal.save`, `goal.delete`. `budget.save` menerima `type` + `allocatedAmount`. `txn.list` dapat filter `goalId`, `excludeType`, `uncategorized` untuk drill-down.
- **Aturan yang ditegakkan server:**
  - total alokasi satu bulan ≤ pemasukan (`type=in`) bulan itu → `OVER_ALLOCATION` dengan `error.meta {pemasukan,totalAlokasi,selisih}` dan pesan "alokasi lebih Rp X dari pemasukan";
  - pemasukan bulan itu belum ada → alokasi **tetap** disimpan sebagai rencana, balasan `isPlan: true` (`belumDialokasikan` = 0 karena belum bisa dihitung);
  - alokasi ≤ budget kategori yang sama; budget tidak boleh diturunkan di bawah alokasi yang sudah ada (pesannya menyebut kedua angka);
  - alokasi/budget/tujuan hanya admin; **setoran & penarikan tujuan juga admin** (F10: anggota hanya melihat);
  - soft delete + `updated_at` di semua jalur; hapus tujuan tidak menghapus transaksi setorannya (audit + drill-down tetap utuh).
- **D-16 (angka konsisten):** setiap grup di `report.summary` membawa `query`; uji memastikan `txn.list(query)` menghasilkan **jumlah baris & total yang sama** untuk semua grup kategori, anggota, transfer, dan realisasi alokasi.
- **Kas:** `goal_deposit` dihitung sebagai uang keluar, `goal_withdrawal` sebagai uang masuk (`totals.in/out` + `totals.goal_deposit/goal_withdrawal`), sehingga neraca kas tetap balance; `transfer` tetap tidak dihitung.
- **Progres tujuan:** hanya dari transaksi setoran/penarikan; `status` = `tercapai` / `on_track` / `kurang`, dengan `status_text` yang selalu memuat persen + nominal dan (bila ada tenggat) kebutuhan per bulan vs alokasi per bulan. Rumus: `months_left` = bulan kalender sampai tenggat (inklusif), `required_monthly = ceil(sisa/bulan)`. Tanpa tenggat → status `kurang` + sisa nominal.
- **Uji baru (13):** alokasi sebagai rencana, blokir over-allocation + isi pesan/meta, alokasi ≤ budget & larangan menurunkan budget, isolasi antar bulan + upsert, CRUD tujuan + role, status on-track vs kurang, progres dari setoran/penarikan, validasi tautan `goal_id`, larangan anggota menyetor, neraca kas dengan setoran, konsistensi drill-down semua grup, ringkasan alokasi dashboard, `goals` di `sync.pull`.

Catatan migrasi: `SCHEMA_VERSION = 2`. Spreadsheet v1 akan ditolak `SCHEMA_MISMATCH` (server tidak menebak kolom). Belum ada data nyata, jadi jalur termudah = buat buku baru; kalau sudah ada data, tambahkan kolom manual sesuai urutan `src/00_constants.gs` lalu jalankan `verifyTemplate()`.

## Revisi D-12 — dedup lintas aplikasi satu bank

PM menetapkan D-12 (revisi D-06): satu transaksi BCA mengirim **dua** notifikasi dari paket berbeda, jadi hash `sumber` saja tidak cukup.

Yang berubah di backend:

- `config_parser` dapat kolom **`bank_group`** (kolom ke-4). `myBCA` + `BCA mobile` sama-sama grup `bca`, jadi 13 baris seed (12 aplikasi + slot, BCA 2 paket).
- Aturan dedup dijadikan **data**, bukan kode: `field_map.amount_format` (pemisah ribuan/desimal per bank), `field_map.direction_rules` (arah dari kata "spent"/"Pengeluaran", bukan tanda angka), `field_map.dup_window_sec` (default 120 dtk).
- Endpoint baru: **`parser.test`** (admin) menguji pola terhadap teks contoh dan mengembalikan `fields.amount` ternormalisasi + arah; **`dup.check`** (semua anggota) adalah referensi aturan D-12 — duplikat hanya bila grup bank sama **dan** nominal persis sama **dan** arah sama **dan** selisih ≤ jendela; sekaligus menyarankan draf mana yang disimpan (field paling lengkap, seri → yang lebih dulu).
- Baris `config_parser` hanya bisa diaktifkan bila punya `pattern`, `bank_group`, dan `field_map.amount`; key `field_map` yang tidak dikenal ditolak.
- Pola BCA dari `contoh-notifikasi-bca.md` sudah masuk sebagai data dan **diuji pada dua teks asli**: keduanya menghasilkan nominal `45800` + arah `out` + grup `bca`. `is_active` tetap `FALSE` dan `package_name` tetap `TBD_*` — sesuai instruksi PM untuk tidak menebak nama paket (perlu `adb shell pm list packages`).
- Uji baru (9): pola BCA dua teks, normalisasi `45,800.00`→`45800` dan `45.800,00`→`45800` serta auto-deteksi `1,234`/`12,50`, dedup sama/beda 1 rupiah/beda bank/beda arah/>2 menit/grup kosong, pemilihan draf terakhir, validasi konfigurasi, dan sinkronisasi template dengan kode.

**Belum di backend (sengaja):** draf `duplikat` disimpan di antrean lokal HP (F3/F4), bukan di Sheet — jadi tidak ada perubahan skema `transactions`. Aturan "jangan sampai dua draf duplikat sama-sama dikonfirmasi" adalah perilaku antrean (tim Flutter), bukan API.

## Yang belum bisa diuji / belum ada tanpa akun Google

1. **Deploy nyata & izin OAuth** — butuh akun admin keluarga untuk `Deploy → Web app` dan menyetujui scope `spreadsheets` + `drive.file` + `script.external_request`.
2. **ID token asli** — `CLIENT_ID` dari OAuth client Android (dibuat tim Flutter/di Cloud Console) belum ada; tanpa itu semua endpoint terautentikasi sengaja gagal `CONFIG_MISSING`.
3. **Perilaku `LockService` di bawah permintaan bersamaan nyata** — diuji hanya dengan simulasi (lock dipaksa sibuk).
4. **Kuota Apps Script** (6 menit/eksekusi, batas harian UrlFetch) dan latensi pembacaan Sheet nyata belum diukur.
5. **Upload foto nota (F5)** belum dibuat; `receipt_url` saat ini menerima URL http(s) dari klien.
6. **Pola regex `config_parser`** baru terisi untuk BCA (2 paket, teruji pada 1 contoh masing-masing). Aplikasi lain kosong sampai ada contoh (D-06). `package_name` semua baris masih `TBD_*` karena PM minta tidak menebak — perlu `adb shell pm list packages` di HP yang memasang aplikasi banknya; slot ke-12 menunggu Q-03.

## Yang dibutuhkan dari tim lain

| Untuk | Kebutuhan |
|---|---|
| Flutter Dev | `CLIENT_ID` Android (package name + SHA-1) → server butuh nilainya di Script Property `CLIENT_ID`. Kontrak: `docs/API.md`. Untuk F3: baca `bank_group`, `field_map`, `dup_window_sec` dari `config_parser`; **jangan** hardcode grup bank/normalisasi nominal/dedup — rujukannya `docs/CONFIG-PARSER.md` dan endpoint `parser.test` + `dup.check`. |
| PM Keuangan | Konfirmasi: (a) satu deployment per keluarga vs satu deployment melayani banyak keluarga (lihat `docs/DEPLOY.md` §7), (b) zona waktu selain WIB, (c) daftar `package_name` final 12 aplikasi (Q-03). |
| QA Android | Uji endpoint dengan ID token asli: alur setup → undang anggota → anggota login → coba baca/edit/hapus data admin (harus `FORBIDDEN`), edit >7 hari (`FORBIDDEN`), hapus (`FORBIDDEN`). |

Backlog PM tidak saya ubah (file itu milik PM); centang FS-02 silakan dilakukan PM setelah uji di akun Google asli.
