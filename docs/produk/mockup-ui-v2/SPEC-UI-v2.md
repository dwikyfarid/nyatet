# Nyatet — Spesifikasi UI v2.2 (menggantikan mockup lama)

Tanggal: 28 Nov 2026. Pemilik: Dwiky. Disiapkan oleh Claude.
Status: **v2.1 — patch hasil review UI Designer (D-70)**: kontras, target ketuk, chip → ringkasan filter, nomor transaksi, papan state, grafik Hari. v2.2 menambah **U9 Login/setup (D-74)** dan **U10 Google Sheet (D-74)**. Menggantikan `mockup-rekap-keuangan.html` (lama dipindah ke `Shared/arsip/`).
Mockup: `mockup-nyatet-v2.html` (buka di browser) + PNG per layar di folder ini.
Target: Android 360×760 dp, Flutter Material 3.

## 1. Prinsip wajib ("cockpit pesawat", dari COMPASV2)
1. Minimal. Tiap layar hanya angka inti. Detail muncul saat diketuk.
2. Normal = tanpa warna. Amber = budget 80–99%, merah = ≥100%. Selalu disertai panah ▼ dan persen, bukan warna saja. Hijau tidak dipakai (ini mengubah UX-01 lama).
3. Tidak ada paragraf penjelasan, legenda, atau tips di layar.
4. Tiap IconButton wajib punya `tooltip` (muncul saat tekan lama).
5. Tidak ada kontrol ganda. Chip = filter, tile = drill-down. Tidak ada panel filter kedua.
6. Tiap angka bisa diketuk:
   - 1 ketuk: bottom sheet "asal-usul angka" (rumus dengan nilai + daftar transaksi penyusun). Lihat layar 6.
   - Tekan lama: lompat ke tempat angka itu diedit (mis. alokasi kategori → dialog atur alokasi).
7. Hanya fakta dan angka. Tidak ada saran, skor, atau kesimpulan.
8. Format: tanggal `28 Nov 2026 09:41` (24 jam). Rupiah lengkap `Rp 1.250.000` di daftar, ringkas `12,5 jt` / `860 rb` hanya di tile.
9. Satu komponen input tanggal bersama untuk seluruh app (bukan `showDatePicker` mentah di tiap layar).
10. Layout stabil. Tidak ada elemen yang membuat konten melompat saat data dimuat (pakai skeleton setinggi kartu asli).

**Papan state — lima keadaan wajib** (satu komponen, bukan layar baru; tema gelap di luar hitungan, D-73). Untuk layar akun (U9) keadaan kelima = **sukses**, bukan role anak:
| State | Wujud |
|---|---|
| Kosong | teks alasan singkat + satu aksi (`Catat` / `Pindah periode`) |
| Memuat | skeleton setinggi kartu asli (bukan spinner tengah) |
| Error | banner di bagian yang gagal saja; data lama tetap tampil (D-30) |
| Offline | banner netral + data lokal tetap bisa dibaca/diedit |
| Role anak | read-only: tanpa `Edit`/`Hapus`/`✎`, filter & drill tetap jalan |
| ~~Tema gelap~~ | **ditunda — bukan lingkup kode (D-73)**. Gambar kerja saja: token sama, surface `#1B1B21`, background `#121318`. Tidak dihitung dalam lima state wajib. |

## 2. Token (tetap dari UI-SPEC, dengan perubahan)
- primary `#39579C`, primaryContainer `#DCE1FF`, background `#FAF9FF`, surface `#FFFFFF`, divider `#ECECF4`.
- amber bar `#9A6700` / bg `#FFEFCF`; **teks tag amber `#7A5200`** (6,1:1 di `#FFEFCF`), red `#BA1A1A` / bg `#FFDAD6`. **green dihapus dari semantik.**
- Garis kontrol (segmented, input, tombol) memakai `#767680` (4,49:1 di putih; bukan `#C6C5D0` yang 1,71:1). Label chart memakai `#46464F`.
- Kartu radius 16, shadow tipis 2 lapis. Padding layar 16, antar-kartu 8.
- Tipografi skala 360dp (UI-SPEC §1.2). Hero hanya satu per layar: 26sp bold, `FontFeature.tabularFigures()`.
- Target sentuh ≥48dp.

