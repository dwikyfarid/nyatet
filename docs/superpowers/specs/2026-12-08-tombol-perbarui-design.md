# Desain: versi + tombol Perbarui di Beranda

Tanggal: 8 Des 2026 · Status: menunggu persetujuan Dwiky · Ukuran: perubahan kecil

## Tujuan & alasan
Dwiky (7 Des) minta: versi app terlihat di halaman awal, app cek apakah ada versi terbaru,
**satu tombol** yang mengunduh lalu memasang update, info "apa yang baru", dan pengguna
**tidak ter-logout** setelah update berhasil.

Non-goal: build `play` (update diurus Play Store, REL-04 tetap tanpa cek GitHub).
Anti-goal: popup yang mengganggu. Dwiky (8 Des): "cukup tombol perbarui", jadi popup otomatis harian dihapus.

## Yang sudah ada (main a620dc5)
- `lib/update/*`: cek GitHub Release terbaru, unduh APK, cek ukuran, panggil installer Android (FileProvider + `REQUEST_INSTALL_PACKAGES`).
- Dialog `update_dialog.dart` dengan "Nanti / Unduh & pasang", dipanggil otomatis 1×/24 jam dari `main.dart` dan dari Pengaturan.
- Bug: `trimReleaseNotes` mengambil 3 baris pertama body rilis, yaitu judul `## Nyatet …` dan `### Ditambahkan`, bukan isinya. Isi CHANGELOG juga teknis (U5, D-xx).

## Pendekatan
1. **(dipilih) Baris versi di Beranda yang berubah jadi tombol** + sheet update. Satu tempat, tanpa popup, sesuai prinsip UI v2 (warna hanya untuk peringatan).
2. Badge titik di ikon ⚙ → update di Pengaturan. Ditolak: Dwiky minta versi terlihat di halaman awal.
3. Popup otomatis tetap ada + tombol. Ditolak oleh Dwiky (8 Des).

## Desain
**Beranda (hanya build sideload):** baris kecil di paling bawah.
```
                Versi 0.4.0                      ← tidak ada update / belum dicek
   [ ⬆ Versi 0.4.1 tersedia · Perbarui ]         ← ada update (FilledButton.tonal)
```
- Cek berjalan diam-diam saat Beranda dibuka (maks 1×/6 jam, online saja). Gagal cek = tetap tampil "Versi X" tanpa pesan error.
- Pengaturan tetap punya "Cek update" manual (yang sudah ada).

**Sheet update (bottom sheet, dibuka dari tombol):**
```
 Versi 0.4.1 · 18 MB
 Yang baru
 • Bisa bagi uang ke kantong
 • Tombol perbarui di Beranda
 [        Unduh & pasang        ]   → progres "Mengunduh 42%" → layar Pasang Android
```
- Satu tombol saja. Tutup sheet = batal. Tidak ada "Nanti", tidak ada snooze.
- Gagal unduh/ukuran tidak cocok → pesan singkat + tombol yang sama untuk coba lagi. Berkas dihapus.
- Izin "pasang dari sumber ini" belum diberikan → arahkan ke setelan Android (alur yang sudah ada di `apk_bridge`).

**Catatan "Yang baru":**
- CHANGELOG setiap versi dapat bagian baru `### Untuk pengguna` (bahasa awam, maks 5 butir). Bagian teknis tetap ada.
- Workflow rilis menaruh bagian itu di body rilis di antara penanda `<!-- pengguna -->` … `<!-- /pengguna -->`.
- App hanya membaca butir di antara penanda. Tidak ada penanda (rilis lama) → sheet tanpa daftar "Yang baru", tanpa judul mentah.
- Gate CI: rilis gagal jika versi baru tidak punya `### Untuk pengguna`.

**Tetap login setelah update:**
- Update dipasang di atas versi lama dengan sertifikat yang sama (sudah dijaga workflow rilis), jadi data app tidak dihapus Android.
- Status login/keluarga/tutorial ada di SharedPreferences (`onb.*`, `onboarding_store.dart`), sesi Neon nanti juga di penyimpanan app. Aturan: **tidak ada kode yang menghapus data sesi saat `versionCode` naik**; migrasi drift harus menjaga data.
- Tes: simulasi "versi lama simpan sesi → app dibuka dengan versionCode baru → gerbang login tidak muncul".
- Uji manual di HP (UJI.md): pasang v lama → login → Perbarui → app terbuka tetap masuk.

## Batasan yang tidak bisa dihindari
Android selalu menampilkan layar konfirmasi "Pasang?" untuk app di luar Play, dan izin
"dari sumber ini" pada update pertama. Jadi alurnya 1 ketuk di app + 1 ketuk di Android.

## Diserahkan ke pembuat
Letak persis baris versi (di bawah daftar, di atas FAB), teks progres, ikon. Menulis `### Untuk pengguna` untuk v0.4.0 (rilis berikutnya).
