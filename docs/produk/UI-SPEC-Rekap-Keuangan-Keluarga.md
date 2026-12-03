# Spesifikasi UI Material 3 — "Nyatet" (v21 — F16 dashboard helicopter, F17 cari koma, F18 dua nomor, L20 hasil global)

> **DIGANTIKAN SEBAGIAN (28 Nov 2026, D-65).** Untuk layar **Beranda, Transaksi, Catat, Alokasi, Tujuan, Detail transaksi, Hasil baca nota, Sheet asal-usul angka, Dashboard, Level drill, peta zona**, acuan tampilan sekarang `Shared/Nyatet-Mockup-v2/SPEC-UI-v2.md` (paket F19). Dokumen ini **tetap berlaku** untuk L14 Pengaturan + cek update, L12a–c hapus akun, L20 hasil cari global, dialog hapus transaksi + `Urungkan`, dan komponen cari F15 yang sudah dikode. Bila bertentangan pada layar yang sama, SPEC-UI-v2 menang; warna hijau "masuk" di §0 butir 2 **tidak berlaku lagi** sementara (D-67).

> Disiapkan oleh UI Designer. Sumber: `BACKLOG-Rekap-Keuangan-Keluarga.md` v5 + PRD (Nov 24, 2026) + keputusan D-13…D-20 + 19 prinsip UX.
> Riwayat: v2 = 6 layar inti · v3 = D-11 · v4 = 8 layar + ikon SVG + state · v5 = cockpit + alokasi & tujuan + drill-down · v6 = quick-add + dasar alokasi + role setoran · v7 = semua target ketuk ≥48dp + cockpit tanpa scroll · v8 = banner "Bukti" terkunci ke beranda · v9 = `.row[onclick]` min-height 48dp · v10 = `.body > *{flex-shrink:0}` + `.segmented` min-height 48dp · v11 = menutup F7 (L8/L8a/L8b) + F5 (L11a/L11b/L11c), D-24 di L9 · **v12 = L8 10 kategori + panah, role anak read-only, D-29 gate OCR, D-30 error tidak menghapus konteks, label & snackbar spesifik** · **v13 = baris L8 inert untuk anak, ringkasan OCR ikut berubah, warna tujuan = D-31, D-34** · **v14 = D-29 satu sumber angka + status tombol dari data** · **v15 = 3 layar F1/F2 + state `sukses` + teks bantu OCR** · **v16 = 3 layar F12** · **v17 = F3 (L13a–L13d)** · **v18 = L14 Pengaturan + L14b cek update sideload** · **v19 = F15 (D-50)** · **v20 = D-45 + D-46** · **v21 = F16 (L16 dashboard, L17 level drill), F17 (cari koma/AND), F18 (dua nomor + edit/hapus)**, lalu **D-62: chip periode beranda → L16 (1 ketuk), segmented 4 terbukti utuh di 360dp, breadcrumb tahun penuh tanpa item "Daftar", periode Hari tanpa grafik jam, dan L20 layar hasil global tersendiri**.
> Status: **siap dikode untuk F7, F8, F10, F11, F5-UI**. Bagian baru ditandai **[BARU]**, yang diubah **[DIUBAH]**.
> **v11 menambah 4 layar (total 19)**; layar yang sudah lulus QA (login, quick-add, cockpit, detail, antrean, alokasi, tujuan) **tidak diubah tata letaknya**.

---

## 0. Aturan Tampilan Wajib (mengikat — diutamakan atas pilihan estetika)
1. **Tujuan produk (D-13):** beranda menjawab 4 pertanyaan — dana masuk, terpakai/alokasi ke apa, berapa belum dialokasikan, tujuan mana on-track/kurang berapa.
2. **[DIUBAH] Warna semantik (UX-01):** **hijau = dana masuk / dalam alokasi**, **amber = budget ≥80%**, **merah = budget ≥100%**. Tiap warna semantik selalu didampingi teks/panah (D-11). Tidak ada warna dekoratif yang bisa disalahartikan.
   - Konsekuensi: brand utama diubah **dari teal-hijau ke biru** supaya hijau tidak tertukar dengan elemen non-semantik (tombol/FAB).
3. Tipe transaksi dibedakan **penanda + label**: ▲ = masuk, ▼ = terpakai/keluar, `savings` = disisihkan (setoran tujuan), ⇄ = transfer.
4. Tanggal `26 Nov 2026 14:00` (24 jam). Mata uang `Rp 1.250.000` (titik ribuan).
5. Antrean notifikasi & beranda wajib bisa dibuka **offline**.
6. **[BARU] 19 prinsip UX (UX-01…UX-19)** berlaku untuk semua layar (D-14) — lihat §6.
7. **[BARU v12, nomor v13] Warna status tujuan dana = netral + kalimat (D-31).** Hijau/amber **tidak** dipakai untuk "on-track"/"kurang Rp X" di kartu tujuan (L5, ringkasan di beranda); ikon centang hanya untuk **tercapai**. Alasan: satu warna satu arti — hijau = dana masuk/dalam alokasi, amber/merah = ambang budget.
8. **[BARU v12] Error tidak menghapus konteks (D-30).** State error hanya mengganti bagian yang gagal; angka & kontrol konteks (bulan, Terpakai, Alokasi, "Salin dari bulan lalu") tetap tampil.
9. **[BARU v12] Panah wajib di setiap baris budget/kategori keluar (D-11 + F7).** Warna peringatan selalu punya pasangan teks persen **dan** panah `▼` — bukan warna saja (buta warna merah-hijau ±8% pria).
10. **[BARU v13] Budget hanya untuk kategori keluar (D-34).** Kategori `masuk` (mis. Gaji) tidak punya batas, tidak muncul di daftar budget, dan karenanya **tidak memakai panah `▲`** di L8. Alasannya ditulis di layar, bukan sekadar dihilangkan.
10. **[BARU] Empat keranjang rekap (D-17):** **Masuk** = pemasukan (+ penarikan dari tujuan); **Terpakai = konsumsi saja**; **Disisihkan = setoran ke tujuan** (aset, bukan pengeluaran); **Sisa kas = masuk − terpakai − disisihkan**. Setoran tujuan tidak pernah tampil sebagai pengeluaran. Budget bar F7 hanya mengukur "Terpakai".

---

## 1. Fondasi Desain (Design Tokens)

### 1.1 Warna — seed biru (brand netral, hijau dikhususkan untuk "masuk")
| Token | Light | Dark |
|---|---|---|
| primary (brand) | `#39579C` | `#B6C4FF` |
| onPrimary | `#FFFFFF` | `#002F6C` |
| primaryContainer | `#DCE1FF` | `#3B4A8B` |
| onPrimaryContainer | `#00164B` | `#DCE1FF` |
| secondaryContainer | `#E0E2EC` | `#45464F` |
| onSecondaryContainer | `#1B1C22` | `#E0E2EC` |
| background | `#FAF9FF` | `#121318` |
| surface | `#FFFFFF` | `#1B1B21` |
| onSurface | `#1B1B21` | `#E4E1E9` |
| onSurfaceVariant | `#46464F` | `#C6C5D0` |
| outline | `#767680` | `#90909A` |

**Warna semantik (UX-01 — HANYA makna berikut):**
| Token | Light | Dark | Makna |
|---|---|---|---|
| green (positif/masuk) | `#1B7A37` / bg `#C2F0D0` | `#87E0A0` / bg `#0F3D22` | dana masuk, dalam alokasi, sisa ≥0 |
| amber (warning) | `#9A6700` / bg `#FFEFCF` | `#FFB866` / bg `#4A2E00` | budget 80%–99% |
| red (error) | `#BA1A1A` / bg `#FFDAD6` | `#FFB4AB` / bg `#93000A` | budget ≥100% |

**Pengeluaran (▼ Keluar):** netral `onSurface`, tanpa hijau. **Sisa/belum dialokasikan:** hijau (selalu ≥0 karena alokasi ≤ pemasukan).

### 1.2 Tipografi — skala 360dp (v22, setelah keluhan "font terlalu besar")
**Konteks:** 1080×1920 px pada density 3× = **360×640 dp** — lebar terkecil yang ditargetkan. Skala M3 default (display 36 / titleLarge 22) terlalu besar untuk layar ini; turunkan ~15% dan **jangan** pakai display/headline untuk baris daftar.
| Gaya | Penggunaan | Ukuran/berat (360dp) |
|---|---|---|
| displaySmall | **satu-satunya** hero per layar (sisa kas / nominal detail) | **22–26sp** / Bold |
| headlineSmall | angka kartu ringkas | **18sp** / SemiBold |
| titleLarge | top app bar | **17sp** / Medium |
| titleMedium | judul kartu, section | **13.5sp** / SemiBold |
| bodyLarge | nominal baris (kanan) | **13.5sp** / SemiBold |
| bodyMedium | isi baris / keterangan | **12sp** / Regular |
| labelLarge | tombol primer/sekunder | **13.5sp** / SemiBold |
| labelMedium | chip, tag status | **11–11.5sp** / Medium |
| caption | hint, helper, nomor transaksi | **10–10.5sp** / Regular |
**Aturan implementasi Flutter (wajib):**
1. Semua ukuran dari `Theme.textTheme` + token di atas; **jangan** `fontSize:` hardcode per widget (itu yang membuat 36sp nyasar ke kartu).
2. Maksimal **satu** teks ≥22sp per layar; nominal di baris daftar tidak boleh lebih besar dari 14sp.
3. Hormati `MediaQuery.textScaler` tetapi **clamp `maxScaleFactor: 1.3`**, dan uji di 1.0 + 1.3 agar tidak ada kontrol terpotong (F11).
4. Tinggi baris mengikuti target ketuk 48dp — mengecilkan font **tidak** boleh mengecilkan target.
5. Di layar <400dp pakai skala ini; ≥600dp (tablet) baru boleh naik satu tingkat (titleLarge 20, bodyMedium 14).

### 1.3b Lapisan "taste" (v22, dirangkum dari skill ui-ux-pro-max + financial-dashboard)
- **Ruang**: padding layar 16, jarak antar-blok 8, dalam blok 10–12; kartu radius **16**, shadow dua lapis tipis (bukan garis tebal).
- **Tinta**: garis pemisah baris pakai `surfaceVariant` (bukan `outline`); satu aksen per layar (primary), hijau hanya uang masuk, amber/merah hanya budget.
- **Input**: filled (`surfaceVariant`) tanpa border + focus ring 2px primary — bukan outline abu di semua field.
- **Tombol**: primer & sekunder `border-radius 14` (bukan pill di semua tempat); sekunder = tonal (`secondaryContainer`), destruktif teks merah; state tekan `scale .985`.
- **Navigasi bawah**: item aktif = pill tonal + ikon primary; FAB **hanya di beranda**; layar daftar memakai aksi `+` di top bar supaya nominal tidak tertutup FAB (butir ini perlu persetujuan PM karena menggeser UX-11).
- **Angka**: `tabular-nums`, letter-spacing −0.2, satu hero per layar; baris daftar ≤13.5sp.
- **Aksi detail**: bar aksi `sticky` di bawah (Edit/Hapus), bukan tombol yang ikut tergulir keluar layar.

### 1.3 Shape, spacing, ikon
- Kartu `12dp`, chip `8dp`, FAB `16dp`, tombol pill. Margin layar `16dp`, jarak dalam grup `8dp`, antar-grup `16dp` (≥2× jarak dalam grup — UX-06, UX-15).
- Target sentuh min `48×48dp` (UX-11). Ikon **Material Symbols Rounded** (SVG inline, tanpa network) — satu gaya (UX-10, UX-18).

---

## 2. Peta Navigasi

```mermaid
flowchart TD
    C[Beranda · Cockpit] -->|neraca 4 keranjang| T[Daftar transaksi tersaring]
    C -->|alokasi teratas| R[Rincian per kategori]
    C -->|tujuan ringkas| G[Detail tujuan]
    C -->|draf| A[Antrean]
    R -->|tap kategori| T
    T -->|tap transaksi| D[Detail transaksi]
    D -->|tap nota| N[Nota / foto]
    G -->|setor| ST[Form setoran]
    B[Bottom Nav: Beranda|Transaksi|Alokasi|Tujuan] --> C
```