## 3. Layar

### 3.1 Beranda (`cockpit_screen.dart`)
- AppBar: judul `Nyatet`, tombol bulan **`Nov 2026 ▾`** (format sama di Transaksi & Dashboard), ikon cari (buka layar cari), ikon pengaturan. **Hapus TextField cari besar.**
- Kartu Sisa kas: label + ikon ⓘ, hero `Rp 3.450.000`, baris `Belum dialokasikan Rp …`, 3 tile (▲ Masuk, ▼ Terpakai, ◆ Disisihkan). Tile → DrillDownScreen. Hero/ⓘ → sheet asal-usul.
- Banner draf (primaryContainer) **hanya jika draf > 0**: `3 draf dari notifikasi menunggu · Periksa ›`.
- Kartu "Alokasi perlu perhatian": maks 3 baris, urut rasio terpakai/alokasi menurun. Tag amber/merah hanya ≥80%. Baris bawah `N kategori lain normal`. Judul kanan `Semua ›` → tab Alokasi.
- Kartu Tujuan: maks 2 baris, `62% · kurang 3,8 jt`, bar netral, `✓ tercapai` bila 100%.
- FAB `+ Catat` hanya di Beranda.

### 3.2 Transaksi (`transactions_screen.dart`)
- AppBar: cari + `+` (catat). Tanpa FAB.
- Satu baris ringkasan filter: teks `Nov 2026 · Keluar · Makan & dapur · Semua anggota` + tombol `Filter · N` yang membuka satu panel. Tidak ada deretan chip dan tidak ada chip yang dilepas satu per satu (D-64/D-68).
- Baris ringkasan: `142 transaksi` kiri, `▲ 12,5 jt · ▼ 6,8 jt` kanan (ketuk = sheet asal-usul).
- Daftar dikelompokkan per hari: header `Hari ini, 28 Nov` / `Kemarin, 27 Nov` / `26 Nov` + total harian di kanan.
- Baris: ikon kategori 32dp, judul (merchant/catatan), sub `Kategori · Anggota · jam · sumber` (sumber hanya jika bukan manual), nominal kanan dengan penanda ▲ ▼ ◆ ⇄, warna netral.

### 3.3 Catat (`quick_add_screen.dart`)
- AppBar: ✕, judul `Catat`, ⋯ (input lengkap: foto nota, transfer).
- Segmented ▼ Keluar / ▲ Masuk / ⇄ Transfer.
- Nominal besar di tengah + baris sisa alokasi kategori terpilih (merah + ▼ bila negatif).
- Grid 4×2 kategori tersering (urut frekuensi 30 hari), item terakhir `Lainnya` → CategorySelector penuh.
- Baris tanggal+anggota (default sekarang + saya). Field catatan opsional.
- Keypad angka sendiri (1–9, 0, 00, 000, ⌫, koma), tiap tombol ≥48dp, dengan tombol `Simpan` tinggi 2 baris. Area field dapat digulir, keypad + `Simpan` freeze. Uji text scale 1,0 dan 1,3. Jangan buka keyboard sistem.
- Target: buka → simpan ≤ 3 ketuk + angka (D-18).

### 3.4 Alokasi (`allocation_screen.dart`)
- AppBar: tombol bulan `Nov 2026 ▾`, ikon ✎ (Kategori & budget).
- Kartu atas: `Masuk Rp …`, bar bertumpuk (alokasi = primary, tujuan = primary 50%, belum = kosong), label 3 bagian, tombol tonal `Salin dari Okt 2026`.
- Daftar kategori urut rasio menurun. Baris: nama, tag (bila ≥80%), `terpakai / alokasi`, bar, sub `Sisa Rp …` atau `Lewat Rp …`. Ketuk = sheet asal-usul; tekan lama = dialog atur alokasi.

