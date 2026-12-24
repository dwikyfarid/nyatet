# config_parser — pemetaan aplikasi, normalisasi nominal, dan dedup (D-06 + D-12)

Tab `config_parser` adalah satu-satunya sumber aturan parsing. Aplikasi Android **tidak boleh** meng-hardcode pola, nama paket, atau aturan dedup: semuanya dibaca dari tab ini lewat `parser.list` / `sync.pull`.

## Kolom

| Kolom | Isi |
|---|---|
| `id` | UUID baris |
| `package_name` | Nama paket Android, mis. `com.bca.mybca`. Saat ini `TBD_*` — **jangan ditebak**, lihat §1. |
| `app_name` | Nama yang dibaca manusia (`myBCA`, `BCA mobile`, …) |
| `bank_group` | **D-12.** Grup bank untuk dedup lintas aplikasi. `myBCA` + `BCA mobile` = `bca`. |
| `pattern` | Regex dengan named capture group |
| `field_map` | JSON: capture group mana mengisi field apa + aturan normalisasi |
| `version` | Naik setiap pola diubah; aplikasi bisa menolak pola versi lebih rendah |
| `is_active` | Baris hanya dipakai bila `TRUE` |
| `updated_at` | ISO-8601, untuk sinkronisasi delta |

Baris seed: 13 (12 aplikasi target + slot cadangan; BCA muncul sebagai **dua** paket dalam satu grup). Semua `is_active = FALSE` sampai nama paket diisi dan pola lolos uji.

## 1. Mengisi nama paket (jangan menebak)

Di HP yang memasang aplikasi bank tersebut, dengan USB debugging aktif:

```bash
adb shell pm list packages | grep -iE "bca|mandiri|bri|bni|gopay|ovo|dana|shopeepay|seabank|jago|blu"
```

Salin hasilnya apa adanya ke `package_name` (mis. `package_name = com.bca.mybca`), lewat `parser.save` atau langsung di Sheet. `TBD_SLOT_CADANGAN` menunggu keputusan Q-03.

## 2. Bentuk `field_map`

```json
{
  "amount": "amount",
  "direction": null,
  "merchant": "merchant",
  "category": "category",
  "account_last4": null,
  "time": null,
  "ref": "ref",
  "direction_rules": {
    "transfer": ["transfer"],
    "in": ["received", "diterima", "menerima", "masuk"],
    "out": ["spent", "pengeluaran", "keluar"]
  },
  "amount_format": { "thousands": ",", "decimal": ".", "currency_prefixes": ["IDR", "Rp"] },
  "dup_window_sec": 120
}
```

| Key | Arti |
|---|---|
| `amount`, `merchant`, `category`, `account_last4`, `time`, `ref`, `direction` | Nama capture group di `pattern` (atau indeks angka seperti `"1"`). `null` = tidak ada di notifikasi ini. |
| `ref` | **F14.** Nama capture group nomor referensi transaksi → `parser.test.fields.ref_no`, lalu disimpan ke `transactions.ref_no`. Hanya trim spasi tepi; huruf/format tidak diubah. Tidak dipakai dedup D-12. |
| `direction_rules` | Kata kunci per arah, dicocokkan case-insensitive pada teks penuh. Prioritas: `transfer` → `in` → `out`. **Arah tidak pernah ditentukan dari tanda angka.** |
| `direction_fixed` | Alternatif `direction_rules` bila satu pola hanya mungkin satu arah (mis. pola yang selalu "Pengeluaran"). |
| `amount_format` | `thousands`, `decimal` (satu karakter atau `null`), `currency_prefixes` untuk dibuang sebelum parsing. |
| `dup_window_sec` | Jendela dedup, default 120 detik (D-12). |

Key lain ditolak (`VALIDATION`) supaya salah ketik tidak baru ketahuan di HP. Nama key-nya `ref`
(bukan `ref_no`); output `parser.test` tetap memakai nama field `ref_no` agar sama dengan kolom Sheet.

Contoh untuk notifikasi yang memuat nomor referensi:

```json
{
  "pattern": "^Transfer Rp (?<amount>[\\d.]+) ref (?<ref>[A-Za-z0-9/\\-]+) ke (?<merchant>.+)$",
  "field_map": {
    "amount": "amount", "ref": "ref", "merchant": "merchant",
    "direction_fixed": "out",
    "amount_format": { "thousands": ".", "decimal": "," }
  }
}
```
`parser.test` dengan teks `Transfer Rp 45.000 ref FT26/BCA/00123-Xy ke Toko Maju` menghasilkan
`fields: { amount: 45000, ref_no: "FT26/BCA/00123-Xy", merchant: "Toko Maju", direction: "out", … }`.

## 3. Normalisasi nominal

`amount_format` menentukan cara membaca angka. Contoh nyata:

| Teks sumber | `thousands` / `decimal` | Hasil |
|---|---|---|
| `45,800.00` | `,` / `.` | `45800` |
| `45.800,00` | `.` / `,` | `45800` |
| `Rp 1.234.567` | `.` / `,` | `1234567` |
| `1,234` (tanpa konfigurasi) | auto | `1234` (satu pemisah + kelompok 3 digit = ribuan) |
| `12,50` (tanpa konfigurasi) | auto | `12.5` (bukan kelompok 3 digit = desimal) |

Tanpa `amount_format`, aturan auto: bila ada dua pemisah, yang **paling kanan** adalah desimal; bila satu pemisah dan semua kelompok setelahnya 3 digit, itu pemisah ribuan.

Nominal **tidak pernah dibulatkan ke ribuan**. `45.800` dan `45.900` adalah dua transaksi berbeda (D-12).

## 4. Dedup lintas aplikasi (D-12)

Dua notifikasi = **duplikat** hanya bila keempatnya benar:

1. `bank_group` sama (bukan `package_name` sama — paket boleh berbeda),
2. nominal **persis sama** setelah normalisasi,
3. arah sama (`in`/`out`/`transfer`),
4. selisih waktu ≤ `dup_window_sec` (default 120 detik).

Draf yang disimpan: yang field-nya paling lengkap (`merchant`, `category`, `account_last4`); bila sama lengkap, yang **diterima lebih dulu**. Draf yang kalah **tidak dibuang**: simpan dengan tanda `duplikat` + `raw_text` dan tampilkan sebagai "duplikat — diabaikan otomatis" agar bisa dipulihkan (D-12 poin 5).

Server menyediakan referensi aturan ini sebagai endpoint `dup.check` (tanpa menyimpan apa pun), supaya aplikasi tidak menulis ulang aturan dengan caranya sendiri:

```json
{ "action": "dup.check", "params": {
  "a": {"bankGroup":"bca","amount":45800,"direction":"out","time":"2026-11-25T13:32:00+07:00","merchant":"Transportation"},
  "b": {"bankGroup":"bca","amount":45800,"direction":"out","time":"2026-11-25T13:32:20+07:00","category":"Transportasi"}
}}
```
→ `{"duplicate":true,"keep":"a","reason":"duplikat; kelengkapan sama, simpan yang diterima lebih dulu","deltaSeconds":20,"windowSeconds":120,...}`

## 5. Alur mengaktifkan satu aplikasi

1. Kumpulkan **≥5 contoh notifikasi asli** (masuk, keluar, transfer, yang ada 4 digit rekening) — prasyarat D-06.
2. Tulis `pattern` + `field_map` (`parser.save`).
3. Uji tanpa HP: `parser.test` dengan `parserId` + `text` contoh. Periksa `fields.amount`, `fields.direction`, `fields.merchant/category`.
4. Isi `package_name` dari `adb`.
5. Baru `isActive: true`. Aturan: aktif wajib punya `pattern`, `bank_group`, dan `field_map.amount`.

## 6. Status saat ini

| Aplikasi | Grup | Pola | Sumber |
|---|---|---|---|
| myBCA | `bca` | ada (teruji pada 1 contoh) | `Shared/contoh-notifikasi/contoh-notifikasi-bca.md` kasus 1a |
| BCA mobile | `bca` | ada (teruji pada 1 contoh) | idem, kasus 1b |
| Livin, BRImo, BNI (wondr), GoPay, OVO, DANA, ShopeePay, SeaBank, Jago, blu, slot cadangan | sesuai nama | **kosong** | belum ada contoh — jangan diisi tebakan |

## 7. Cara app memakainya (24 Des 2026)

- App membaca tiga aplikasi sejak awal: `com.bca.mybca.omni.android` (`bca`), `id.bmri.livin` (`mandiri`), `com.gojek.gopay` (`gopay`). Nama paket dicocokkan dengan halaman toko aplikasinya, bukan dari `adb`.
- Baris `is_active = TRUE` dicoba lebih dulu. Bila tidak ada pola yang cocok, dipakai aturan bawaan (`lib/domain/notification_parser.dart`).
- Baris aktif dengan paket baru menambah aplikasi yang ditangkap tanpa rilis baru. Sebelum mengaktifkannya, perbarui daftar aplikasi di layar izin (`step_screens.dart`) supaya pemberitahuan ke pengguna tetap benar.
- Layanan Android hanya meneruskan teks yang memuat `Rp`/`IDR` diikuti angka.
- `category`, `time`, `ref`, dan `dup_window_sec` belum dipakai app: waktu = waktu notifikasi, jendela dobel = 2 menit.
- Teks notifikasi yang tidak terbaca **tidak** disimpan, sesuai janji di layar izin (mengubah D-06 bagian `raw_text`).