- **[DIUBAH] Bottom navigation = 4 tujuan (UX-08):** **Beranda** (`home`), **Transaksi** (`receipt_long`), **Alokasi** (`donut_small`), **Tujuan** (`savings`/`flag`).
- **FAB `+`** = tambah transaksi (selalu terlihat di sepertiga bawah — UX-11, UX-19).
- **Antrean** = ikon global `notifications` + badge di top bar (D-11 no.5).
- **[BARU] Drill-down (D-16):** beranda → kartu angka → daftar transaksi penyusun → detail → nota. Maks **3 ketuk** beranda→detail (jalur angka→daftar = 2 ketuk). Kembali mengembalikan filter + posisi scroll.
- **Role:** admin lihat/edit semua; anak lihat milik sendiri, alokasi & tujuan read-only, tanpa kelola kategori/anggota.
- **[BARU v21 — F16/F17]** `Beranda` → **chip periode** (`Nov 2026 ▾`, 1 ketuk) → **L16 dashboard** → baris grup → **L17 level** → baris transaksi → detail. `Cari di semua` dari layar mana pun → **L20 hasil global** → kembali ke layar asal (kata + filter utuh).
- **[BARU v17 — F3]** jalur notifikasi: `L13a Izin → (ditolak) tetap bisa catat manual` · `L13b Status listener → L13c Panduan baterai (Xiaomi/Oppo/Vivo)` · `L13b → L13d Aplikasi didukung (1 dari 12: BCA)` · draf masuk ke `L7 Antrean`.
- **[BARU v15 — F1/F2] Cabang setelah login:** `Login → me` → `needsFamilySetup:true` → **L1a setup**; `status:invited` / `FORBIDDEN` / `NO_FAMILY` → **L1b status akses**; `UNAUTHENTICATED` kapan pun → **L1c sesi berakhir** → login ulang (draf tetap).
- **[BARU v11 — F7]** jalur admin: `Alokasi → Kategori & Budget → (baris kategori) Form Kategori` / `(baris budget) Atur Budget`.
- **[BARU v11 — F5]** jalur nota: `Detail transaksi → Nota → Ganti Foto → Ambil Foto & Baca → Periksa Hasil → Pakai & Simpan`, atau dari `Input lengkap → Foto Nota (OCR)`.

---

## 3. Layar Inti

### L1 — Login Google & Setup (F1)
**Isi:** logo + nama `Nyatet`, value proposition satu kalimat, tombol `Masuk dengan Google`, catatan "Data disimpan di Google Sheet keluarga Anda".
**[BARU — UX-02] Setup keluarga = 3 langkah dengan penanda:** `Langkah 1 dari 3` (konfirmasi nama keluarga) → `Langkah 2 dari 3` (peran saya) → `Langkah 3 dari 3` (siapkan buku keluarga) → sukses → beranda.
**Prinsip UX:** UX-02, UX-05, UX-07.

### L1a — Buat buku keluarga (`needsFamilySetup: true`) — [BARU v15]
**Kapan:** `me` menjawab `needsFamilySetup: true` (F1 langkah 3). Satu layar, tanpa back ke login (hanya `logout` di top bar).
**Isi:**
1. Intro: "Satu buku untuk satu keluarga" + "Google Sheet pribadi sebagai buku kas keluarga; hanya anggota yang diundang bisa membuka".
2. Field **`Nama keluarga`** (wajib, 2–40 karakter) — nilai yang akan dikirim sebagai `params.familyName`.
3. Kartu penjelasan role: **"Kamu masuk sebagai admin"** + catatan bahwa **role dibaca server dari Sheet**, **tidak ada pemilih role di layar ini** (aturan: aplikasi tidak mengirim `role`/`familyId` sebagai penentu hak; ubah role hanya di L9).
4. Tombol **`Buat buku keluarga`** (→ `setup.createFamily`).
5. Footnote idempoten: "Aman ditekan dua kali atau dibuka ulang — server mengembalikan buku yang sama (`created:false`), bukan buku kedua."
**State (wajib):**
| State | Isi |
|---|---|
| Kosong | nama belum diisi → "Nama keluarga masih kosong" + `Isi Nama Keluarga`, tombol buat nonaktif |
| Loading | skeleton + "Membuat buku keluarga… jangan tutup aplikasi", tombol buat nonaktif |
| Error | banner memuat **alasan server** apa adanya (`FORBIDDEN`: "Email ini sudah dicabut admin keluarga…"), field ditandai, aksi `Coba lagi` + `Keluar`; aplikasi **tidak** membuat buku baru sendiri |
| Sukses | cek hijau "Buku keluarga dibuat" + nama keluarga + `role: admin` + baris Google Sheet + catatan `created:false` pada panggilan berikutnya + `Masuk ke beranda` |
**Prinsip UX:** UX-02, UX-04, UX-05, UX-07, UX-16.

### L1b — Status akses: menunggu diaktifkan / dicabut / belum terhubung — [BARU v15]
**Kapan:** `status: "invited"` (F2) atau `FORBIDDEN` "Akses anggota ini sudah dicabut admin." tiap request, atau `NO_FAMILY`.
**Isi:** satu layar, empat keadaan yang berbeda kalimatnya — bukan error kosong:
| State | Judul & kalimat | Aksi |
|---|---|---|
| Normal (`invited`) | **"Menunggu diaktifkan"** — "Undanganmu tercatat (`status: invited`). Akses aktif **otomatis saat login pertama** dengan email yang diundang (`member_activate`); kalau status tetap tertunda, minta admin memeriksa baris anggota di L9." + kartu email & chip `Tertunda` | `Periksa lagi`, `Keluar` |
| Error (`FORBIDDEN` dicabut) | **"Aksesmu dicabut admin keluarga"** — "Kamu tidak bisa membuka data keluarga ini lagi." + kutipan pesan server "Akses anggota ini sudah dicabut admin." + banner "jangan ulangi permintaan yang sama" | `Keluar` (utama), `Periksa lagi` |
| Kosong (`NO_FAMILY`) | **"Akun ini belum terhubung ke buku keluarga"** — "Email ini belum diundang ke keluarga mana pun. Minta admin mengundangnya, atau buat buku keluarga baru." | `Buat buku keluarga`, `Keluar` |
| Loading | "Memeriksa akses ke server…" + skeleton | — |
| Sukses | "Akses aktif — kamu anggota Keluarga Contoh" (role dari Sheet) | `Masuk ke beranda` |
Catatan privasi di layar: tidak ada data keluarga yang bisa dibaca sebelum akses aktif; draf di HP tetap bisa dilihat sebelum keluar.
**Prinsip UX:** UX-04, UX-05, UX-07, UX-16.

### L1c — Sesi kedaluwarsa (`UNAUTHENTICATED`) — [BARU v15]
**Kapan:** token kosong/kedaluwarsa/`aud` salah/email belum diverifikasi; aplikasi **wajib login ulang, tidak retry token yang sama**.
**Aturan utama:** **draf transaksi yang belum tersinkron tidak boleh hilang.** Login ulang tidak menghapus draf dan tidak meminta setup keluarga lagi.
**Isi:** judul "Sesi login berakhir" + penjelasan singkat; kartu **3 draf menunggu sinkron** (ikon kategori, tanggal, nominal, panah ▲/▼); baris konteks "3 draf menunggu sinkron — tersimpan di HP, dikirim otomatis setelah login berhasil"; tombol **`Masuk lagi dengan Google`**; footnote.
**State (wajib):**
| State | Isi |
|---|---|
| Normal | seperti di atas (3 draf) |
| Loading | "Memeriksa sesi dan menyiapkan 3 draf…" + skeleton |
| Error | banner alasan server (`UNAUTHENTICATED`: "Token tidak valid atau email Google belum diverifikasi") + **"3 draf tetap tersimpan di HP"** + `Coba masuk lagi` + `Lihat draf tersimpan` |
| Kosong | "Tidak ada draf tertunda" + `Masuk lagi dengan Google` |
| Sukses | "Sesi diperbarui — 3 draf sedang dikirim ke Sheet" + `Lanjut ke beranda` |
**Prinsip UX:** UX-04, UX-05, UX-07, UX-16, UX-19 (tidak ada kerja ulang bagi user).