### 3.5 Tujuan (`goals_screen.dart`)
- AppBar: `+` buat tujuan.
- Kartu ringkas: `Terkumpul Rp 18.700.000`, `dari target Rp 31.000.000`, `3 tujuan`.
- Kartu tiap tujuan: nama, tenggat (`Des 2026`), `terkumpul / target`, %, bar netral, `Kurang Rp X · perlu Rp Y/bln`, tombol tonal `◆ Setor` (hanya role yang boleh). Tercapai: `✓ tercapai`, tanpa tombol.
- `perlu/bln = kurang ÷ sisa bulan sampai tenggat (min 1)`.

### 3.6 Sheet asal-usul angka (widget baru `NumberSourceSheet`)
- Dipakai oleh semua angka yang bisa diketuk.
- Isi: judul `<nama angka> · <periode>`, nilai, kotak rumus dengan nilai sebenarnya, `N transaksi · rentang tanggal`, **satu baris ringkasan jenis** (`▲ 6 · ▼ 131 · ◆ 5`) + `Filter · N`, 5 transaksi teratas, tombol `Buka di Transaksi` (membawa filter yang sama).

## 4. Urutan kerja yang disarankan untuk Flutter Dev
1. Token + `NumberSourceSheet` + komponen tanggal bersama.
2. Beranda. 3. Catat. 4. Transaksi. 5. Alokasi. 6. Tujuan.
Tiap langkah: screenshot 360dp terang sebelum PR, PR kecil per layar (mode gelap ditunda, D-73).

## 5. Yang perlu persetujuan PM
- Hijau dihapus dari makna "masuk" (ubah UX-01 / UI-SPEC §0.2).
- FAB hanya di Beranda; Transaksi memakai `+` di AppBar.

## 6. Tambahan: foto nota / kwitansi + OCR (28 Nov 2026)
Permintaan Dwiky: catat pengeluaran manual juga bisa foto nota/kwitansi, OCR membacanya.

### 6.1 Layar Catat
- Chip **`📷 Foto nota`** di AppBar, selalu terlihat (tooltip: "Foto nota / kwitansi, OCR mengisi nominal, tanggal, merchant").
- Ketuk → pilih Kamera / Galeri → layar 7.

### 6.2 Layar 7 — Hasil baca nota (baru)
- AppBar: ←, `Hasil baca nota`, ⟳ (foto ulang).
- Foto nota (tinggi ±220dp) dengan kotak outline primary di teks yang terbaca: merchant, tanggal, total. Ketuk kotak lain = pakai nilai itu untuk field aktif.
- Field terisi otomatis, bisa diedit: **Nominal** (ambil baris TOTAL/JUMLAH/GRAND TOTAL, bukan TUNAI/KEMBALI), **Tanggal** (format `28 Nov 2026 08:12`, default sekarang jika tak terbaca), **Merchant** (baris pertama), **Kategori** (tebakan dari riwayat merchant yang sama; kosong jika belum pernah).
- Field yang tidak terbaca = latar amber + `▲` + teks `belum dipilih`/`tidak terbaca`. Tidak ada teks penjelasan lain.
- **Field keyakinan <85% bertag `periksa` dan mengunci `Simpan` sampai disentuh/diubah (D-29).** Bila OCR gagal total: state `tidak terbaca` + dua aksi `Foto ulang` / `Isi manual`; transaksi kosong tidak disimpan (D-43).
- `N item terbaca · Lihat ›` → daftar item (disimpan ke catatan transaksi).
- `Simpan` → transaksi `source = ocr`, foto disimpan lokal lalu diunggah ke Drive saat sync (`receipt_url`). Kategori kosong → masuk antrean draf.
- OCR offline: `google_mlkit_text_recognition` (sudah di PRD F5). Foto dikompres ≤1600px sebelum disimpan.
- Detail transaksi menampilkan thumbnail nota; ketuk = layar penuh.
- Detail transaksi memuat **No. transaksi `NYT-YYMMDD-NNN`** (bisa disalin) sebagai baris pertama, lalu **No. referensi** hanya bila terisi (F18). Contoh `TRX-…` tidak boleh dipakai sebagai nomor transaksi.

