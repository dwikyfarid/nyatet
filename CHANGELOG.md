# Changelog

Format mengikuti [Keep a Changelog](https://keepachangelog.com/id/1.1.0/).
Versi mengikuti `x.y.z+build` di `pubspec.yaml`, dengan `build` = versionCode Android.
Bagian teratas berkas ini dipakai otomatis sebagai catatan rilis GitHub.

## v0.5.3+13 — 2026-12-25

### Untuk pengguna
- **Baca nota tidak lagi menutup aplikasi.** Sebelumnya Nyatet mati saat membaca foto nota, baik dari kamera maupun galeri.

### Catatan teknis
- Aturan R8 mempertahankan kelas `ai.onnxruntime.*` yang dicari kode native lewat JNI. CI kini memeriksanya di APK rilis.
- versionName `0.5.3`, versionCode `13`. Tetap `ONBOARDING=true`.

## v0.5.2+12 — 2026-12-25

### Untuk pengguna
- **Masuk dengan Google sudah diperbaiki.** Pesan "Gagal masuk (server 200)" terjadi karena cara masuk yang lama tidak diterima server.
- Tombol Masuk kini membuka halaman Google di browser, lalu kembali sendiri ke Nyatet. Kalau tidak kembali, ketuk "Buka Nyatet" di halaman itu.

### Catatan teknis
- Login HP memakai alur redirect Neon Auth lewat `site/masuk.html` dan skema `com.nyatet.nyatet://masuk`. `google_sign_in` dihapus.
- versionName `0.5.2`, versionCode `12`. Tetap `ONBOARDING=true`.

## v0.5.1+11 — 2026-12-25

### Untuk pengguna
- **Bisa dipasang lagi.** Versi 0.5.0 diblokir Google Play Protect karena bisa membaca notifikasi. Bagian itu dilepas dari APK yang diunduh langsung.
- Catat otomatis dari notifikasi belum tersedia di versi ini, jadi ajakan menyalakannya disembunyikan.
- Semua tampilan baru dari 0.5.0 ikut di versi ini: Tetes, Jatah hari ini, catat cepat, bentuk gelas, Kamus Tetes, dan dompet Pribadi.

### Catatan teknis
- Layanan `NotificationCaptureService` kini hanya dideklarasikan di flavor `play`.
- versionName `0.5.1`, versionCode `11`. Tetap `ONBOARDING=true`.

## v0.5.0+10 — 2026-12-25

### Untuk pengguna
- **Beranda baru bersama Tetes.** Maskot Tetes mengapung di air "Jatah hari ini", bereaksi saat kamu mencatat, dan cemas saat jatah menipis.
- **Jatah hari ini:** isi gelas harian dibagi sisa hari bulan ini. Ketuk angkanya untuk melihat hitungannya.
- Tiap gelas punya bentuk, warna, dan wajah sendiri sesuai keperluannya.
- Hitungan hari mencatat berturut-turut, dan tombol Catat di tengah menu dari semua tab.
- **Catat baru:** gelas digeser dengan yang paling sering dipakai di depan, tahan tombol untuk menyimpan, lalu "Batal" bila salah.
- **Transaksi baru:** total bulan ini per tab, ketuk angkanya untuk melihat asalnya per gelas. Detail, filter, dan alasan hapus ikut bergaya Tetes.
- **Laporan baru:** berapa persen uang masuk yang sudah keluar, gelas 4 bulan terakhir, dan keluar per gelas. Setiap angka bisa diketuk.
- **Rincian per periode baru:** grafik batang keluar, pilihan Anggota, Gelas, atau Masuk, dan urutan yang kini ada di dalam Filter.
- **Wishlist baru:** persen, sisa, dan hitung mundur tiap impian, tombol tahan untuk menimba, serta form satu halaman yang saling menghitung nominal dan bulan selesai.
- **Atur gelas baru:** jatah tiap gelas diubah dengan tombol kurang dan tambah atau diketik, lalu disimpan sekaligus.
- **Bentuk gelas bisa dipilih:** 18 bentuk (termasuk OVO, DANA, GoPay, Mandiri, dan BCA) dan 10 warna. Gelas dompet dan bank hanya bentuk, tanpa saldo sendiri.
- **Isi satu gelas:** sisa, rata-rata per hari, dan perkiraan kapan habis.
- **Kamus Tetes:** arti masuk, keluar, dan pindah dengan contoh yang bergerak, ditambah 10 istilah lain. Tiap istilah punya tombol ke layarnya. Buka dari Pengaturan atau tanda tanya di Transaksi, Laporan, Wishlist, dan Atur gelas.
- **Tebak-tebakan:** delapan soal untuk membedakan uang masuk, uang keluar, dan pindah dana.
- **Pilih gelasmu:** saat membuat keluarga, bentuk dan warna gelas pertama langsung bisa dipilih.
- Masuk, undang anggota, Pengaturan, Bagi uang, draf notifikasi, Cari, alasan hapus, dan pindai nota ikut bergaya Tetes.
- **Catat dari notifikasi:** notifikasi myBCA, Livin' by Mandiri, dan GoPay menjadi draf di Beranda, tinggal ditahan untuk mencatat. Nyalakan lewat Pengaturan. Di Android 13 ke atas, izinkan dulu "setelan terbatas" di Info aplikasi.
- **Dompet Pribadi:** uang pribadi terpisah dari Keluarga dan hanya terlihat oleh pemiliknya, dengan pilihan warna sendiri.
- Misi bulanan, bintang gelas, dan level keluarga di Beranda.
- "Transfer" kini disebut "Pindah".

### Diperbaiki
- Tuang di dompet Pribadi tidak lagi ikut tampil di riwayat tuang Keluarga.
- Uang yang ditimba lewat gelas kini ikut terhitung di angka "Ditimba"; sebelumnya tampil 0.

### Catatan teknis
- versionName `0.5.0`, versionCode `10`. Tetap `ONBOARDING=true`.
- Database HP naik ke skema 9; data lama ikut terbawa.
- Pembacaan notifikasi GoPay keluar masih perkiraan, belum dicocokkan dengan contoh nyata.

## v0.4.3+9 — 2026-12-09

### Diperbaiki
- **Login Google ditolak server (#38).** App kini mengirim header Origin yang diwajibkan Neon Auth.
- Pesan gagal login menyertakan kode galat server.

### Catatan teknis
- versionName `0.4.3`, versionCode `9`. Tetap `ONBOARDING=true`.

## v0.4.2+8 — 2026-12-09

### Untuk pengguna
- Login Google kini terbuka untuk semua akun Google (tidak perlu didaftarkan).
- Jika gagal masuk, pesan menampilkan kode penyebab supaya mudah dilacak.

### Diperbaiki
- **Pesan gagal login (#36)** menyertakan kode Google/status server/tipe galat.

### Catatan teknis
- versionName `0.4.2`, versionCode `8`. Tetap `ONBOARDING=true`.

## v0.4.1+7 — 2026-12-08

### Untuk pengguna
- Masuk dengan akun Google, lalu buat keluarga baru atau gabung ke keluarga yang sudah ada.

### Ditambahkan
- **Onboarding tahap 2 (#33).** Login Google + buat/gabung/undang keluarga, tersambung ke backend Neon.

### Catatan teknis
- versionName `0.4.1`, versionCode `7`.
- Build rilis kini membaca `release-defines.json` (`--dart-define-from-file`); rilis ini memakai `ONBOARDING=true`, jadi gerbang login aktif.
- Login Google masih mode Testing di Google Cloud: hanya akun penguji yang bisa masuk.

## v0.4.0+6 — 2026-12-08

### Ditambahkan
- **Gerbang onboarding (tahap 0).** Alur login → keluarga → izin → tutorial sebelum masuk aplikasi.
- **Kantong.** Setup tujuan & alokasi wajib sebelum mencatat, model 3 layer (Total kas → kantong → transaksi), pemasukan masuk "Belum dibagi", bagi ke kantong (admin), sisa terbawa antarbulan. Setor dihapus.
- **Hapus dengan alasan** dan **riwayat edit** transaksi (coretan).
- **Backend Neon** menggantikan Supabase (skema, RLS, kantong).
- **Situs:** beranda, kebijakan privasi, dan halaman hapus data (GitHub Pages).

### Catatan teknis
- versionName `0.4.0`, versionCode `6`.

## v0.3.0+5 — 2026-12-03

### Ditambahkan
- **U5 — Transaksi v2.** Satu baris ringkasan filter + `Filter · N`, ringkasan ▲/▼, grup per hari dengan header lengket dan total harian, cari ⌕ (koma = AND).
- **U6 — Alokasi v2.** Pilih bulan, bar bertumpuk Alokasi/Tujuan/Belum, `Salin dari bulan lalu`, urut rasio terpakai, tag ≥80%, Sisa/Lewat. Alokasi tidak boleh melebihi pemasukan (kecuali pemasukan belum tercatat → "Rencana"); menurunkan alokasi selalu boleh.
- **U7 — Tujuan v2.** Kartu Terkumpul, tenggat, `Kurang · perlu Rp/bln`, `◆ Setor`, `✓ tercapai`, detail tujuan dengan riwayat setoran.
- **U8 — Dashboard + Level drill.** Ikon 📊 di Beranda, tampilan Tahun/Bulan/Minggu/Hari, grafik balance (masuk ↑, keluar ↓, saldo), Lihat per, telusur sampai transaksi.
- **Pengaturan:** saklar "Tampilkan Alokasi untuk anak" (admin saja, bawaan nonaktif).

### Diperbaiki
- 12 bug hasil audit UI per tombol (daftar ikut bulan, nama kategori di filter, sheet Sisa kas, pembulatan tile, kategori per jenis di Catat, Setor di tujuan tercapai, tombol uji di rilis, overflow).
- "Belum dialokasikan" = masuk − alokasi − disisihkan.

### Catatan teknis
- versionName `0.3.0`, versionCode `5`. Harness uji layar 360×760 (skala teks 1.0/1.3, overflow = gagal); 299 tes.

## v0.2.0+4 — 2026-12-03

### Ditambahkan
- **F5 — foto nota + OCR on-device.** PP-OCR dengan cadangan ML Kit, offline. Nominal diambil dari baris TOTAL (bukan TUNAI/KEMBALI), tanggal dan merchant terbaca otomatis, kategori ditebak dari riwayat merchant.
- **U4 — alur foto nota (UI v2).** Chip "Foto nota" di Catat (Kamera/Galeri), layar "Hasil baca nota" dengan field amber bila tidak terbaca, tombol "Isi manual", thumbnail nota di detail transaksi (ketuk = layar penuh).
- **U1–U3 — tampilan baru (UI v2).** Fondasi token dan state, cockpit Beranda dengan daftar dan detail transaksi, layar Catat baru dengan keypad dan FAB.
- **F18 — nomor transaksi** `NYT-YYMMDD-NNN`.
- **F15 — cari global** + filter per layar + urutan.
- **F14 — nomor referensi** transaksi (`ref_no`).

### Catatan teknis
- versionName `0.2.0`, versionCode `4`.

## v0.1.0+3 — 2026-11-28

### Diperbaiki
- **D-47 / D-51 — alat uji tidak dirender di build rilis.** "Menu pengujian" (ganti sesi jadi admin tanpa login, muat 200 transaksi uji) digerbang `!kReleaseMode`; `--dart-define=DEV_TOOLS` tidak bisa mengaktifkannya. Bukti artefak: `libapp.so` identik untuk `DEV_TOOLS=true` dan `false` pada kedua flavor; QA mengonfirmasi 0 elemen menu uji di perangkat.
- **D-48 / F7 — layar alokasi** menampilkan terpakai, persen, dan bar.

### Ditambahkan
- **D-45 — tautan legal satu perilaku.** Selama URL belum terbit, barisnya nonaktif dengan alasan yang terlihat; browser hanya dibuka setelah URL diisi. Tidak memakai flag build.
- **D-53 — cek pembaruan.** Pemeriksaan otomatis paling sering sekali per 24 jam; cek manual dari layar Pengaturan tidak menunggu jeda itu.
- Dua flavor build: `sideload` (cek pembaruan lewat GitHub Releases) dan `play` (tanpa cek pembaruan, untuk Play Store).

### Catatan teknis
- versionName tetap `0.1.0`, versionCode `3`.
- Upgrade dari versionCode 1/2 ke 3 tanpa uninstall sudah diuji (migrasi skema, angka tetap sama).
- Pemasang `v0.1.0` dan `v0.1.0+2` silakan perbarui ke versi ini; keduanya ditarik (pre-release sebelum perbaikan migrasi, dan `+2` masih memuat Menu pengujian).

## v0.1.0+2 — belum dirilis

Menunggu PR #2 lulus QA.

### Diperbaiki
- Migrasi basis data v2/v3 → v4 tidak lagi crash (D-32, D-34, D-36); `updated_at` dijamin terisi setelah migrasi.
- Panah budget selalu turun dan bahaya disampaikan lewat teks, bukan warna saja (D-11).
- Tombol Catat di beranda, setoran ke tujuan (D-23), serta alasan aksi yang ditolak ditampilkan.
- Angka beranda tidak lagi basi setelah transaksi disimpan.

### Ditambahkan
- Cek pembaruan lewat GitHub Releases untuk build sideload (REL-03/REL-04), dengan verifikasi paket dan sertifikat sebelum memasang APK.
- Dua flavor build: `sideload` (cek update aktif) dan `play` (bersih untuk Play Store).
- Tautan kebijakan privasi dan hapus data di layar Pengaturan.
- `tooling/build_all.sh` untuk membangun kedua flavor dengan entrypoint yang benar.

### Catatan teknis
- versionName tetap `0.1.0`, versionCode naik ke `2` supaya pembaruan bisa dipasang di atas build 1 tanpa uninstall.

## v0.1.0 — 2026-11-26

Rilis internal pertama (bukan rilis Play Store).

### Ditambahkan
- FS-01: fondasi offline-first — basis data lokal (drift), antrean sinkronisasi, dan kontrak API ke backend Apps Script.
- F4: antrean draf transaksi dari notifikasi bank/e-wallet, termasuk aturan duplikat lintas aplikasi satu bank (D-12).
- F6: input cepat transaksi dan daftar transaksi.
- F8: cockpit/beranda dengan ringkasan masuk, terpakai, disisihkan, dan sisa kas.
- F10: alokasi bulanan dan tujuan dana (setoran/penarikan, progres, status).

### Catatan teknis
- applicationId `com.nyatet.nyatet`, minSdk 24, versi `0.1.0+1`.
- APK rilis ditandatangani keystore rilis terpisah; artefak debug tidak pernah dipakai untuk rilis.