### L2 — Beranda · Cockpit (F8) — FOKUS, [BARU]
**Isi (top→bottom, tanpa scroll di layar 6"):**
1. Top app bar: judul `Nyatet` + chip bulan (`November 2026 ▾`) + ikon `notifications` + **badge jumlah draf**.
2. **[DIUBAH — D-17] Kartu neraca "4 keranjang"** — satu kartu, 5 baris:
   - `▲ Masuk` — Rp 8.750.000 (hijau; pemasukan + penarikan dari tujuan).
   - `▼ Terpakai` — Rp 5.125.000 (netral; **konsumsi saja**).
   - `savings Disisihkan` — Rp 500.000 (netral; setoran ke tujuan — **bukan pengeluaran**).
   - garis pemisah.
   - **`Sisa kas` — Rp 3.125.000** (hero/aksen kuat, hijau; = masuk − terpakai − disisihkan).
   - sub-baris kecil: `Belum dialokasikan Rp 4.850.000` (D-15, tidak boleh disembunyikan).
3. **Progres alokasi teratas** — 3 kategori teratas + bar (amber/merah sesuai ambang). Tap → rincian per kategori.
4. **Kartu ringkas tujuan dana** — label **"Aset keluarga"**: nama, `64% — Rp 6,4 jt dari 10 jt`, status `on-track`/`kurang Rp X`. Tap → detail tujuan (aset, bukan biaya).
5. **Draf menunggu** — baris ringkas `3 draf menunggu konfirmasi` (tap → antrean).
6. **FAB `+`** tambah transaksi (selalu terlihat).

**Angka utama ≤5 (UX-17):** 4 keranjang (masuk, terpakai, disisihkan, sisa kas) dalam 1 kartu + tujuan + draf. **5 info tanpa scroll (UX-19):** masuk, terpakai/disisihkan, sisa kas/belum dialokasikan, progres alokasi teratas, jumlah draf.
**State:** kosong = sisa `Rp 0` + "Belum ada transaksi" + CTA; error = banner sync + data lama; loading = skeleton.
**Prinsip UX:** UX-01, UX-08, UX-11, UX-14, UX-16, UX-17, UX-19.

### L3 — Drill-down berjenjang (D-16) — [BARU]
Jalur & konteks wajib di tiap level (bulan, filter aktif, jumlah transaksi, total grup):
| Level | Isi | Konteks header |
|---|---|---|
| 3.1 Rincian per kategori/anggota | daftar kategori/anggota + total + bar | `November 2026 · Semua · 12 kategori` |
| 3.2 Daftar transaksi tersaring | kartu transaksi (ikon kategori, nama, panah+nominal, tanggal, anggota) | `November 2026 · Kategori "Makan" · 12 transaksi · total Rp 1.480.000` |
| 3.3 Detail transaksi | semua field + riwayat + aksi **`Ubah transaksi`** / **`Simpan perubahan`** / hapus (sesuai role) + baris `Nota · Lihat foto ▸` | snackbar `Tersimpan — sisa kas bulan ini Rp X` (UX-16) |
| 3.4 Nota | foto nota / gambar (bila `receipt_url` ada) | — |

**Angka wajib konsisten:** total di level atas = jumlah transaksi di level bawah (D-16). **Kembali** = kembali ke filter + posisi scroll, bukan reset ke beranda (UX-12 back sistem).
**Prinsip UX:** UX-03 (cari + scroll), UX-12, UX-13, UX-18.

### L4 — Alokasi dana per kategori (F10) — [BARU]
**Isi:** top bar `Alokasi` + pemilih bulan. Header angka: `Masuk Rp X` · `Total alokasi Rp Y` · **[BARU] Belum dialokasikan Rp Z` (hijau, tidak boleh disembunyikan — D-15). Daftar kategori: nama + ikon + field alokasi (input mask Rp) + budget (limit) sebagai pembanding; alokasi ≤ budget.
**Validasi (UX-04):** total alokasi > pemasukan → simpan diblokir + pesan `alokasi lebih Rp X dari pemasukan`. Pemasukan belum tercatat → boleh simpan sebagai **rencana** + label `rencana — pemasukan belum masuk`.
**Akses:** admin edit; anak read-only.
**Prinsip UX:** UX-01, UX-03, UX-04, UX-05, UX-16, UX-17.

### L5 — Tujuan dana (F10) — [BARU]
**Isi:** top bar `Tujuan` + tombol `+ Tujuan`. Daftar kartu tujuan: nama, target, tenggat (opsional), alokasi/bulan, **progres persen + nominal** (`64% — Rp 6.400.000 dari Rp 10.000.000`), status eksplisit **tercapai / on-track / kurang Rp X** dengan chip **netral** (`onSurfaceVariant`/secondaryContainer) + kalimat — **[DIUBAH v12, nomor v13 — D-31]** tidak lagi hijau/amber; ikon centang hanya untuk **tercapai**. Bar progres tujuan juga netral (aset, bukan biaya). Hanya budget kategori (L8/L8b) yang memakai amber/merah.
**Detail tujuan:** progres bar, status, riwayat setoran (list), tombol `Setor ke tujuan` → form setoran (catat `goal_deposit`). **[BARU — D-17]** Setoran tampil di rekap sebagai **Disisihkan** (aset, bukan pengeluaran); penarikan dari tujuan masuk ke **Masuk**.
**Buat tujuan (>7 field → stepper ≤3 langkah, D-18):** `Langkah 1 dari 3` nama+target → `Langkah 2 dari 3` tenggat+alokasi/bulan → `Langkah 3 dari 3` ringkasan → `Buat tujuan`.
**Akses (D-20):** tombol `Setor ke tujuan` tampil untuk **kedua role** (admin & anak). Yang **hanya admin**: membuat/mengubah/menghapus tujuan, mengatur target & tenggat, menetapkan alokasi.
**Prinsip UX:** UX-02, UX-05, UX-13, UX-16, UX-17.

### L6a — Quick-add transaksi (F6) — [DIUBAH — D-18, satu layar]
**Isi:** top bar `Catat Transaksi`. Satu layar, **maks 5 field**, default: `uang keluar / hari ini / diri sendiri / kategori terakhir dipakai`:
- Tipe: SegmentedButton `Keluar | Masuk | Transfer` (default Keluar).
- **Jumlah** (fokus utama, input mask Rp `45.800`).
- **Kategori** (chip, default kategori terakhir; maks 7 + "Lainnya" — UX-09).
- **Tanggal** (default hari ini, pemilih bila diubah).
- **Anggota** (default diri sendiri; admin bisa ganti).
- **Catatan** (opsional, collapsed).
- Tombol `Simpan Transaksi` (sepertiga bawah, UX-11).
**Alur ≤2 ketuk (D-18):** tap FAB `+` → isi nominal → tap `Simpan` (mengetik tidak dihitung ketuk).
**Umpan balik (UX-16):** Snackbar `Tersimpan — sisa kas bulan ini Rp X`.
**Prinsip UX:** UX-04, UX-05, UX-08, UX-09, UX-11, UX-16.

### L6b — Input lengkap (uang masuk / transfer / ganti anggota / nota) — [BARU — D-18]
**Isi:** satu layar + **panel detail** (bukan stepper): tipe, jumlah, kategori, tanggal+waktu, anggota, catatan, dan tombol `Foto Nota (OCR)`. Dibuka saat user memilih masuk/transfer atau menekan "Detail lengkap" dari quick-add.
**OCR (F5):** `Foto Nota` → isi total/tanggal/toko → koreksi → simpan (`source = ocr`), target <20 detik.
**Prinsip UX:** UX-02 (bukan stepper karena ≤7 field), UX-04, UX-05, UX-09.

### L7 — Antrean konfirmasi notifikasi (F4)
**Isi:** top bar `Konfirmasi Transaksi` + badge. Kartu draf: merchant/pengirim, panah+nominal, waktu, 4 digit rekening. Aksi: **`Simpan transaksi`** (1 tap), **`Ubah kategori`**, `⇄ Transfer antar-rekening`, `Abaikan` (ikon `close`) — **[DIUBAH v12]** label kata kerja + objek (UX-05); snackbar hasil memuat angka sisa kas (UX-16). Draf gagal parse: `raw_text` + badge `belum dikenali`. **[BARU — UX-13]** header progres `3 dari 5 draf dikonfirmasi`.
**Prinsip UX:** UX-05, UX-13, UX-14 (draf baru = aksen), UX-16.

### L8 — Kategori & Budget · daftar (F7) — [DIUBAH v13]
**Isi:** top bar `Kategori & Budget` + ikon `add` (→ L8a, **hanya admin**). **Pemilih bulan** (`November 2026 ▾`) karena budget berlaku per `YYYY-MM` (F7 AC-3).
- Seksi **Kategori · 10 · gulir untuk semua** — **[DIUBAH v12]** semua **10 kategori bawaan tampil lengkap** dan bisa dicapai (daftar + cari + scroll, UX-03): Makan `restaurant`, Belanja Dapur `shopping_basket`, Transport `directions_car`, Listrik/Air/Internet `bolt`, Sekolah `school`, Kesehatan `medical_services`, Cicilan `credit_card`, Hiburan `movie` (nonaktif), Gaji `payments`, Lain-lain `more_horiz` (ikon D-11). Angka di judul = jumlah baris yang benar-benar ada (10), bukan hiasan.
- Tiap baris kategori **keluar**: ikon + nama + **`▼ keluar · aktif`** + switch `Aktif` (admin). Kategori **masuk** (Gaji) ditulis **`masuk · aktif (tanpa budget)`** — **tanpa panah `▲`** dan tanpa baris di daftar budget, karena budget mengukur konsumsi (D-34). Baris bisa diketuk → L8a (admin).
- Seksi **Budget per Kategori · <bulan>** — tiap baris: `limit 1.400.000 · ▼ terpakai 1.480.000`, progress bar, dan **`▼ 106% · merah ≥100%`**; baris amber ditulis **`▼ 80% · amber ≥80%`**, baris normal **`▼ 33% · netral <80%`**, tanpa batas `▼ belum ada batas → Atur budget`. **[DIUBAH v12]** panah selalu ada — warna tidak pernah berdiri sendiri (F7 AC-6, buta warna).
- **[DIUBAH v13 — role anak]** Layar tetap bisa dibuka anggota (mereka perlu melihat batas), tapi **benar-benar read-only dengan alasan tertulis**: banner `Hanya admin yang bisa mengubah kategori & budget. Anda (anggota) tetap bisa melihat batasnya.` Switch & tombol `+` **tidak ada** (dihapus, bukan abu-abu); **`onclick` baris dicabut dari DOM saat role anak** (14 baris + kontrol admin → `0` handler, `aria-disabled="true"`, `pointer-events:none`), chevron `▸` disembunyikan. Jadi baris tidak berpindah layar dan **tidak memunculkan toast per baris** — penjelasan hanya dari banner. Saat role kembali Admin, handler dipasang ulang. Jalur L8a/L8b dari role anak → tetap di beranda + snackbar satu kali.
- **State:** kosong = "Belum ada kategori" + CTA `Tambah Kategori`; loading = skeleton; error = banner "Gagal sinkron kategori terbaru" + **10 kategori lama tetap terbaca** (offline-first) + 3 baris budget contoh dengan panah.
**Ukur v13:** 10 baris kategori · **17 panah** di state normal (9 baris keluar + 8 di 4 baris budget; Gaji tanpa panah — D-34) · isi 1321px / tampil 692px → menggulir (disengaja: daftar 10 baris, UX-03) · role anak: `0` handler `onclick` di baris/kontrol, klik baris tidak berpindah layar.
**Prinsip UX:** UX-01, UX-03, UX-07, UX-09, UX-10, UX-11, UX-16, UX-18.

### L8a — Form Kategori (tambah/ubah) — [BARU v11]
**Isi:** top bar `Kategori Baru`/`Ubah Kategori` + ikon `delete` (hanya saat ubah). Satu layar, 4 grup:
1. `Nama kategori (wajib)` — input teks, mask tidak perlu; validasi duplikat saat simpan.
2. `Tipe transaksi` — SegmentedButton `Keluar | Masuk` (menentukan kategori muncul di input keluar/masuk).
3. `Ikon` — **maks 7 pilihan per grup (UX-09): 6 ikon populer + `Lainnya`** → sheet 4 ikon sisanya (`credit_card`, `movie`, `payments`, `more_horiz`). Ikon = Material Symbols Rounded (D-11).
4. Baris `Aktif` — switch + keterangan "Nonaktif = tidak muncul di pilihan input, transaksi lama tetap utuh" (tidak ada hard delete dari UI; `is_active`).
- **Pratinjau baris** (ikon + nama + tipe) supaya user melihat hasilnya sebelum simpan.
- Tombol `Simpan Kategori` penuh di bawah (UX-11); snackbar `Kategori disimpan ✓`.
- **State:** error = `errorText` nama bentrok (`Nama "Makan" sudah dipakai kategori lain`) + field border merah, **simpan diblokir** (UX-04); loading = skeleton (simpan). "Kosong" tidak berlaku (form).
**Prinsip UX:** UX-04, UX-05, UX-09, UX-10, UX-15.

### L8b — Atur Budget bulanan per kategori keluar — [BARU v11, +v13 D-34]
**Isi:** top bar `Budget <Kategori>` + ikon `delete` (hapus batas bulan itu). **[BARU v13 — D-34]** Layar ini hanya ada untuk kategori **keluar**; kategori masuk tidak punya entri budget, jadi tautan ke L8b tidak dirender untuknya. Isi:
1. Baris bulan (`November 2026 ▾`) + tag `per bulan`.
2. Dua kartu angka: **▼ Terpakai bulan ini** (`Rp 1.480.000`, keterangan "konsumsi saja (D-17)") dan **Alokasi kategori** (`Rp 1.200.000`, "alokasi ≤ budget" — D-15).
3. Field `Batas budget (Rp)` — mask ribuan; kosong = tanpa batas (tidak ada peringatan).
4. **Pratinjau indikator** langsung: bar + `106% · merah (≥100%)` + chip `lewat Rp 80.000`; keterangan ambang netral/amber/merah dan **persentase selalu teks** (D-11).
5. `Simpan Budget` + `Salin dari bulan lalu` (isi cepat nominal bulan sebelumnya).
- **Validasi (UX-04):** budget < alokasi kategori → simpan diblokir, pesan `Budget Rp 1.000.000 lebih kecil dari alokasi kategori Rp 1.200.000`.
- **State:** kosong = "Belum ada batas bulan ini" + `Isi Budget`; error = validasi di atas **tanpa menghapus konteks** (D-30): bulan, kartu `▼ Terpakai`, `Alokasi`, dan `Salin dari bulan lalu` tetap tampil, hanya field limit yang ditandai; loading = skeleton; sukses = snackbar berisi angka (`Budget Makan disimpan — 106% dari batas`, UX-16).
**Prinsip UX:** UX-01, UX-04, UX-15, UX-16, UX-17.

### L9 — Undang Anggota (F2) — khusus admin — [DIUBAH v11: D-24]
**Isi:** seksi tambah anggota (email + role Admin/Anggota + tombol **`Tambah anggota`**) + daftar anggota (status `Aktif`/`Tertunda`, aksi `Keluarkan` + AlertDialog konfirmasi). **Cari + scroll** (UX-03).
- **[BARU — D-24] Tidak ada email undangan.** Backend hanya menulis baris `members` berstatus `invited`. Maka:
  - Label tombol: **`Tambah anggota`** (bukan "Kirim Undangan").
  - Snackbar: **`Anggota ditambahkan — minta mereka login dengan email ini`** (bukan "Undangan terkirim").
  - Baris baru langsung muncul di daftar dengan chip amber **`Tertunda`** + keterangan `belum pernah login` → itulah bukti undangan tercatat.
  - Catatan kecil di bawah tombol: "Tidak ada email undangan yang dikirim (D-24). Anggota tercatat berstatus Tertunda sampai login sendiri dengan email tersebut."
- Status baris tetap dua: `Aktif` / `Tertunda`. Tidak ada tata letak lain yang berubah.
**Prinsip UX:** UX-03, UX-05, UX-15.

### L13a — Izin akses notifikasi (F3/F9) — prominent disclosure — [DIUBAH v17, sebelumnya L10]
**Isi (satu layar sebelum izin):**
1. **Prominent disclosure** tiga blok: **Apa yang dibaca** — hanya notifikasi aplikasi yang **sudah punya pola** (sekarang **BCA**, 1 dari 12); aplikasi lain dibuang di HP. **Untuk apa** — jadi **draf** di antrean; user tetap memutuskan simpan/ubah/abaikan. **Ke mana disimpan** — nominal & merchant ke Sheet keluarga; **isi notifikasi mentah tidak ditampilkan di layar mana pun kecuali antrean draf**.
2. Konteks "Tanpa izin ini": tidak ada draf otomatis, tapi catat manual/foto nota tetap jalan.
3. Tombol **`Buka Pengaturan Notifikasi`** (izin hanya bisa diberikan dari layar sistem Android — aplikasi tidak bisa menyalakannya sendiri) + `Nanti`.
**State (wajib):**
| State | Isi |
|---|---|
| Normal (kosong = belum diminta) | disclosure + dua tombol; belum ada izin, belum ada draf |
| Error (ditolak) | "Akses notifikasi ditolak" + **apa yang hilang** (draf otomatis BCA, pengingat konfirmasi) vs **yang tetap** (manual, foto nota, rekap); `Buka Pengaturan Lagi` / `Catat Manual Saja` |
| Loading | skeleton + "Memeriksa status izin notifikasi…" |
| Sukses | "Akses diberikan — Nyatet akan membuat draf dari notifikasi BCA, tidak ada yang tersimpan otomatis" + `Lihat Status Listener` |
**Prinsip UX:** UX-05, UX-07, UX-14.

### L13b — Status listener (F3) — [BARU v17]
**Kenapa layar ini ada:** pengguna paling sering bingung ketika izin sudah ada tapi service latar dimatikan sistem (Xiaomi/Oppo/Vivo). Satu layar yang membedakan **izin** vs **service**.
**Isi (normal = aktif):** kartu status: `Listener aktif` + chip netral `aktif`, `Izin diberikan · service berjalan di latar`; `Terakhir menerima notifikasi 26 Nov 2026 14:02 · BCA`; `Draf dari listener: 3 menunggu · 12 tersimpan bulan ini`. Tombol `Buka Panduan Baterai` dan `Aplikasi yang Didukung (1)`.
**State (wajib):**
| State | Isi | Aksi |
|---|---|---|
| Normal (aktif) | seperti di atas | panduan baterai, daftar aplikasi |
| Error (dimatikan sistem) | banner **"Dimatikan oleh sistem"** + rincian: izin `ok`, service latar `mati`, dampak "tidak ada draf baru · **tidak ada data hilang**" | `Buka Panduan Baterai`, `Buka Pengaturan Aplikasi` |
| Kosong (belum diberi izin) | "Listener belum aktif — akses notifikasi belum diberikan" | `Beri Akses Notifikasi`, `Catat Manual` |
| Loading | "Memeriksa izin, service latar, dan notifikasi terakhir…" | — |
| Sukses | "Listener siap" (izin + service diizinkan) | `Lihat Antrean Draf` |
**Prinsip UX:** UX-05, UX-07, UX-16.

### L13c — Panduan baterai per merek (F3) — [BARU v17]
**Isi:** penjelasan singkat kenapa perlu (pabrikan menghentikan service latar) + pemilih merek (`Xiaomi | Oppo | Vivo`, maks 3 = UX-09) + **3 langkah bernomor** untuk Xiaomi: (1) Hemat baterai → **Tanpa batasan**, (2) Autostart → aktifkan, (3) kunci aplikasi di Recent. Catatan bahwa menu Oppo (ColorOS)/Vivo (Funtouch) serupa dengan nama berbeda. Tombol `Buka Pengaturan Aplikasi` + `Sudah Saya Lakukan`.
**State (wajib):** loading = "Menyiapkan panduan sesuai merek HP…"; error = "Tidak bisa membuka pengaturan otomatis" + **jalur manual** (Pengaturan → Aplikasi → Nyatet → Baterai) + coba lagi; kosong = merek belum dipilih; sukses = "Panduan selesai · uji dengan satu transaksi BCA kecil lalu cek antrean".
**Prinsip UX:** UX-02, UX-05, UX-09, UX-13.

### L13d — Aplikasi yang didukung (F3) — [BARU v17]
**Isi:** dua kartu angka — **Punya pola: 1 dari 12** vs **Belum ada pola: 11**; daftar: `BCA — pola lengkap · nominal, tanggal, merchant — aktif`, `11 aplikasi lain — belum ada pola, notifikasinya tidak dibaca sama sekali — menunggu`.
**Aturan teks (mengikat):** tidak boleh menulis "semua bank/e-wallet didukung"; nama aplikasi yang belum berpolа **tidak dicantumkan** supaya tidak disangka sudah didukung. Kalimat wajib: "Kami tidak menebak — kalau pola belum ada, notifikasi diabaikan, bukan dikira-kira nominalnya."
**State (wajib):** normal (1 dari 12); kosong (belum ada pola sama sekali → arahkan catat manual); loading (memuat daftar pola); error (tidak diminta PM, tapi disediakan: gagal memuat daftar → daftar terakhir + coba lagi); sukses (daftar diperbarui — aplikasi baru muncul **setelah** polanya diuji).
**Prinsip UX:** UX-04, UX-05, UX-09, UX-16.

### L16 — Dashboard helicopter view (F16 / D-58 / D-61) — [BARU v21]
**Satu layar, dua sumbu independen.** Urutan baca (atas→bawah): cari → **periode** → neraca 4 keranjang + pembanding → grafik periode → **"Lihat per"** → baris grup.
**1. Kontrol periode (sumbu 1).** SegmentedButton 4 pilihan **Tahun | Bulan | Minggu | Hari**, tinggi **48dp**, pilihan aktif ditandai **teks + isian** (bukan warna saja), diingat setelah aplikasi dibuka ulang. Di bawahnya satu baris label periode + jumlah transaksi, contoh `November 2026 · 32 transaksi`.
**2. Neraca 4 keranjang (D-17).** Satu kartu berisi 4 tile 2×2 (masing-masing ≥48dp, bisa diketuk): `▲ Masuk`, `▼ Terpakai`, `Disisihkan`, `Sisa kas`. Nominal penuh (`Rp 8.750.000`).
**3. Pembanding.** Selalu menyebut pembandingnya: `vs Oktober 2026: terpakai Rp 320.000 lebih kecil`. Tidak ada "naik/turun" tanpa pembanding.
**4. Grafik per periode — beda bentuk, bukan satu grafik dipakai ulang:**
| Periode | Bentuk grafik | Alasan |
|---|---|---|
| Tahun | 12 kolom (Jan–Des), label tiap 2 bulan | pola musiman setahun |
| Bulan | 4 kolom (Mgg 1–4, ISO) | ritme mingguan dalam bulan |
| Minggu | 7 kolom (Sen–Min) | hari mana yang berat |
| Hari | **tanpa grafik** → alur 4 keranjang (`Masuk → Terpakai / Disisihkan → Sisa`) | satu hari tidak butuh grafik; yang dicari alurnya |
**5. "Lihat per" (sumbu 2, D-61).** Kontrol terpisah dari chip filter, label **`Lihat per`**, 5 pilihan: **Anggota | Kategori | Pemasukan | Pengeluaran | Arus kas** (≥48dp, aktif ditandai teks). Ganti periode tidak mereset dimensi dan sebaliknya; keduanya diingat.
- **Anggota:** baris `Ayah · 12 transaksi · Rp 2.480.000`; transaksi tanpa anggota masuk grup **"Tanpa anggota"** (tidak disembunyikan).
- **Kategori/Pengeluaran:** urut terpakai terbesar (D-50). Total dimensi Pengeluaran **harus sama** dengan tile `Terpakai`.
- **Pemasukan:** total **harus sama** dengan tile `Masuk`.
- **Arus kas:** 4 langkah bernominal (`1. Masuk → 2. Terpakai → 3. Disisihkan → 4. Sisa kas`), bukan satu angka keluar.
**Batas 3 ketuk (D-58):** dari level mana pun → baris grup (1) → daftar transaksi (2) → baris (3) → detail. Tahun→Bulan→Minggu→Hari boleh lebih panjang **karena breadcrumb memberi konteks**, bukan karena batas 3 ketuk dibatalkan.
**Tanpa scroll (terukur):**
| Frame | Area isi | Terlihat tanpa scroll |
|---|---|---|
| 390×780 | 633px | cari, periode, label+pembanding, **4 tile keranjang**, grafik, chip `Lihat per`, **4/4 baris grup** (isi 665px; 32px terakhir hanya catatan urutan) |
| **360×640** | **493px** | cari, periode, label+pembanding, **4 tile keranjang**, grafik, chip `Lihat per`, **2/4 baris grup** (2 grup sisa perlu geser 172px) |
**State wajib:**
| State | Isi |
|---|---|
| Memuat | skeleton 4 blok + "Menghitung periode dari data lokal…" |
| Kosong (periode tanpa transaksi) | `November 2026 belum ada transaksi` + `Catat Transaksi` + `Lihat Setahun` |
| Error | banner "Gagal memuat angka terbaru" + **angka periode tetap tampil** (D-30) + `Coba lagi` |
| Offline | banner netral "Offline. Angka dari data lokal; 3 transaksi belum tersinkron…" + `Lihat 3 Draf` |
**Prinsip UX:** UX-01, UX-03, UX-11, UX-14, UX-16, UX-17, UX-19.

### L17 — Level drill + breadcrumb (F16) — [BARU v21]
Satu pola untuk **bulan / minggu / hari / daftar transaksi**:
1. **Breadcrumb — sticky di atas** (`position:sticky; top:0`), tinggi baris 48dp, bisa digulir horizontal, contoh `2026 › Nov › Mgg 4 › 28 Nov`. Level aktif ditulis tebal tanpa panah. Mengetuk level atas **mengembalikan filter + posisi gulir** level itu (D-16), bukan reset. Setelah 2× tinggi baris tergulir, breadcrumb tetap menempel (tidak ikut hilang).
2. **Ringkasan level:** `Jumat, 28 Nov 2026 · 3 transaksi · total Rp 135.000` + baris konteks (`Kategori: Makan · Anggota: Raka · Lihat per: Kategori`) — total level atas = jumlah baris di bawahnya (D-16).
3. **Chip filter aktif** yang bisa dilepas (`Kategori: Makan ×`, `Anggota: Raka ×`) + `Reset semua`; kontrol urut berlabel (`Tanggal terbaru` / `Nominal` / `Merchant A–Z`).
4. **Baris transaksi:** merchant + panah arah, tanggal · anggota · kategori, **nomor transaksi kecil** (`NYT-261126-003 · ref TRX-8891` atau `· tanpa no. referensi`), nominal di kanan, dan tombol aksi baris (`⋯`) 48dp untuk **Edit / Hapus** (hak akses D-03/F6).
5. **Tanpa scroll 360×640:** breadcrumb + ringkasan + chip filter + urut + **2 baris transaksi** terlihat (isi 787px / area 552px).
**State:** memuat (skeleton), kosong-periode (`Mgg 5 · 30 Nov 2026 tanpa transaksi` + `Pindah Periode` + `Catat Transaksi`), error (daftar lama tetap tampil, D-30), offline (banner + daftar lokal, edit/hapus tetap bisa).
**Prinsip UX:** UX-03, UX-05, UX-12, UX-13, UX-16, UX-18, UX-19.

### L18 — Komponen cari lintas halaman (F17 / D-59) — [PERLUASAN L15]
**Satu komponen, dipasang di setiap layar data** (beranda, dashboard L16, transaksi, rincian, kategori & budget, tujuan, anggota, level L17). Cakupan default = **jenis data layar itu**; bila hasil kosong, satu tombol **`Cari di semua`** membuka hasil global berkelompok.
**Bentuk:** kolom 48dp (ikon cari + input + tombol bersihkan), satu baris bantuan 11px: `Koma = AND (maks 5 kata). Nominal polos: 150000.`
**Perilaku kata (D-59):** koma = **AND**; tiap kata boleh mengenai field berbeda (merchant, catatan, `ref_no`, **nomor transaksi**, nama akun); urutan bebas; spasi tepi & koma akhir diabaikan; **maks 5 kata**; koma tidak pernah format ribuan. `raw_text` **tidak** diindeks. `ref_no` & nomor transaksi dibandingkan tanpa peduli huruf besar/kecil.
**State komponen:**
| State | Tampilan | Tinggi |
|---|---|---|
| Kosong | hanya kolom + bantuan | 63px |
| 1 kata | kolom + bantuan + penghitung `1 kata · N hasil` | 63px |
| 2–3 kata | kolom + **chip per kata** (`gopay ×`, `bensin ×`) + `2 kata · N hasil` | 111px (chip ≥48dp, bisa dilepas satu per satu) |
| 0 hasil | kata yang dicari + `Hapus filter` + **`Cari di semua`** | isi layar |
| Memuat | "Mencari di data lokal…" (data lokal, <1 detik) | isi layar |
**Cakupan mockup (demonstrabel):** kolom cari terpasang di **beranda, L16, L17 (dipakai juga sebagai detail kategori — filter kategori melekat), transaksi, rincian, kategori & budget, tujuan, anggota**. **Detail anggota & detail tujuan belum ada sebagai layar terpisah** (keduanya masih daftar L9/L5 yang sudah punya kolom cari); membuat layar detail hanya untuk menaruh kolom cari akan menambah dua layar tanpa isi baru — jadi tidak dibuat sampai ada kebutuhan isi detail.
**Tidak menutupi FAB:** komponen berada di aliran normal (bukan overlay), menempel di bawah top bar; FAB tetap `bottom:16px` + `right:16px` di atas bottom nav. Saat mode cari aktif, FAB **tidak bergeser**; daftar hasil diberi `padding-bottom: 88px` supaya baris terakhir tidak tertutup FAB.
**Urutan hasil (permintaan owner):** hasil diurutkan **skor relevansi menurun**, bukan urutan data. Bobot: nama/merchant & `ref_no` ×3 (persis 100, awalan 80, mengandung 55), nomor transaksi & kategori ×2, anggota & akun ×1; AND menjumlahkan skor tiap kata. Contoh `ma` → `Gaji PT Maju` (165) sebelum `Warung Padang` (160).
**Prinsip UX:** UX-03, UX-04, UX-07, UX-11, UX-12.

### L20 — Hasil cari global (F17 / D-59 + D-62) — [BARU v21]
**Kenapa layar sendiri:** mengirim hasil global ke beranda menghapus konteks layar asal — persis yang dilarang D-16.
**Isi:** top bar `Hasil cari` + `×` (hapus kata). **Baris asal selalu tampil:** `dari: Transaksi · Nov 2026` + catatan "kembali mengembalikan layar asal beserta kata cari & filternya".
- **Chip kata** (≥48dp) yang bisa dilepas satu per satu + `Hapus semua`; penghitung `N kata · M hasil · koma = AND (maks 5). Nominal polos: 150000.`
- **Kelompok hasil** dengan jumlah: `Transaksi 1`, `Kategori 1`, `Tujuan n`, `Anggota n` — baris transaksi memakai format L17 (nomor kecil + ref), baris lain jenis + status.
- **`×` / `Hapus semua`** mengosongkan kata tanpa meninggalkan layar; bila kosong, tampil keadaan "Tidak ada hasil" dengan `Hapus semua kata` dan `Kembali ke <layar asal>`.
**State:** normal (≥1 kelompok), **0 hasil** (kata + dua aksi), loading (`Mencari di semua jenis data…`).
**Kembali:** tombol back mengembalikan **layar asal** (`beranda`/`transaksi`/…) **beserta kata cari & filternya** — bukan beranda kosong.
**Prinsip UX:** UX-03, UX-05, UX-12, UX-16.

### L19 — Detail transaksi: dua nomor + edit/hapus (F18 / D-60) — [PERLUASAN §3.3]
Urutan baris wajib (tidak boleh tertukar):
1. **No. transaksi** — `NYT-YYMMDD-NNN`, **selalu ada**, dibuat aplikasi sekali saat insert, tidak berubah saat edit, dengan tombol **salin** 48dp (umpan balik `Nomor transaksi disalin: NYT-261126-003`).
2. **No. referensi** — hanya bila terisi (`TRX-8891`), label sumber `dari notifikasi`/`dari nota`; bila kosong **tidak ditampilkan** sebagai baris kosong, cukup `tanpa no. referensi` di daftar.
3. Nomor di daftar ditulis **kecil** (`10px`, `tabular-nums`) di bawah tanggal — tidak boleh mengalahkan nominal secara visual.
**Aksi:** `Edit transaksi` (primer) + `Hapus` (teks merah, outline) — keduanya 48dp. Hak akses: anggota hanya miliknya, ≤7 hari, **tanpa hapus**; admin semua.
**Dialog hapus:** kartu `Hapus transaksi ini?` berisi nomor + merchant + nominal + tanggal, dijelaskan **soft delete + audit log** dan **urungkan 5 detik**, tombol `Batal` / `Hapus transaksi` (merah).
**Setelah hapus:** snackbar `Transaksi dihapus — total periode diperbarui` + tombol **`Urungkan`** yang hidup **5 detik**; setelah diurungkan → `Dibatalkan — transaksi dipulihkan`. Semua angka periode yang terbuka ikut berubah tanpa restart.

### L15 — Pencarian global, filter per layar, urutan (F15 / D-50) — [BARU v19]
**Cari satu pintu di beranda (bukan layar baru):** kolom cari langsung di bawah top bar beranda (`Cari transaksi, kategori, tujuan, anggota…`, `aria-label` eksplisit). Saat kosong → beranda tampil normal; saat diketik → **seluruh isi beranda diganti hasil**, bukan membuka layar baru.
- **Hasil berkelompok** dengan judul + **jumlah**: `Transaksi 1`, `Kategori 1`, `Tujuan`, `Anggota`. Kelompok tanpa hasil tidak ditampilkan.
- **Cakupan transaksi:** nama merchant, catatan, `ref_no`, nama akun. **`raw_text` notifikasi tidak pernah diindeks** (D-50 keputusan 4) — dinyatakan di kaki hasil: "`raw_text` notifikasi tidak pernah diindeks (D-50)".
- **Konteks tiap hasil:** baris transaksi menampilkan jenis (`▼`/`▲`), tanggal, akun (`BCA ···1234`), **nomor referensi bila ada** (`No. referensi TRX-8891`; bila tidak ada ditulis `tanpa nomor referensi`), dan nominal berformat uang (`Rp 85.000`). Kategori/tujuan/anggota menampilkan jenis + status ringkas.
- **Mengetuk hasil** membuka layar tujuan (transaksi → detail, kategori → L8, tujuan → L5, anggota → L9) dengan filter & posisi gulir terpasang (D-16), bukan beranda yang di-reset.
- **0 hasil:** keadaan kosong memuat **kata yang dicari** + tombol **`Hapus filter`** (bukan layar kosong).
- **Loading:** indikator singkat "Mencari di data lokal…" (data lokal; Q-07: 200 transaksi <1 detik). Tidak memblokir UI.
**Filter per layar (tidak dipaksakan seragam, D-50 keputusan 2):**
| Layar | Filter | Urutan (label teks, bukan ikon) |
|---|---|---|
| Transaksi | panel `Filter`: **bulan**, **jenis** (Semua/Keluar/Masuk/Transfer), **kategori** (maks 7 + Lainnya), **anggota**, **sumber** (Semua/Notifikasi/OCR/Manual) | `Tanggal terbaru` (default) · `Nominal` · `Merchant A–Z` |
| Kategori & Budget (L8) | chip `Status: aktif` (bisa dilepas) + `Nonaktif` | `Terpakai terbesar` (default) · `Nama A–Z` |
| Anggota (L9) | chip `Aktif` / `Tertunda` | tetap **status lalu nama** (tidak ada pilihan lain) |
| Tujuan (L5) | chip `Semua tujuan` (aktif) + `Tercapai` + `Aktif` | `Tenggat terdekat` (default) · `Nama A–Z` |
**Filter aktif terlihat & bisa dilepas satu per satu:** deretan chip `Bulan: Nov 2026 ×`, `Kategori: Makan ×`, ditambah `Reset semua`. Tombol panel menampilkan hitungan (`Filter · 2`).
**Keadaan panel filter:** normal, kosong ("Belum ada filter dipilih" + `Mulai Pilih`), loading (menyiapkan pilihan dari data lokal). Panel ditutup dengan `×` di top bar.
**Batas keras:** semua kontrol ≥48dp di 5 state (D-28); tidak ada `raw_text` di hasil cari; **tidak ada layar pengganti halaman legal** (D-45 tetap — tautan legal hanya baris nonaktif/aktif di L14).
**Prinsip UX:** UX-01, UX-03, UX-04, UX-07, UX-11, UX-12, UX-16.

### L14 — Pengaturan (F9 + REL-03) — [BARU v18]
**Satu layar, urut: identitas → privasi & data → versi → pengaturan lain.**
1. **Identitas (read-only):** avatar, nama, email, chip role (`admin`/`anggota`), `Buku keluarga: Keluarga Contoh · role dibaca server`. Tidak ada kontrol ubah role/nama keluarga di sini — role hanya lewat L9.
2. **Privasi & data:**
   - **`Kebijakan privasi`** dan **`Minta hapus data`** — **[DIUBAH v20 — D-45]** selama halaman belum terbit: baris **nonaktif** (tanpa `href`, `aria-disabled="true"`, opasitas 0.55, tanpa chevron) dengan alasan tertulis persis **`Halaman belum terbit`**. **Tidak ada alamat contoh di layar** dan **tidak ada halaman in-app pengganti**. Saat URL diisi (fase rilis), baris menjadi `<a target="_blank">` dan membuka browser (`ACTION_VIEW`) — satu perilaku, tanpa flag.
   - **`Hapus akun saya`** (merah) → L12a, dengan subteks "hapus sungguhan · tidak bisa diurungkan" (tetap aktif; tidak bergantung URL legal).
3. **Versi:** `Versi aplikasi 0.1.0 · build 10001` (versionName + versionCode, dibaca user) + chip build type (`play`/`sideload`).
   - **[D-26 / REL-04] Build Play:** baris `Cek update sekarang` **tidak dirender sama sekali** (bukan `disabled`, bukan `visibility:hidden`) — diganti teks "Update lewat Play Store (build Play tidak memuat cek update)".
   - **Build sideload:** baris `Cek update sekarang` + `Terakhir dicek: 26 Nov 2026 09:12 · sumber GitHub Releases` → L14b.
4. **Pengaturan lain:** `Status notifikasi` (→ L13b) · `Kategori & Budget` (→ L8, **hanya admin**; baris hilang untuk anggota, bukan abu-abu).
**State (wajib):** normal (profil + semua baris), loading (skeleton "Memuat profil dari server…"), error (banner "Gagal memuat profil terbaru" + data lama + `Coba lagi`; tautan privasi tetap butuh internet — dinyatakan), kosong (belum login → "Belum ada akun aktif" + `Masuk`).
**Prinsip UX:** UX-04, UX-05, UX-07, UX-10, UX-15.

### L14b — Cek update (khusus build sideload, D-26) — [BARU v18]
**Isi:** top bar `Cek update`. Kartu status + `Terakhir dicek`, tombol `Cek update sekarang`, catatan sumber (`GitHub Releases repo publik dwikyfarid/nyatet`, tanpa token/kredensial).
**State (wajib):**
| State | Isi |
|---|---|
| Normal | "Versi terbaru — terpasang 0.1.0 · build 10001" + `Cek update sekarang` |
| Sukses | **"Ada versi baru: 0.2.0 (build 10002)"** · APK 59,8 MB · **≤3 catatan rilis** · catatan verifikasi (ukuran, nama paket, sertifikat) · `Unduh & pasang` + `Nanti (tanya lagi 24 jam)` |
| Loading | "Memeriksa versi terbaru… tidak memblokir pemakaian" |
| Error | "Tidak bisa cek update" (offline/gagal jaringan/rate limit) + `Coba lagi`; "tidak ada crash dan tidak ada data yang berubah" |
| Kosong | "Belum pernah dicek" + `Cek update sekarang` |
**Aturan:** tidak pernah memasang tanpa persetujuan di layar pemasangan sistem; APK yang tidak cocok (ukuran/paket/sertifikat) ditolak dengan pesan `APK tidak cocok dengan aplikasi ini` dan file dihapus. **Tidak ada** di build Play.
**Prinsip UX:** UX-04, UX-05, UX-07, UX-16.

### L11a — Ambil Foto Nota (F5) — [BARU v11]
**Isi:** top bar `Foto Nota` + ikon `flash`. 
1. **Viewfinder** (bingkai gelap + 4 sudut penanda) berisi pratinjau nota; hint di dalam bingkai: `Posisikan seluruh nota di dalam bingkai · cahaya cukup · tidak miring`.
2. SegmentedButton sumber: **`Kamera | Galeri`** (satu kontrol, bukan dua tombol terpisah).
3. Tombol utama `Ambil Foto & Baca` (penuh, sepertiga bawah — UX-11) → jalankan OCR lalu buka L11b.
4. Catatan privasi: yang dibaca **di HP** = total, tanggal, nama toko (ML Kit, offline); foto asli diunggah ke Drive keluarga, Sheet hanya menyimpan tautan.
- **State:** error = izin kamera ditolak → penjelasan + `Buka Pengaturan` + `Pilih dari Galeri` (jalur alternatif tanpa izin); loading = skeleton bingkai + tombol (menunggu kamera siap). "Kosong" tidak berlaku (layar aksi).
**Prinsip UX:** UX-05, UX-07, UX-11, UX-14.

### L11b — Periksa Hasil OCR (F5) — [BARU v11]
**Isi:** top bar `Periksa Hasil Nota`. 
1. **Header hasil**: thumbnail foto nota (bisa diketuk untuk memperbesar) + `3 field terbaca` + skor per field (`Total 92% · Tanggal 88% · Toko 61%`) + `1 field perlu diperiksa`.
2. **Field hasil OCR, bisa dikoreksi (F5 AC-3):** `Total` (mask Rp, tag hijau `yakin 92%`), `Tanggal & waktu` (tag `yakin 88%`), `Nama toko (catatan)` (tag amber **`periksa 61%`** + border amber + hint "betulkan bila salah; boleh dikosongkan").
   - Aturan ambang: skor **<85% → tag amber "periksa"**, ≥85% → tag hijau "yakin". Keyakinan selalu **teks**, bukan warna saja (UX-01).
3. `Kategori (wajib)` — chip maks 7 (default kategori terakhir).
4. Aksi: `Ulangi Foto` (sekunder) + **`Pakai & Simpan`** (primer). **[BARU v12 — D-29] Tombol `Pakai & Simpan` nonaktif selama masih ada field bertag `periksa`**; aktif setelah field itu diketuk/diubah (`periksa 61%` → `diperiksa ✓`). Dihitung dan ditulis: `1 field perlu diperiksa — tombol simpan aktif setelah dikonfirmasi` → berubah `Semua field sudah diperiksa — siap disimpan.` **[BARU v13, diperbaiki v14]** **Satu sumber angka:** sisa field ragu dihitung dari DOM (`#scr-ocr-review .low-conf`), lalu **semua** tampilan diturunkan dari angka itu — header, baris skor, baris status, hint field, tag, border field, penghitung bawah, **dan status tombol**. Tidak ada update manual per elemen (itu penyebab v13 kontradiktif). Teks turunan: header `1 field perlu diperiksa` → `Semua field diperiksa`; skor `… Toko 61%` → `… Toko diperiksa ✓`; status `1 dari 3 field belum dikonfirmasi` → `Tidak ada field tersisa — siap disimpan` (hijau); hint field ikut berubah. Tidak boleh ada sisa `61%`.
**[BARU v14] Status tombol dihitung saat layar dirender**, bukan efek samping fungsi: `disabled = (sisa field ragu > 0)`. Jadi kasus normal **semua field ≥85%** langsung bisa disimpan (tombol aktif tanpa disentuh) — v12/v13 salah di titik ini karena tombol hanya diaktifkan oleh `ocrFix()`.
**[BARU v14] Toggle state untuk QA:** tombol toolbar `OCR: 1 ragu` ⇄ `OCR: semua ≥85%` mengubah data (class `low-conf`), bukan tampilan, sehingga kedua kasus bisa diuji tanpa menyunting DOM. Snackbar berisi angka: `Tersimpan (ocr) — sisa kas bulan ini Rp 3.125.000` (UX-16).
5. Catatan: transaksi ditandai **`source = ocr`** supaya bisa diaudit.
- **State:** loading = "Membaca nota… (di HP, tanpa internet)" + skeleton field; error = `Total tidak terbaca` + input manual wajib (simpan diblokir sampai total diisi) + aksi `Foto Ulang`/`Simpan Manual`; "kosong" tidak berlaku (hasil selalu ada atau pindah ke error).
**Prinsip UX:** UX-02, UX-04, UX-05, UX-16.

### L11c — Lihat Nota di detail transaksi (F5) — [DIUBAH v11]
**Isi:** top bar `Nota` + ikon `more` (menu ganti/hapus foto). 
1. Kartu foto nota (pratinjau struk) + kontrol zoom `−`/`+` 48dp.
2. Kartu metadata: `Status` (`tertaut` / belum terunggah), `receipt_url` (Drive keluarga, bisa diketuk), `Sumber data` (`ocr · total 85.000 · 26 Nov 2026 12:30`).
3. `Ganti Foto Nota` (→ L11a). Hapus foto = admin/pemilik transaksi (soft delete; file di Drive dibersihkan terpisah).
- **State:** kosong = "Belum ada foto nota" + `Foto Nota Sekarang`; error = banner "Foto belum terunggah ke Drive (offline) — tersimpan di HP, akan diunggah otomatis" + foto & transaksi tetap bisa dilihat; loading = skeleton foto + metadata.
**Prinsip UX:** UX-03, UX-05, UX-07, UX-16.

### L12a — Hapus akun sendiri (F12 / D-33) — [BARU v16]
**Aturan masuk:** hanya untuk status **`active`**. Untuk anggota `invited` **tombol hapus akun tidak dirender** (tidak ada data yang perlu dihapus) — bukan abu-abu, tapi tidak ada.
**Isi (satu layar):**
1. Banner: **"Ini hapus sungguhan, bukan disembunyikan. Tidak ada tombol urungkan dan tidak ada pemulihan akun."**
2. **Dua kolom jujur** (inti keputusan user):
   - **Yang dihapus:** email & nama · baris anggota di keluarga · namamu di riwayat → jadi label **"Anggota dihapus"** · catatan audit yang memuat email/nama.
   - **Yang tetap:** nominal, tanggal, kategori · catatan & nota transaksimu · **total, budget, drill-down keluarga tidak berubah** · transaksi tetap ada dengan label "Anggota dihapus".
3. **[DIUBAH v20 — D-46 keputusan 1] Dialog konfirmasi, bukan mengetik.** Kartu dialog `Hapus akun ini?` berisi **3 akibat**: (1) **data keluarga tetap ada** — nominal, kategori, total tidak berubah, transaksi berlabel "Anggota dihapus"; (2) **akun tidak bisa dipulihkan**; (3) **pemetaan email dicabut**. Tombol: `Batal` + tombol destruktif **`Hapus akun saya`**. Ketik hanya dipakai di **L12c** untuk nama keluarga (D-46: ketik hanya untuk `family.delete`).
4. Footnote: "Konfirmasi berupa dialog, bukan mengetik (D-46): data keluarga tetap ada, jadi friksi tambahan tidak menambah keselamatan".
**State (wajib):**
| State | Isi |
|---|---|
| Kosong | "Tidak ada yang dihapus" (dialog ditutup) + `Buka Dialog Lagi` |
| Loading | skeleton + "Menghapus akun… proses ini mengubah riwayat, bukan menghapusnya" |
| Error | banner **alasan server** (`FORBIDDEN`: "Masih ada anggota aktif lain…") + status "belum dihapus" + `Buka Anggota (L9)` / `Batal` |
| Sukses | cek + "Akun dihapus" + **12 transaksi tetap ada (label Anggota dihapus)** + 7 audit dibersihkan + "data keluarga tidak berubah" + `Keluar ke layar masuk` |
**Prinsip UX:** UX-04, UX-05, UX-07, UX-16.

### L12b — Admin belum bisa hapus akun — [BARU v16]
**Kapan:** `account.delete` → `FORBIDDEN` karena masih ada anggota/admin aktif lain, atau admin terakhir yang diarahkan ke `family.delete`.
**Isi:** judul **"Kamu masih admin keluarga ini"** + alasan (keluarga tidak boleh tanpa admin) + **jalan keluar**, bukan hanya penolakan:
- Kartu: anggota aktif lain (`Ibu (admin) · Raka (anggota)`) + "Pindahkan peran admin ke Ibu di L9 (`member.setRole`), lalu hapus akunmu."
- Tombol utama **`Pindahkan admin di Anggota (L9)`**; tombol `Hapus buku keluarga…` **hanya tampil untuk admin terakhir** (state kosong), dengan keterangan bahwa bila masih ada admin lain tombol itu ditolak `FORBIDDEN`.
**State (wajib):**
| State | Isi |
|---|---|
| Normal | ada anggota/admin aktif lain → arahkan ke L9 |
| Kosong | "Kamu satu-satunya anggota aktif" → **hanya** `Hapus buku keluarga` (L12c) + `Batal` |
| Loading | "Memeriksa peran & anggota aktif…" + skeleton |
| Error | `FORBIDDEN` "Masih ada admin lain. Turunkan admin lain dulu lewat Anggota." + `Buka Anggota (L9)` |
| Sukses | "Peran admin sudah dipindah — kamu sekarang anggota" + `Lanjut hapus akun` (→ L12a) |
**Prinsip UX:** UX-04, UX-05, UX-07, UX-16.

### L12c — Hapus buku keluarga (admin terakhir) — [BARU v16]
**Kapan:** admin terakhir memanggil `family.delete` (tidak ada anggota aktif lain).
**Isi:**
1. Banner merah: **"Tidak bisa dibatalkan. Semua baris di 7 tab dihapus, file Sheet dan folder foto nota di-trash, dan semua anggota kehilangan akses."**
2. Daftar **7 tab** yang ikut terhapus + jumlah baris contoh (`transactions 129`, `members 4`, `categories 10`, `budgets 12`, `goals 2`, `config_parser 6`, `audit_log 7`) — diberi label "Data contoh"; catatan bahwa header tab ditulis ulang supaya file hasil restore tidak rusak.
3. **[DIUBAH v18 — koreksi fakta backend]** **Folder foto nota di Drive ikut di-trash** bersama buku keluarga. Baris di daftar: ikon kamera + `Foto nota (folder Drive)` + `ikut dipindah ke trash bersama buku keluarga` + chip `dihapus`, sebaris dengan chip 7 tab. Status folder nota dari server **tidak** ditampilkan sebagai nama field teknis (`receiptFolderTrashed`), cukup sebagai "foto nota".
4. Field konfirmasi: **ketik nama keluarga persis** (`Keluarga Contoh`); tombol hapus nonaktif sampai cocok (trim di tepi diabaikan server, huruf besar/kecil harus sama).
5. Tombol `Hapus buku keluarga` (merah) + `Batal, kembali ke beranda`.
**State (wajib):**
| State | Isi |
|---|---|
| Kosong | "Nama keluarga belum cocok" + `Ketik Ulang`; tidak ada data berubah |
| Loading | kalimat progres (129 baris · 7 tab · trash · 4 anggota) + bar 62% + catatan "operasi bisa lama, panggil ulang aman (idempoten)" |
| Error | banner memisahkan **`FORBIDDEN`** (masih ada admin lain → L9) dan **`VALIDATION`** (nama tidak cocok → ketik ulang); "belum ada yang terhapus" |
| Sukses | "Buku keluarga dihapus · 129 baris · file Sheet **& folder foto nota** di-trash · 4 pemetaan dicabut · semua anggota → needsFamilySetup" + **"Tidak ada pemulihan dari aplikasi"** (restore hanya dari trash Drive, di luar aplikasi) + `Keluar ke layar masuk` |
**Prinsip UX:** UX-04, UX-05, UX-07, UX-16, UX-19.

---

## 4. Matriks State Wajib (kosong / error / loading / sukses)
| Layar | Kosong | Error | Loading | Sukses |
|---|---|---|---|---|
| Cockpit (L2) | sisa `Rp 0` + CTA catat | banner sync + data lama | skeleton | — |
| Rincian/Daftar (L3) | "Belum ada transaksi" + CTA | banner + coba lagi | skeleton | — |
| Alokasi (L4) | kategori belum dialokasi | blokir simpan + pesan nominal | skeleton | Snackbar angka sisa |
| Tujuan (L5) | "Belum ada tujuan" + CTA | banner + coba lagi | skeleton | Snackbar `Tujuan dibuat` |
| Input (L6) | — | errorText nominal/kategori | spinner simpan | Snackbar angka sisa (UX-16) |
| Antrean (L7) | "Tidak ada draf" | banner + coba lagi | skeleton | Snackbar `Tersimpan — sisa kas bulan ini Rp X` / abai |
| Kategori/Budget (L8) | "Belum ada kategori" + CTA `Tambah Kategori` (admin) | banner sync + **10 kategori lama tetap tampil** | skeleton | Snackbar tersimpan · role anak: read-only + alasan tertulis |
| Form kategori (L8a) | — (form) | errorText nama bentrok + simpan blokir | skeleton simpan | Snackbar `Kategori disimpan` |
| Atur budget (L8b) | "Belum ada batas bulan ini" + `Isi Budget` | errorText budget < alokasi **+ konteks tetap** (bulan, Terpakai, Alokasi, Salin) — D-30 | skeleton | Snackbar `Budget disimpan — <persen>` |
| Ambil nota (L11a) | — (layar aksi) | izin kamera ditolak + jalur Galeri | skeleton bingkai | lanjut ke L11b |
| Hasil OCR (L11b) | — (hasil/error) | `Total tidak terbaca` + isi manual | "Membaca nota…" | Snackbar `Tersimpan (ocr) — sisa Rp X` · field `<85%` mengunci `Pakai & Simpan` (D-29) |
| Nota (L11c) | "Belum ada foto nota" + CTA | banner offline + foto tetap tampil | skeleton | Snackbar ganti foto |
| Undang (L9) | daftar kosong + CTA | errorText email | spinner tambah | Snackbar `Anggota ditambahkan — minta login` (D-24) |
| Login (L1) | — | banner + coba lagi | spinner | masuk beranda |
| Setup keluarga (L1a) | nama kosong + CTA isi | banner **alasan server** (`FORBIDDEN`) + `Coba lagi`/`Keluar` | skeleton "Membuat buku…" | cek + nama buku + `role: admin` + `Masuk ke beranda` |
| Status akses (L1b) | `NO_FAMILY` + CTA buat/keluar | `FORBIDDEN` "Aksesmu dicabut admin keluarga" + `Keluar` | "Memeriksa akses…" | "Akses aktif" → beranda |
| Sesi berakhir (L1c) | "Tidak ada draf tertunda" | `UNAUTHENTICATED` + **draf tetap** + coba masuk lagi | "Memeriksa sesi…" | "Sesi diperbarui" → beranda |
| Hapus akun (L12a) | dialog ditutup → "Tidak ada yang dihapus" + `Buka Dialog Lagi` | `FORBIDDEN` "masih ada anggota aktif lain" + L9 | "Menghapus akun…" | "Akun dihapus · identitas hilang, transaksi tetap" |
| Admin terhalang (L12b) | admin tunggal → hanya L12c | `FORBIDDEN` "masih ada admin lain" | "Memeriksa peran…" | "Peran dipindah" → L12a |
| Hapus keluarga (L12c) | nama belum cocok | `FORBIDDEN` / `VALIDATION` | progres + "idempoten" | "129 baris · trash · akses dicabut" |
| Izin notifikasi (L13a) | belum diminta (disclosure) | ditolak + apa yang hilang | memeriksa izin | "Akses diberikan" |
| Status listener (L13b) | belum ada izin | dimatikan sistem / izin dicabut | memeriksa izin+service | "Listener siap" |
| Panduan baterai (L13c) | merek belum dipilih | tak bisa buka pengaturan → manual | menyiapkan panduan | "Panduan selesai" |
| Aplikasi didukung (L13d) | 0 pola sama sekali | gagal memuat daftar | memuat pola | daftar diperbarui |
| Pengaturan (L14) | belum login | gagal muat profil + data lama | skeleton profil | — |
| Cek update (L14b, sideload) | belum pernah dicek | gagal jaringan/rate limit | memeriksa versi | versi baru + `Unduh & pasang` |
| Cari global (L2) | — (beranda normal) | 0 hasil: kata + `Hapus filter` + `Cari di semua` | "Mencari di data lokal…" | hasil berkelompok + jumlah |
| Dashboard HP (L16) | periode tanpa transaksi + 2 aksi | gagal muat, angka tetap tampil | skeleton 4 blok | — (angka selalu tampil) |
| Level drill (L17) | periode kosong + pindah/catat | daftar lama tetap tampil | skeleton | — |
| Hasil global (L20) | 0 hasil: kata + `Hapus semua kata` + `Kembali ke <asal>` | — | "Mencari di semua jenis data…" | kelompok + jumlah, chip kata |
| Offline (semua layar data) | — | — | — | banner netral + data lokal tetap |
| Panel filter (L15) | "Belum ada filter dipilih" | — | menyiapkan pilihan | filter diterapkan + chip aktif |

---

## 5. Perbedaan Admin vs Anggota (Anak)
| Elemen | Admin | Anggota (Anak) |
|---|---|---|
| Cockpit | keluarga penuh | milik sendiri |
| Transaksi | semua, edit/hapus semua | milik sendiri, edit ≤7 hari, hapus tidak |
| Alokasi | edit | read-only |
| Tujuan | buat/edit/hapus + setor | lihat + **setor** (D-20); tidak kelola |
| Kategori & budget | ya (L8/L8a/L8b) | **read-only**: L8 tanpa switch/tombol `+`, `onclick` baris dicabut (0 handler), banner alasan; L8a/L8b & L8b (kategori masuk) tidak ditautkan |
| Foto nota | tambah/ganti/hapus pada semua transaksi | tambah/ganti pada transaksinya; hapus tidak |
| Undang/keluarkan | ya (D-24: tanpa email) | tidak |
| Buat buku keluarga (L1a) | otomatis jadi admin buku itu (role dari Sheet) | **tidak ada pemilih role** di layar mana pun kecuali L9 |
| Hapus akun (L12a) | **tidak tersedia** selama masih ada anggota aktif lain (→ L12b) | tersedia kapan saja (status `active`; tidak dirender bila `invited`) |
| Hapus buku keluarga (L12c) | hanya **admin terakhir** | tidak |

---

## 6. Pemetaan 19 Prinsip UX → Wujud di Desain (kontrak, D-14)
| ID | Prinsip | Wujud di desain | Contoh layar |
|---|---|---|---|
| UX-01 | Psychology of colors | hijau=masuk/dalam alokasi, amber/merah=budget; brand jadi biru; tiap warna + teks/panah | semua |
| UX-02 | Form → langkah + progres | form **>7 field** → stepper ≤3 langkah (setup L1, buat tujuan L5); form ≤5 field (quick-add L6a) satu layar (D-18) | L1, L5, L6a |
| UX-03 | Cari + scroll | semua daftar punya kolom cari di atas + tetap bisa digulir (daftar budget memang menggulir, bukan dipadatkan) | L3, L4, L8, L9, L11c |
| UX-04 | Input mask | nominal auto `45.800`, tanggal pemilih, simpan diblokir bila kosong/nol atau melanggar aturan (budget < alokasi; kategori bentrok; total OCR kosong) | L4, L6, L8a, L8b, L11b |
| UX-05 | Tombol jelas & actionable | kata kerja + objek: "Simpan perubahan", "Simpan transaksi", "Ubah transaksi", "Ubah kategori", "Tambah anggota", "Pakai & Simpan" | semua, L3.3, L7, L9, L11b |
| UX-06 | Spasi mengelompokkan | jarak antar-grup ≥2× jarak dalam grup | semua |
| UX-07 | Hindari super minimal | tiap layar ada judul + total/status + umpan balik | semua |
| UX-08 | Navigasi pendek | bottom nav 4; beranda→transaksi tersimpan ≤2 ketuk lewat quick-add (D-18) | L2, L6a |
| UX-09 | Hick's law | maks 7 pilihan/grup; sisanya "Lainnya" (ikon kategori: 6 + Lainnya → sheet 4) | L6, L8a, L11b |
| UX-10 | Aesthetic-usability | satu set komponen/tipografi/radius/ikon | semua |
| UX-11 | Fitts's law | target ≥48dp; aksi utama di sepertiga bawah | L2 FAB |
| UX-12 | Jakob's law | bottom nav, back sistem, pull-to-refresh | semua |
| UX-13 | Goal gradient | "Langkah 2 dari 3", "3 dari 5 draf", bar alokasi | L3, L5, L6, L7 |
| UX-14 | Von Restorff | ≤1 aksen kuat per layar (sisa dana / draf baru) | L2, L7 |
| UX-15 | Law of proximity | label menempel ke field, grup dipisah | L6, L9 |
| UX-16 | Peak-end rule | umpan balik berisi angka: "Tersimpan — sisa Rp X", "Budget disimpan — 106% dari batas" | L4, L5, L6, L8b, L11b |
| UX-17 | Miller's law | maks 5 angka/kartu utama per layar; rincian di baliknya | L2 |
| UX-18 | Law of similarity | kartu transaksi satu struktur; ikon kategori D-11 | L3 |
| UX-19 | Cockpit | 5 info + 1 CTA tanpa scroll; 3 ketuk ke detail | L2 |

---

## 7. Aksesibilitas
- Nominal `Rp 1.250.000`; tanggal `26 Nov 2026 14:00` (24 jam).
- Tipe transaksi = panah + label, tidak bergantung warna (UX-01). Budget = teks persen + warna.
- Kontras ≥4.5:1 (body), ≥3:1 (ikon/teks besar); target sentuh ≥48dp; label screen reader eksplisit.

---

## 8. Keputusan PM & Open Questions
**Diterapkan:** D-11 (6 poin), D-13 (tujuan produk), D-15 (alokasi≠budget≠tujuan), D-16 (drill-down 3 ketuk), D-17 (4 keranjang rekap), D-14 (19 prinsip kontrak), D-18 (quick-add vs stepper), D-19 (dasar alokasi = pemasukan bulan berjalan), D-20 (anggota boleh setor tujuan).
**D-45 & D-46 (ditegakkan di v20):** baris legal **nonaktif + `Halaman belum terbit`** selama URL kosong (tanpa alamat contoh, tanpa layar in-app); hapus akun memakai **dialog 3 akibat**, mengetik hanya untuk nama keluarga di L12c. Ingat: pengaman ketik itu **bukan** kontrol keamanan server — satu-satunya validasi server adalah `confirmName`.

**F12 / D-33 (v16) — hapus sungguhan:** tidak ada `is_deleted`; `members` dihapus, `transactions.member_email` → `deleted:<memberId>` (transaksi **tetap**), audit dibersihkan, pemetaan email dicabut. Karena itu layar **tidak boleh** menjanjikan pemulihan, dan **tidak boleh** menulis "transaksi ikut terhapus". Aplikasi juga tidak menampilkan tombol hapus akun untuk status `invited`. Konfirmasi ketik (`HAPUS`, nama keluarga) adalah **pengaman klien**; validasi nama keluarga yang mengikat ada di server (`VALIDATION`).

**Aturan hak akses (v15, dari kontrak `docs/API.md` §F1):** aplikasi **tidak pernah** mengirim `role`/`familyId` sebagai penentu hak — server membaca role & status dari Sheet tiap request. Karena itu **tidak ada pemilih role** di L1a/L1b/L1c; mengubah role hanya lewat L9 (`member.setRole`, admin). Anggota yang dicabut langsung ditolak (`FORBIDDEN`) walau token masih cache server.

**D-28 (v12):** semua kontrol yang bisa diketuk wajib ≥48dp di **keempat state** (normal/kosong/loading/error). Banner bukti mengukur per state; angka "0 elemen <48dp" hanya sah bila disebut state-nya.

**D-31 (v12, nomor diperbaiki di v13):** **warna status tujuan dana = netral + kalimat.** Chip "on-track"/"kurang Rp X" di L5 & ringkasan beranda memakai `secondaryContainer`/`onSurfaceVariant`, ikon centang hanya untuk *tercapai*; bar progres tujuan netral. Amber/merah tetap khusus ambang budget (L8/L8b). Catatan: mockup v12 sempat menulis ini sebagai "D-29" — nomor itu sekarang milik gate OCR, jadi rujukannya diganti (v13).

**D-29 (v12, diperbaiki v13–v14):** **gate field OCR <85%.** `Pakai & Simpan` nonaktif **hanya bila** ada field bertag `periksa`; kalau semua field ≥85% tombol aktif sejak render. Angka sisa punya **satu sumber** (dihitung dari data) dan dipakai semua tampilan; setelah dikonfirmasi semua teks berubah dan tidak ada sisa `61%`.

**D-34 (v13):** **budget hanya untuk kategori keluar.** Gaji (masuk) tidak punya field batas, tidak muncul di daftar budget L8, dan tidak memakai panah `▲`. Alasan di layar: "Budget hanya untuk kategori keluar (D-34) — budget mengukur konsumsi, bukan pemasukan." Ini juga alasan sah mengapa L8 tidak wajib punya `▲`.

**D-30 (v12):** state error hanya mengganti bagian yang gagal. Di L8b: bulan, `▼ Terpakai`, `Alokasi kategori`, dan `Salin dari bulan lalu` tetap tampil; hanya field limit yang ditandai error.

**D-24 (v11):** backend tidak mengirim email undangan — L9 memakai `Tambah anggota` + snackbar `Anggota ditambahkan — minta mereka login dengan email ini` + baris `Tertunda`. Lihat §L9.

**Konflik yang masih berdiri (bukan tugas desain):**
- **F5 akurasi OCR ≥85%** = metrik ML Kit + QA pada data uji nota, bukan angka desain. UI hanya menandai field `<85%` dengan tag amber "periksa" dan memaksa total terisi.
- **F7 indikator amber/merah** diuji QA dari state data (budget 80%/100%), bukan dari tampilan contoh.

**Tidak ada pertanyaan terbuka dari sisi UI:**
- **Q-05 → D-19:** dasar "belum dialokasikan" = pemasukan bulan berjalan; tanpa pemasukan → simpan sebagai "rencana" + label.
- **Q-06 → D-20:** setoran tujuan = `goal_deposit` (saldo kas turun, dana tujuan naik); anggota boleh setor, admin yang kelola tujuan.
- **Q-07 → di luar UI:** performa cari 200 transaksi <1 detik = Flutter Dev (data uji) + QA (ukur); UI memastikan virtualized list + search + filter.

**Keputusan desain UI Designer (bukan scope PM, sudah disetujui):**
1. Brand teal-hijau → **biru** (hijau murni untuk "masuk", UX-01).
2. Bottom nav 4 tujuan: **Beranda / Transaksi / Alokasi / Tujuan** (UX-08).
3. "Tujuan ringkas" di cockpit = satu kartu status supaya angka utama tetap ≤5 (UX-17).

---

## 9. Audit cakupan F7 & F5 (v11)

### F7 — Kategori & budget bulanan
| Layar | v10 | v11 | Status |
|---|---|---|---|
| **L8** Kategori & Budget (daftar) | ada, tanpa monthchip & baris tidak bisa diketuk | `[DIUBAH v13]` **10 kategori lengkap + 17 panah**, Gaji tanpa budget/panah (D-34), monthchip, baris → form, indikator bar + persen + panah, role anak inert beralasan, state kosong/loading/error | **siap** |
| **L8a** Form Kategori | belum ada | `[BARU]` tambah/ubah: nama, tipe `Keluar/Masuk`, ikon 6+Lainnya, switch `Aktif`, pratinjau, validasi nama bentrok | **siap** |
| **L8b** Atur Budget bulanan | belum ada | `[BARU]` bulan, terpakai vs alokasi, limit, pratinjau indikator, validasi `budget ≥ alokasi`, salin bulan lalu | **siap** |

AC F7 → wujud: (1) tambah/ubah/nonaktif = L8a + switch di L8; (2) 10 kategori awal = daftar L8 (Makan, Belanja Dapur, Transport, Listrik/Air/Internet, Sekolah, Kesehatan, Cicilan, Hiburan, Gaji, Lain-lain); (3) budget per kategori per `YYYY-MM` = L8b (monthchip); (4) amber 80% / merah 100% = bar + teks persen di L8/L8b (netral `<80%`); (5) anggota tidak bisa = role toggle (layar & tombol admin-only); (6) warna hanya untuk budget + selalu ada teks/panah.

### F5 — Foto nota / OCR
| Layar | v10 | v11 | Status |
|---|---|---|---|
| **L11a** Ambil Foto Nota | belum ada | `[BARU]` viewfinder + bingkai, sumber `Kamera/Galeri`, `Ambil Foto & Baca`, state izin ditolak | **siap** |
| **L11b** Periksa Hasil OCR | belum ada | `[BARU v11, +v12]` skor per field, koreksi, tag `yakin/periksa` (<85%), **`Pakai & Simpan` terkunci selama ada `periksa` (D-29)**, kategori wajib, `source = ocr` | **siap** |
| **L11c** Nota (lihat foto) | placeholder "tampilan gambar di sini" | `[DIUBAH]` foto + zoom, `receipt_url` Drive, status unggah, `Ganti Foto`, state kosong/error offline | **siap** |
| Kaitan ke transaksi | tombol `Foto Nota (OCR)` di L6b + baris `Nota` di L3.3 | tetap; sekarang punya tujuan layar yang jelas (L11a→L11c) | **siap** |

**Tidak bisa ditutup dari sisi desain (bukan gagal UI):** akurasi total nota ≥85% (metrik ML Kit + data uji QA), unggah ke Drive & pengisian `receipt_url` (Dev/backend), waktu <20 detik/transaksi (Dev+QA ukur di perangkat).

### D-24 — L9
`[DIUBAH]` tombol `Tambah anggota`, snackbar `Anggota ditambahkan — minta mereka login dengan email ini`, baris baru berstatus `Tertunda` (`belum pernah login`). Tidak ada email dikirim; tata letak lain tidak berubah.

---

## 10. Bukti ukur v21 (360×640 dan 390×780, semua state)

**Target ketuk (D-28/F11):** **566** elemen interaktif di **37 layar** × 5 state diukur pada frame **360×640** → **0 elemen <47.5px**; frame 390 juga **0**. Kontrol terpotong → **0**.

| Layar | Frame | Isi | Area | Tanpa scroll terlihat |
|---|---|---|---|---|
| L16 Dashboard (Bulan × Anggota) | 390×780 | 665 | 633 | 4 keranjang + periode + grafik + chip `Lihat per` + **4/4 baris grup** |
| L16 Dashboard | **360×640** | 665 | **493** | **2/4 baris grup** (2 sisa geser 172px) |
| L17 Level drill | 390 | 705 | 692 | breadcrumb + ringkasan + chip filter + urut + 4 baris |
| L17 Level drill | **360** | 787 | **552** | **2 baris transaksi** + breadcrumb sticky |
| L20 Hasil global | 390 | 402 | 692 | asal + chip + 2 kelompok |
| L20 Hasil global — 0 hasil | 390 | 322 | 692 | kata + 2 aksi |
| L2 Beranda (kolom cari) | 390 / 360 | 551 | 633 / 493 | utuh di 390 |

**Syarat D-62 yang diminta QA, terukur di 360dp:**
| Yang diukur | Hasil |
|---|---|
| Segmented periode 4 label **utuh** (Tahun/Bulan/Minggu/Hari) | tiap segmen **79×48px**, `scrollWidth = clientWidth` (tidak terpotong), label penuh — **tidak** disingkat |
| Breadcrumb tahun penuh, tanpa item "Daftar" | `2026 › Nov › Mgg 4 › 28 Nov`, **sticky**, lebar isi 344px di 390 dan **314px di 360** (muat satu baris; aturan `…` untuk item terlama belum terpakai) |
| Back dari L20 | kembali ke `scr-transaksi` dengan kata & filter utuh (diuji: `openGlobal('transaksi',…)` → `gback()` → layar aktif `scr-transaksi`) |
| L20 >1 kelompok | `makan` → `Transaksi 1` + `Kategori 1`, chip 1 kata |
| L20 AND 2 kata | `makan, raka` → 2 chip, **1 kelompok** (`Transaksi 1`) |
| L20 0 hasil | keadaan `empty` aktif: kata + `Hapus semua kata` + `Kembali ke Transaksi · Nov 2026` |
| Periode Hari | tanpa grafik jam: **alur 4 keranjang** (Masuk → Terpakai → Disisihkan → Sisa) |

**D-64 (tanpa chip) — penghematan terukur di 360×640:**
| Tempat | Sebelum | Sesudah | Hemat |
|---|---|---|---|
| L16 `Lihat per` | 5 chip (2 baris di 360) | `<select>` 1 baris, 255×48 | **−48px** |
| L17 filter aktif | 2 chip + tombol Reset | 1 baris `Filter · 2 aktif · Kategori Makan, Anggota Raka` + `Filter · 2` | **−0px** (tetap 1 baris, chip hilang) |
| L17/beranda kolom cari | 111px (chip per kata) | 63px (teks + `2 kata · 1 hasil` + `Hapus semua`) | **−48px** |
| Transaksi filter aktif | 2 baris chip + Reset (96px) | 1 baris ringkasan + tombol (48px) | **−48px** |
| L16 total isi 360 | 665px | **619px** | **−46px**; baris grup terlihat **2/4** (tidak bertambah karena 4 baris grup + catatan) |
| Beranda 2 kata | 111px | **63px** | −48px = **1 baris transaksi** ekstra |

**Demonstrabilitas (diuji klik di browser):**
| Butir | Bukti |
|---|---|
| 4 periode + grafiknya | klik `Tahun/Bulan/Minggu/Hari` → label berubah (2026 · 412 / November 2026 · 32 / Mgg 4 · 9 / Jumat 28 Nov · 3) dan grafik **12 / 4 / 7 kolom**, Hari = alur arus kas |
| 5 dimensi | `Anggota/Kategori/Pemasukan/Pengeluaran/Arus kas` menghasilkan 4 baris grup (Arus kas = 4 langkah) |
| Drill utuh | `Beranda → chip periode → L16 → baris grup → L17 (minggu) → L17 (hari) → baris transaksi → detail`; breadcrumb `2026 › Nov 2026 › Mgg 4 · 24–30 Nov › 28 Nov 2026`; back mengembalikan level + filter + posisi gulir |
| Edit & hapus | dari daftar (`⋯` → Aksi → Edit/Hapus) dan dari detail; dialog → `doDelete()` → snackbar `Urungkan` 5 detik → baris kembali (4 baris lagi). Role Anak: tombol Hapus **0 terlihat** |
| Dua nomor | daftar `NYT-261126-003 · ref TRX-8891` / `NYT-261125-011 · tanpa no. referensi`; detail: baris No. transaksi + tombol salin, lalu No. referensi |
| Cari per layar | 8 layar punya kolom cari; `makan, raka` → **2 chip**, `0 hasil` → `Hapus semua kata` + `Cari di semua` → L20 (label `dari: Transaksi · Nov 2026`) → kembali membawa kata yang sama |
| Tanpa layar yatim | audit: **0** layar tanpa tautan masuk; FAB kini 84px dari dasar → tidak menutupi nav/kolom cari |
| **Mode HP penuh + Demo** | tombol `Lihat di HP` (fullscreen 100vw/100dvh) dan `Demo`: **16 langkah @1,2 detik, selesai 21,8 detik**, 0 langkah buntu, berakhir di beranda dengan kata `makan, raka` utuh dan 4 baris transaksi kembali; langkah 3 diubah memakai `.dimselect` + `change` |

**Belum tertutup:** Q-07 di perangkat (pindah periode <1 detik, tahun 12 bulan <2 detik), migrasi nomor transaksi baris lama (D-32), pola notifikasi 11 aplikasi, akurasi OCR ≥85%, URL legal (baris nonaktif sampai terbit).

---

## 11. Keputusan PM atas pertanyaan v21 (D-62) — tidak ada pertanyaan terbuka

1. **Dua layar:** beranda tetap **L2 cockpit bulan** (5 info tanpa scroll), **L16** dibuka **1 ketuk** lewat chip periode (`Nov 2026 ▾`) dan kembali mengembalikan keadaan beranda apa adanya. → diterapkan: chip periode beranda kini tombol (`role=button`, `aria-label`).
2. **Segmented 4** dipakai; wajib label utuh & ≥48dp di 360dp → **terbukti 79×48px, tanpa pemotongan**; singkatan `Th/Bl/Mg/Hr` tidak dipakai.
3. **Breadcrumb tahun penuh** `2026 › Nov › Mgg 4 › 28 Nov`, **tanpa item "Daftar"**; bila kelak melebihi satu baris, item terlama boleh `…` (belum aktif — sekarang muat).
4. **Periode Hari tanpa grafik jam**; level hari = 4 keranjang + alur arus kas + daftar transaksi.
5. **`Cari di semua` → L20** layar sendiri; kembali ke layar asal dengan kata & filter utuh.
6. Format nomor `NYT-261126-003` disetujui.