## 7. Peta zona tiap layar (global · freeze · scroll · deep dive)
Gambar: `peta-zona.png` (atau buka HTML lalu klik "Tampilkan peta zona").
Ungu = global, biru putus = freeze, hijau putus = area scroll, latar biru muda = header lengket, titik oranye = ketuk → detail.

### 7.1 Elemen global (sama di semua tab, state dibagi)
| Elemen | Posisi | Aturan |
|---|---|---|
| Bottom nav 4 tab + badge draf | freeze bawah | `IndexedStack`, posisi scroll tiap tab dipertahankan |
| Tombol periode `Nov 2026 ▾` | AppBar Beranda/Alokasi/Transaksi | satu `selectedMonthProvider`; ganti di satu tab = semua tab ikut |
| Ikon cari ⌕ | AppBar Beranda & Transaksi | membuka layar cari global (L20), kembali ke layar asal dengan state utuh |
| FAB `+ Catat` | melayang di atas nav, hanya Beranda | — |

### 7.2 Per layar
| Layar | Freeze atas | Scroll | Freeze bawah | Ketuk → detail |
|---|---|---|---|---|
| Beranda | AppBar | semua kartu (Sisa kas, draf, alokasi, tujuan) | nav + FAB | hero/ⓘ → sheet asal-usul → detail trx · tile → daftar keranjang → detail trx · banner → antrean draf → detail draf · baris alokasi → daftar kategori → detail trx · baris tujuan → detail tujuan → detail trx |
| Transaksi | AppBar + baris ringkasan filter (`Filter · N`) + baris hasil | daftar; header hari **sticky** | nav | baris → detail trx · ringkasan ▲/▼ → sheet asal-usul |
| Catat | AppBar + segmented | nominal, kategori, tanggal, catatan (scroll hanya jika layar pendek) | keypad + Simpan | — (`📷 Foto nota` → layar OCR) |
| Alokasi | AppBar + kartu ringkasan Masuk | daftar kategori | nav | baris → daftar transaksi kategori → detail trx · tekan lama → atur alokasi |
| Tujuan | AppBar + kartu Terkumpul | kartu tujuan | nav | kartu → detail tujuan (riwayat setoran) → detail trx · `◆ Setor` → form setor |
| Sheet asal-usul | judul + nilai + rumus + ringkasan jenis (`Filter · N`) | daftar transaksi penyusun | `Buka di Transaksi` | baris → detail trx |
| Hasil baca nota | AppBar | foto + field | `Simpan` | kotak teks di foto → isi field |
| Detail transaksi | AppBar | ringkasan, **No. transaksi lalu No. referensi**, rincian, nota, jejak audit | bar `Edit` / `Hapus` | kategori → daftar kategori · nota → layar penuh |
| Login | — (tanpa AppBar) | satu kolom: nama app + satu baris nilai + tombol Google + satu baris penyimpanan | tombol Google | — |
| Setup keluarga | AppBar `Setup keluarga` + `Langkah n dari 2` | isi langkah (nama / ringkasan buku) | tombol lanjut / buat buku | — |
| Status akses | AppBar `Status akses` | 3 kartu keadaan | aksi per kartu | — |
| Sesi berakhir | AppBar `Sesi berakhir` | kartu jumlah draf | `Masuk lagi dengan Google` | `Lihat N draf` → antrean draf |
| Pengaturan | AppBar `Pengaturan` | kartu Google Sheet + kartu anggota | `Buka Sheet` / `Salin tautan` | `Sambungkan ulang` → izin Google |

