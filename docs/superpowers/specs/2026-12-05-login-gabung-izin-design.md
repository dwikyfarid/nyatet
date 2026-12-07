# Desain: login, gabung keluarga, dan izin notifikasi

Tanggal: 5 Des 2026 · Diputuskan oleh Dwiky di thread brainstorming.

## Maksud
Menutup lubang sebelum rilis: cara masuk aplikasi, cara banyak anggota memakai satu buku keluarga, dan cara aplikasi meminta izin baca notifikasi. Tutorial dirancang di thread terpisah ("Rancang tutorial cara pakai Nyatet").

## Keputusan Dwiky
1. Google Sheet tadinya hanya tempat simpan; keluarga tidak membukanya, semua dibaca lewat aplikasi.
2. **Backend pindah ke Supabase** (akun gratis milik Dwiky, satu database untuk semua keluarga). Menggantikan Google Sheet + Apps Script (FS-02, D-39 dan U10 jadi usang).
3. Undangan = **kode yang dibagikan lewat tombol Bagikan Android** ke chat apa pun di HP. Tanpa tautan khusus. Membalik D-75 ("tanpa kode undangan") dan D-24 (undangan via email).
4. Usulan login/gabung di bawah disetujui ("ya saya setuju").

## Pendekatan yang ditimbang
- **A. App langsung ke Sheet** (izin Sheets sensitif, verifikasi Google gratis, kode undangan berisi ID Sheet). Data di Drive keluarga; aturan peran hanya dijaga app.
- **B. Apps Script pusat.** Pakai ulang backend lama, tapi tetap butuh izin sensitif + server.
- **C. `drive.file`.** Gugur: anggota tidak bisa membuka Sheet admin tanpa Drive Picker, yang tidak ada di Android.
- **Supabase (dipilih).** Paling sederhana: login Google tanpa izin tambahan, aturan peran dijaga server (RLS), gratis untuk ±100 keluarga (taksiran 50–100 MB/tahun, batas 500 MB, 50 rb MAU). Gantinya: data ada di server Dwiky, bukan di Drive keluarga.

## Login & gabung keluarga
- Masuk dengan Google (email + profil saja) → Supabase Auth.
- Login pertama: **Buat buku keluarga baru** (jadi Admin) atau **Gabung dengan kode** (jadi Anggota).
- Kode: 6 huruf, berlaku 7 hari, sekali pakai; admin membuat dan membagikan lewat share sheet.
- Satu akun = satu keluarga; pindah harus keluar dulu.
- Aturan peran (anak tidak bisa hapus, edit milik sendiri ≤7 hari, dashboard anak hanya miliknya) ditegakkan di Supabase RLS.
- Offline-first tetap: drift lokal → sync ke Supabase saat online.
- Foto nota tetap di HP; yang dikirim hanya hasil baca (jatah storage gratis 1 GB).

## Izin baca notifikasi
- Layar penjelasan (prominent disclosure, wajib Play) sekali setelah buat/gabung keluarga: apa yang dibaca (nominal, arah, waktu), teks tidak disimpan, pilih aplikasi bank yang dipakai, tombol **Buka Pengaturan** + **Catat manual saja** (dengan peringatan lunak, lihat alur tol).
- Akses notifikasi dinyalakan manual di Pengaturan Android; app cek status saat kembali.
- Build sideload Android 13+: panduan "setelan terbatas" (Info aplikasi → ⋮ → Izinkan setelan terbatas).
- Kamera untuk OCR diminta saat pertama memotret nota.

## Alur "tol" (permintaan Dwiky, 5 Des)
Satu pintu masuk, satu pintu keluar, berurutan:
`Masuk Google → Buat/Gabung keluarga → Izin notifikasi → Tutorial → Siap pakai`.
- Saat app dibuka, pengguna diarahkan ke langkah pertama yang belum selesai.
- Saat mencoba catat transaksi (tombol Catat, foto nota, simpan draf) dan ada langkah yang terlewat, app menjelaskan langkah itu dan menuntun ke sana; setelah selesai, kembali ke Catat.
- **Semua langkah wajib** (keputusan Dwiky 5 Des, "tol penuh"), tanpa tombol "Nanti saja".
- **Pengecualian izin notifikasi** (Dwiky 5 Des): boleh ditolak lewat `Catat manual saja`, tapi muncul peringatan lunak bahwa tujuan Nyatet adalah catat otomatis dan tanpa izin aplikasi tidak berjalan maksimal, jadi semua harus dicatat manual. Setelah itu Beranda menampilkan banner `Catat otomatis mati · Aktifkan`.
- Izin dicabut setelahnya → gerbang mundur ke langkah izin sekali.

## Non-goal
Data di Drive keluarga; kirim email undangan; satu akun di banyak keluarga.

## Untuk builder
Skema tabel Supabase, RLS, format kode, migrasi sync_transport dari Apps Script ke Supabase, dan nasib kode `feature/f1-login`.