### 7.3 Aturan deep dive
- Maks 3 ketuk dari Beranda ke Detail transaksi (D-16).
- Kembali (←/gesture back) mengembalikan filter + posisi scroll layar sebelumnya.
- Detail transaksi adalah ujung semua jalur. Satu layar yang sama dipakai dari mana pun.
- Freeze atas maks ±25% tinggi layar (≈190dp di 760dp) agar area scroll tetap lega.

## 8. Dashboard (L16) + Level drill (L17) — gaya v2
Gambar: `dashboard.png`, `level.png`, `dashboard-alur.png` (Beranda → Dashboard → Level drill).

### 8.1 Akses
- **Ikon 📊 di AppBar Beranda** (tonal, tooltip "Dashboard: tren & rincian per periode"), 1 ketuk.
- **Berubah dari D-62:** tombol bulan **tidak lagi** membuka dashboard. Tombol bulan hanya memilih bulan (global), supaya satu kontrol = satu fungsi. Perlu persetujuan PM.
- Dashboard adalah layar push (tanpa bottom nav). Back → Beranda dengan state utuh.

### 8.2 Dashboard
| Zona | Isi |
|---|---|
| Freeze atas | AppBar (← Dashboard, ⌕ global) · segmented `Tahun | Bulan | Minggu | Hari` (diingat) · baris `‹  Nov 2026 · 142 transaksi  ›` (geser periode) |
| Scroll | kartu 4 keranjang 2×2 nominal penuh (tiap tile → Level drill dengan filter jenis) + baris pembanding `vs Okt 2026: Terpakai ▼ Rp 320.000` · grafik (Tahun 12 kolom, Bulan 4 minggu, Minggu 7 hari, Hari tanpa grafik → alur 4 keranjang) · `Lihat per` dropdown (Anggota/Kategori/Pemasukan/Pengeluaran/Arus kas) · baris grup |
| Freeze bawah | — |
- Ketuk kolom grafik → Level drill periode itu. Ketuk baris grup → Level drill dengan filter grup.
- Grafik: Masuk = primary, Terpakai = primary muda. Tidak ada merah/hijau.
- Total baris grup Pengeluaran = tile Terpakai; Pemasukan = tile Masuk (wajib dites).

### 8.3 Level drill
| Zona | Isi |
|---|---|
| Freeze atas | AppBar (judul = grup, mis. `Bapak`) · breadcrumb teks `2026 › Nov › Mgg 4 · 24–30 Nov` · ringkasan `N transaksi · ▲ · ▼ · ◆` · `Filter · N` + urut |
| Scroll | transaksi per hari, header hari sticky dengan total harian, baris berisi nomor transaksi/ref kecil |
- Breadcrumb **teks dengan pemisah `›` (bukan chip)**; filter aktif diringkas menjadi `Filter · N` + satu kontrol urut. Ketuk breadcrumb atas = naik level, filter + posisi scroll dipulihkan.
- Ketuk baris → Detail transaksi (layar 8). Jalur: Beranda → 📊 → baris grup → baris = 3 ketuk ke detail.

## 9. Gaya chart dashboard (permintaan Dwiky 28 Nov 2026)
Gambar: `chart-4-periode.png`, `dashboard.png`.

**Satu bar per periode, tiga informasi dalam satu bar** (garis nol di tengah):
| Lapisan | Arah | Warna | Nilai |
|---|---|---|---|
| Bayangan pemasukan | ke atas dari 0 | primary 18% | ▲ Masuk |
| Bayangan pengeluaran | ke bawah dari 0 | onSurfaceVariant 16% | ▼ Terpakai + ◆ Disisihkan (uang keluar dari kas) |
| Bar balance (solid, ½ lebar bayangan, di tengah) | ke atas bila ≥0, ke bawah bila <0 | primary bila ≥0, **merah bila <0** (alert, sesuai prinsip cockpit) | Masuk − keluar = Sisa kas periode itu |

**Jumlah bar per tampilan:**
| Tampilan | Bar | Label sumbu X |
|---|---|---|
| Tahun | 12 (Jan–Des) | J F M A M J J A S O N D |
| Bulan | 4–5 (blok 7 hari dari tgl 1: 1–7, 8–14, 15–21, 22–28, 29–akhir) | Mg1…Mg5 |
| Minggu | 7 (Sen–Min) | Sen…Min |
| Hari | **tanpa bar jam** (D-71): 4 keranjang + alur arus kas + daftar transaksi per jam (teks). Alasan: 24 kolom ≈15dp tak terbaca & data tanpa jam menumpuk di 00:00 | — |

**Interaksi (cockpit):**
- Tanpa legenda. Ketuk bar = bar ditandai + baris angka di bawah chart: `22–28 Nov  ▲ 5.900.000 · ▼ 2.550.000 · +3.350.000` (balance negatif: `▼ −900.000` merah).
- Ketuk bar yang sudah terpilih = Level drill ke periode itu (Tahun→bulan, Bulan→minggu, Minggu→hari, Hari→daftar transaksi jam itu).
- **Area ketuk = lebar kolom penuh × tinggi area chart** (bukan lebar bar). Tahun ≈30dp per kolom; **pengecualian 48dp untuk Tahun dicatat di D-70 butir 4** dan bar bisa dipilih lewat TalkBack. Jangan menulis seolah 48dp terpenuhi untuk semua periode.
- Default terpilih = periode berjalan. Periode masa depan = bar kosong (tanpa bayangan).
- Skala atas & bawah simetris (maks dari masuk/keluar di periode tampil), supaya tinggi bisa dibandingkan.
- Konsistensi angka (wajib dites): jumlah bayangan masuk semua bar = tile Masuk; jumlah bayangan keluar = Terpakai + Disisihkan; jumlah balance = Sisa kas.
- Flutter: `fl_chart` `BarChart` dengan `BarChartRodData` + `backDrawRodData` tidak cukup untuk dua arah; pakai dua `BarChartRodStackItem` (bayangan) + rod balance terpisah, atau `CustomPainter` sederhana (disarankan, lebih ringan).

### 9.1 Gaya visual chart (v2.1, "lebih cantik")
- Bayangan masuk: gradasi `#6F8BD6` 10% di garis nol → 42% di ujung. Bayangan keluar: gradasi `#8A8A99` 10% → 40%. Sudut bulat 4px **hanya di ujung jauh**, pangkal rata di garis nol, jarak 1px dari garis nol.
- Bar balance: lebar 42% bayangan, `#2E4C93` (≥0) / `#BA1A1A` (<0), sudut ujung 3px, cincin putih 1.5px supaya terbaca di atas bayangan.
- Grid: hanya dua garis putus halus di ±maks (`#C6C5D0`, 0.6px) + label kecil kiri (`5,9 jt`, `0`, `−5,9 jt`). Garis nol `#46464F` 0.8px digambar paling atas.
- Bar terpilih: latar kolom pill `primary` 7%, bar lain opacity 50%, label sumbu tebal primary, gelembung nilai balance di atas chart (`+3,35 jt` biru / `▼ −900 rb` merah).
- Legenda mini 3 item di baris judul (Masuk · Keluar · Balance) — diperlukan karena 3 lapisan (aturan dataviz: ≥2 seri wajib legenda). Ini pengecualian dari "tanpa legenda" cockpit.
- Animasi: bar tumbuh dari garis nol 250ms ease-out saat ganti periode; nonaktif jika reduce-motion.
- Masuk vs keluar dibedakan oleh **arah** (atas/bawah) + legenda, bukan warna saja (lolos aturan buta warna).

## 10. U9 — Login Google & setup keluarga (D-74, perilaku dari UI-SPEC L1/L1a/L1b/L1c)

### 10.1 Login
- Tanpa AppBar. Isi: `Nyatet` (26sp bold) + **satu** baris nilai (`Catat keuangan keluarga, langsung ke Sheet Anda.`), lalu tombol `Masuk dengan Google` selebar layar (48dp, teks + huruf `G`), lalu satu baris kecil `Data disimpan di Google Sheet keluarga Anda`.
- **Satu ajakan saja**: tidak ada login email/sandi, tidak ada tombol kedua yang bersaing, tidak ada tautan "daftar" terpisah.
- Tombol ditekan → state `Memuat` (teks `Menghubungkan…`, tombol nonaktif), lalu `Sukses` → setup keluarga, atau `Error` (`Gagal masuk · Coba lagi`, tombol Google tetap ada).
- Offline: banner netral `Tidak ada internet · coba lagi nanti`; buku baru tidak bisa dibuat offline.

### 10.2 Setup keluarga — **2 langkah**
| Langkah | Isi | Tombol | Aturan |
|---|---|---|---|
| 1 dari 2 | field `Nama keluarga` (contoh `Keluarga Farid`) + satu baris `Tampil di nama buku & undangan anggota` | `Lanjut` | validasi: 2–40 karakter, tidak kosong |
| 2 dari 2 | kartu ringkasan: `Buku keluarga`, `Nama Sheet` (`Nyatet — Keluarga Farid`), `Dibuat di Google Drive Anda` + satu baris `Tekan dua kali tidak membuat buku kedua` | `Buat buku keluarga` | **idempoten**: tombol nonaktif setelah tekan pertama, request pakai idempotency key; tekan dua kali → tetap satu buku |
- **Langkah "peran saya" dibuang** (keputusan PM): role dibaca server dari buku keluarga, tidak perlu dipilih user.
- Selesai → Beranda state kosong (buku baru) + banner `3 draf dari notifikasi menunggu` bila ada draf.

### 10.3 Status akses — 3 keadaan (kalimat beda, bukan 3 layar)
| Keadaan | Kalimat | Aksi | Warna |
|---|---|---|---|
| Menunggu diaktifkan | `Admin keluarga belum mengaktifkan akun Anda` | `Periksa lagi` (utama) + `Keluar` | netral |
| Akses dicabut | `Admin mencabut akses akun ini · data tetap milik keluarga` | `Periksa lagi` (utama) + `Keluar` | amber + `▼ dicabut` |
| Belum terhubung ke buku | `Akun aktif, tapi belum masuk buku keluarga mana pun` | `Periksa lagi` (utama) + `Keluar` | netral |
- Baris bantuan yang sama di ketiga keadaan: `Minta admin menambah email ini di Pengaturan → Anggota`.
- **Tidak ada tombol yang butuh kanal ke admin** (`Minta admin aktifkan`, `Ajukan akses lagi` dihapus: tidak ada kanal, tombolnya diam). **Tidak ada kode undangan** — F2 mengundang lewat email Google, dan D-24 melarang menampilkan "email terkirim".

### 10.4 Sesi berakhir (L1c) — draf dikirim **otomatis** setelah login
- Kartu `Sesi Google berakhir` + `N draf belum terkirim · tetap tersimpan di HP ini` + `Setelah masuk lagi, draf dikirim otomatis`.
- Tombol `Masuk lagi dengan Google` (48dp) + aksi sekunder `Lihat N draf`.
- Setelah sesi diperbarui, app langsung mengirim antrean: header `Sesi diperbarui` + progres `Mengirim 2 dari 3 draf…` + bar; selesai → `Semua draf terkirim · 0 tersisa di antrean`.
- Draf yang gagal **tetap di antrean** dengan jumlahnya (`N belum terkirim`), dicoba lagi pada sinkron berikutnya. Tidak ada tombol `Kirim` per draf, tidak ada konfirmasi tambahan.

### 10.4a Catatan implementasi (F1 sudah ada kode)
F1 sudah ada di branch `feature/f1-login` (`lib/ui/screens/onboarding_screen.dart` dengan `Masuk dengan Google`, `auth_gate.dart`), belum masuk build karena butuh `CLIENT_ID`. Jadi spesifikasi ini dipakai untuk **restyle layar yang sudah ada**, bukan membuat layar baru — jangan menambah frame duplikat.

### 10.5 State wajib U9
`Kosong` (belum masuk) · `Memuat` (tombol nonaktif + teks ganti) · `Error` (banner + aksi ulang, tombol utama tetap) · `Sukses` (lanjut setup) · `Offline` (tanpa jaringan). Tanpa tema gelap (D-73). Semua target ketuk ≥48dp, tiap IconButton (`✕`, `←`) bertooltip. **Ruang**: area login menyisakan **≥40dp** kosong bawah dan body bisa digulir; wajib diuji text scale **1,0 dan 1,3** (di 1,3 tombol tetap utuh, tidak terpotong, halaman menggulir).

## 11. U10 — Status & sambungan Google Sheet (D-74)

### 11.1 Baris `Google Sheet` di Pengaturan
Satu kartu, isi 4 baris + aksi:
| Baris | Contoh | Aturan |
|---|---|---|
| Nama buku | `Nyatet — Keluarga Farid` | dari server |
| Status | `Tersambung` · `Terputus` · `Butuh izin` · `Belum terhubung` | lihat 11.2 |
| Sinkron terakhir | `28 Nov 2026 09:41` | format tanggal baku; `—` bila belum pernah |
| Draf menunggu | `3` | `0` = tidak ditampilkan berwarna |
- Aksi: `Buka Sheet` (browser, tombol utama) · `Salin tautan` (salin ke clipboard + snackbar `Tautan disalin`) · `Sambungkan ulang` (jalankan izin Google sekali lagi).
- **Jangan tampilkan token, `client_id`, URL mentah, email, atau ID spreadsheet.** Nama Sheet saja.

### 11.2 Status koneksi
| Status | Warna | Teks | Aksi |
|---|---|---|---|
| `Tersambung` | **netral** (bukan hijau) | status + waktu sinkron | `Buka Sheet` |
| `Terputus` | amber + `▼` | `▼ gagal 08:55` + jumlah draf | `Sambungkan ulang` |
| `Butuh izin` | amber + `▼` | `▼ Butuh izin Google` + `Izin dicabut dari akun Google` | `Beri izin` |
| `Belum terhubung` | netral | `Belum ada buku keluarga` | `Hubungkan Sheet` |

### 11.3 Banner Beranda saat sinkron gagal
- Muncul **hanya bila gagal** (bukan tiap buka app). Isi: sebab yang bisa dimengerti + jumlah draf, mis. `▼ Izin Google Sheet dicabut` / `3 draf belum tersimpan ke Sheet`; offline: `Sedang offline · data lokal, 3 belum sinkron`.
- Aksi: `Perbaiki` (48dp) → Pengaturan + fokus baris Google Sheet; `✕` (48dp, tooltip `Tutup banner`) → sembunyikan sampai gagal berikutnya.
- Hilang sendiri saat sinkron sukses. Tidak ada layar penjelasan panjang: satu baris status + satu panel aksi.
- Bukan warna hijau saat sukses; sukses = banner hilang, tanpa perayaan.

### 11.4 Yang ditanyakan keluarga (acuan copy)
Cukup dua jawaban di layar: **"data saya masuk ke Sheet mana"** (nama buku) dan **"sudah tersimpan atau belum"** (status + waktu sinkron + jumlah draf). Tidak ada paragraf.
