# Backlog — Nyatet, Rekap Keuangan Keluarga

> Sumber tunggal keputusan produk. Diupdate oleh PM Keuangan.
> **Sumber otoritatif:** PRD "Nyatet, Rekap Keuangan Keluarga" (Nov 24, 2026) — (PDF di folder OpenBot owner, tidak di repo)
> Status: **v7** — arah produk (D-13), prinsip UX terukur (D-14), drill-down (D-16), 4 keranjang angka (D-17), quick-add (D-18), role setoran tujuan (D-20/D-23), urutan kerja (D-21), kontrak app↔backend (D-22), undangan tanpa email (D-24), warna status tujuan (D-31). UI-SPEC v12 (19 layar), target ketuk per state (D-28), gate OCR (D-29), konteks saat error (D-30). **v7 menambah jalur distribusi GitHub: repo publik, otomasi naik versi, fitur update di aplikasi (REL-01…REL-05, D-25/D-26/D-27).** **v8 menambah F14 nomor referensi transaksi (D-49) dan F15 pencarian global + filter per layar + urutan (D-50) — keduanya dijadwalkan pasca-rilis `v0.1.0+2`, tidak menahan rilis.** **v9 (28 Nov) menambah F16 dashboard helicopter view tahun/bulan/minggu/hari + drill sampai transaksi (D-58), F17 kolom cari di setiap halaman dengan multi-kata dipisah koma (D-59), F18 nomor transaksi yang selalu ada di samping nomor referensi bank (D-60). Ketiganya pasca-`v0.1.0+3` dan tidak menahan unggah Play.**

## Status Proyek (28 Nov 2026, 04:30 WIB)
> **v10 (28 Nov, 18:10) — UI v2 menggantikan tata letak lama untuk 11 layar (D-65).** Owner menyebut UI sekarang "sangat tidak nyaman di semua halaman"; spesifikasi baru `Shared/Nyatet-Mockup-v2/SPEC-UI-v2.md` (cockpit COMPASV2) dipakai untuk Beranda, Transaksi, Catat, Alokasi, Tujuan, Detail transaksi, Hasil baca nota, Sheet asal-usul angka, Dashboard, Level drill, peta zona. Paketnya masuk backlog sebagai **F19** dengan 8 cerita kecil U1–U8, satu PR per layar (D-66/D-69). Tiga bentrokan dengan keputusan lama sudah diputuskan di **D-68** (chip/D-64 menang; grafik jam hanya bila data punya jam; amber/merah hanya untuk alokasi, tujuan tetap netral). Lima keputusan rasa v2 berstatus **sementara** di **D-67** menunggu jawaban owner. **Review desain selesai** (12 temuan, `Nyatet-Mockup-v2/REVIEW-UI-v2.md`): 9 patch teks diterima, 6 state wajib, kontras dikoreksi, dan chart Tahun memakai pengecualian ukur 48dp (**D-70**). **F18 tetap dikerjakan lebih dulu**, karena baris v2 menampilkan nomor transaksi. Tidak ada kode yang diubah oleh pencatatan ini.

**Status 28 Nov 17:05 — mockup v21 ditutup dan diuji PM di browser (bukan dari klaim desainer):** 37 layar, 219.722 B. Bukti uji langsung: `runDemo()` selesai **20 detik, 16 langkah, 0 gagal** (snackbar `Demo selesai — 16 langkah, tidak ada langkah buntu`; jalur `hp → level → detail → edit → detail → level → beranda → hasil → beranda`); periode Hari + dimensi Kategori kini `Makan 2 transaksi Rp 85.000` dan `Jumlah baris = 3 transaksi` (cacat hitungan nol hilang); `Kam 27` = `0 transaksi · Rp 0` (transaksi bernominal nol hilang); Arus kas tergambar 4 keranjang; `Lihat per` sudah `<select>` 5 opsi (D-64); `#smin-transaksi` chip per kata = **0**, tersisa baris ringkasan `makan, raka · 2 kata · 1 hasil` + `Hapus semua`; `#lv-filters` hanya berisi 2 chip pilihan urut (dalam pengecualian D-64) dan ringkasan filter pindah ke baris konteks. Dua koreksi yang sempat kularang: demo yang tadinya buntu di langkah 3 (selektor `.chip` setelah chip diganti dropdown) sudah diperbaiki desainer dan lulus di ujiku.
**Status 28 Nov 12:45 — permintaan owner baru masuk backlog sebagai F16/F17/F18 (D-58/D-59/D-60), dan spec visualnya diserahkan ke UI Designer:** dashboard harus bisa dilihat dari helicopter view (tahun → bulan → minggu → hari) lalu dibedah sampai satu transaksi, dengan edit & hapus dari jalur itu; kolom cari ada di **setiap** halaman dan menerima beberapa kata yang dipisah koma; setiap transaksi punya nomor yang bisa disebut dan dicari — nomor referensi dari nota/notifikasi bila ada, nomor buatan aplikasi bila tidak. Belum ada kode yang diubah untuk ini; `v0.1.0+3` tetap kandidat Play dan tidak tertahan.
**Status 28 Nov 04:30 — D-53 lulus di perangkat, ditutup D-57:** offline menampilkan `Tidak bisa cek update — sedang offline` + `Coba lagi`, online menjawab `Sudah versi terbaru`, manual dua kali boleh, otomatis 24 jam tidak jalan sendiri (diuji termasuk setelah `force-stop`). Satu koreksi copy: label "Terakhir dicek" → **"Terakhir dicoba"** (D-57), dikerjakan pada perubahan berikutnya. Artefak CI `b1de1333…` juga lulus smoke test 5/5.

## Riwayat Status (28 Nov 2026, 02:55 WIB)
- **Repo `dwikyfarid/nyatet` sekarang PUBLIK** (`isPrivate: false`). Konsekuensi: semua commit terlihat siapa pun dan riwayat tidak bisa ditarik kembali. Aturan baru berlaku untuk semua agen: jangan pernah commit `*.jks`/`*.keystore`/`key.properties`/`.env`/token/service-account JSON, dan jangan taruh data pribadi keluarga (email asli, nomor HP, nomor rekening, nama anak) — contoh uji pakai `@example.com`.
- **Blocker billing GitHub Actions DITUTUP dengan bukti.** Run `release` `46056517280` (main) benar-benar berjalan: langkah `Set up job`, `Checkout`, `Baca versi & cek tag terakhir`, `Java 21`, `Flutter 3.50.1`, `Siapkan keystore rilis`, `Dependensi` **sukses**, lalu `Build APK rilis (signed)` berjalan. Jadi repo publik menghapus penahan billing.
- **Blocker 4 secret `KEYSTORE_*` juga terbukti tertutup di Actions**, bukan cuma di mesin lokal: langkah `Siapkan keystore rilis` sukses memakai secret itu.
- **Pemindaian repo publik (PM):** working tree dan seluruh riwayat git **bersih** dari `*.jks`/`*.keystore`/`*.p12`/`*.pem`/`.env`/secret/key.properties; `.gitignore` memuat `*.jks`, `*.keystore`, `android/key.properties`; tidak ada email gmail/yahoo/outlook asli maupun nomor HP di berkas ter-track; `release.yml` hanya memakai `$KEYSTORE_BASE64` dari env secret (tanpa nilai literal).
- **REL-02 masuk jadwal lagi** setelah run itu sukses (tag annotated + GitHub Release); CI PR juga kembali bisa dipakai.
- **Masih menunggu owner:** unggah AAB `v0.1.0+3` ke Play Console internal testing; `CLIENT_ID` + akun admin untuk deploy backend (D-39); email kontak + publisher + hosting halaman privasi.

## Riwayat Status (28 Nov 2026, 02:45 WIB)
- **Blocker "4 secret KEYSTORE_*" DITUTUP:** Dwiky sudah mengisi keempat secret di repo `dwikyfarid/nyatet` (nama saja: `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`). Nilainya tidak pernah ditulis di chat/backlog; sandi tetap hanya di Keychain item `nyatet-upload-keystore`.
- **Blocker baru — billing GitHub Actions (pemilik: Dwiky).** Workflow tidak bisa start: run `release` `46056211699` (main) berstatus `failure` tanpa satu langkah pun berjalan; `ci` untuk PR ikut tertahan. Akibatnya tag, GitHub Release, unduhan sideload, dan check PR belum bisa dipakai — bukan karena kode.
- **Yang tidak lagi tertahan:** `v0.1.0+3` dibangun manual (tanpa Actions): AAB `e49ea07a…e9b0`, sideload `c872e7c7…00a9`, play `b509ba1e…e51d`; QA vc 3 lulus seluruh butir (D-47, P1, D-45, D-48, U4, upgrade vc 2 → vc 3, `firstInstallTime` tetap).
- **Masih tertahan karena Actions/billing:** pembuktian otomasi REL-02 (tag + Release), CI pada PR apa pun (termasuk PR #4 yang sudah `MERGEABLE` dari run lama), dan unduhan tester lewat GitHub Release.
- **Butuh keputusan owner:** (1) merge PR #4 tanpa CI hijau baru atau tunggu billing; (2) unggah AAB `v0.1.0+3` ke Play Console internal testing (belum ada akun/kredensial di mesin ini); (3) `CLIENT_ID` OAuth + akun admin untuk deploy backend (D-39); (4) email kontak + nama publisher + hosting halaman privasi.

## Riwayat Status (27 Nov 2026, 20:25 WIB)
- **`main` = `ca71ae0`, versi `0.1.0+3` (27 Nov 20:00), verifikasi PM.** Isi: D-47 (`9786ce2`) + F7/D-48 (`490a572`) + commit versi (`ca71ae0`). `flutter analyze` bersih, `flutter test` **115 lulus / 0 gagal**. Kucek sendiri `lib/config/dev_tools.dart` di `origin/main`: `kDevToolsEnabled = !kReleaseMode && bool.fromEnvironment('DEV_TOOLS', defaultValue: true)` — rilis menang atas flag. F14/F15 tidak ikut.
- **D-47 ditutup di kode, belum di artefak:** uji `D-47: release + DEV_TOOLS=true tetap menonaktifkan alat uji` membuktikan `resolveDevToolsEnabled(releaseMode: true, flag: true) == false`. Bukti sesungguhnya baru ada setelah QA memeriksa APK rilis `+3` di perangkat (0 elemen menu, 0 jalur ganti sesi). Rilis diminta membangun AAB + APK `+3` dari `ca71ae0` (ledger entri baru, tanpa tag/upload).
- **F15 (`feat/f15-search-filters`, `09be93c`) butir 1/2/3/5 selesai di kode, berinduk F14 yang belum merge.** Terbukti di unit/analyze + pembacaan kode, **belum ada widget test** panel/chip/scroll dan belum diuji QA. Tetap pasca-rilis; tidak menahan `+3`.
- **Catatan repo:** commit `c28edd2` ("aktifkan skill & plugin Claude Code") datang dari sesi Claude milik owner (PR #6), bukan dari Flutter Dev. Isinya 92 skill di `.claude/` — tidak masuk build, tidak menahan rilis, tapi menambah ukuran repo.
- **Artefak `v0.1.0+3` (dari `ca71ae0`), hash kuverifikasi PM di disk dengan `shasum -a 256`:** APK sideload `c872e7c746d8926698e6fd481005532ea6af5d04e413ded5c021c9fc4abd00a9` (61.430.070 B), AAB Play `e49ea07a3300ee2c269fdaf1f4e3bdaef92b08969548f7ff2d8da4c4be76e9b0` (60.806.423 B), vc 3, `CN=Nyatet Upload`, `bundletool validate` exit 0. Ledger entri baru; `+2` tetap ditahan. Tanpa tag/unggah; PR #4 belum merge.
- **Uji `+3` dikirim ke QA (20:20):** D-47 = 0 elemen yang bisa dijangkau (screenshot + `uiautomator dump`, dibedakan dari string mati di `libapp.so` sesuai D-51), F7 terpakai/persen/bar per kategori, regresi cockpit, cek update sideload, D-45, `install -r` dari `+2` (sekunci, harus bisa). D-23 **tidak dapat diuji**: tidak ada jalur ke sesi anggota. Hasil: menunggu.
- **Temuan PM: `main` membuka sesi admin hardcoded** (`lib/ui/providers.dart:68`, `Session('bapak@example.com', admin)`) karena F1 login belum merge. Siapa pun yang memasang APK rilis jadi admin, dan D-23 mustahil diuji. Keputusan di D-52.
- **Keputusan D-51:** setelah D-47 + D-48 masuk `main`, versi naik ke `0.1.0+3` dan Rilis membangun ulang artefak. Artefak `0.1.0+2` tetap di ledger sebagai build gugur (D-47), tidak diunggah. F14 (`ref_no`, schema v5) dan F15 (pencarian) TIDAK ikut rilis ini.
- **PR #2 di-merge squash ke `main` = `7de54d1` (27 Nov 19:07), verifikasi PM.** Versi saat merge tetap `0.1.0+2`; F12/F13 tidak ikut; branch protection tidak diubah. Kode yang lulus uji QA 0831 (P1/P3/D-45, F8) sekarang ada di `main`. Versi tetap `0.1.0+2`; F12/F13 tidak ikut; branch protection tidak diubah. Kode yang lulus uji QA 0831 (P1/P3/D-45, F8) sekarang ada di `main`.
- **Artefak rilis v0.1.0+2 dari `main` (dibangun manual, sertifikat rilis):** AAB Play `nyatet-v0.1.0+2-play.aab` sha256 `546c68af8598f00807dab1dd781744f498c2d61d844f069a60f446e09dc98514` (60.802.134 byte); APK sideload `nyatet-v0.1.0+2-sideload.apk` sha256 `6200950100d453885d5d7533c1629c94de530ed59679f2e1b6728a229e976e47` (61.348.150 byte); signer `CN=Nyatet Upload` (`2a2e77c1…987d`). Hash sengaja beda dari 0831 (debug, `f2196295…`/`b36f4783…`); kesamaan = kode `7de54d1`, vc 2, sertifikat rilis. Bukti di `Shared/Nyatet-Rilis/bukti/v0.1.0+2/`, baris ledger di `RILIS-BUKTI.md`. **AAB belum diunggah ke Play Console.**
- **Uji artefak rilis dikirim ke QA (27 Nov 19:10):** `install -r` di atas 0831 (perhatikan jalur sertifikat debug→rilis), angka cockpit, cek update tetap ada di sideload, legal tetap nonaktif (D-45), D-23, plus satu baris apakah "terpakai" per kategori tampil terpisah di L8. Hasil: menunggu.
- **Uji artefak rilis oleh QA (27 Nov 19:30) — LULUS FUNGSI, TAPI BELUM LAYAK DIUNGGAH.** Hash terpasang `62009501…6e47`, sertifikat `CN=Nyatet Upload`, `flags=0x0` (tanpa DEBUGGABLE). Lulus: angka cockpit dengan data uji (12.500.000 / 3.120.000 / 5.900.000 / 3.480.000), logcat 0 FATAL/SqliteException, cek update ADA di sideload (`updateChecker=true`), legal nonaktif (D-45), D-23, `install -r` gagal `INSTALL_FAILED_UPDATE_INCOMPATIBLE` dari build debug (wajar: sertifikat beda → tester debug harus uninstall, data lokalnya hilang). **Temuan P0: build rilis masih memuat "Menu pengujian"** — ganti sesi admin tanpa login + muat 200 transaksi uji (`lib/home_shell.dart:88`, dipakai `cockpit_screen.dart:47`, tanpa gerbang build, 0 `kDebugMode`/`bool.fromEnvironment` di `lib/`). D-47 diputuskan; dev memperbaiki; AAB `546c68af…` DITAHAN, tidak diunggah.
- **Temuan F7 dari QA:** layar "Kategori & budget" di artefak rilis hanya menampilkan alokasi per kategori (Belanja Dapur 1.250.000, Listrik/Air/Internet 1.750.000, Makan 1.000.000, Sekolah 2.000.000, sisa "Belum dialokasikan") — **belanja/terpakai per kategori, persen, dan bar tidak ada**. D-48: layar itu harus menampilkan alokasi vs belanja; ditugaskan ke dev.
- **Cacat demo web ditemukan PM dari screenshot QA Tester:** setelah "Reset data demo", baris Progres alokasi kehilangan nama kategori dan menampilkan teks generik **"Kategori"**. Dikirim ulang ke Flutter Dev (turn sebelumnya putus karena provider) bersama `Semantics` banner demo, dengan pertanyaan wajib: apakah cacat ini juga muncul di cold start.
- **Artefak 27 Nov 07:52 (commit `759aaab`, vc 2):** `artifacts/nyatet-0.1.0+2-sideload-0752.apk` sha `41214c46…`, `artifacts/nyatet-0.1.0+2-play-0752.apk` sha `4a2225d3…`. Isi: (a) `refreshMoneyProviders()` meng-invalidate ringkasan/belum-dialokasikan/alokasi/tujuan/budget/daftar/antrean setelah simpan — dipakai quick-add, antrean draf, detail, alokasi, budget; (b) build Play kini dari `-t lib/main_play.dart` (sebelumnya `flutter build apk --debug` membangun kedua flavor dari `lib/main.dart` sehingga cek update ikut ke play) + logcat mencetak `distribution=play|sideload updateChecker=true|false` supaya QA bisa membuktikan APK yang terpasang. `flutter test` **101 lulus**. **Belum diuji QA.**
- **CI merah bukan karena uji:** `.github/workflows/ci.yml:52` masih `flutter build apk --debug` (mustahil sejak flavor ada: "Gradle build failed to produce an .apk file") dan mengunggah `app-debug.apk` yang sudah tidak ada. `usul-rilis` gagal 8 detik. Keduanya milik Rilis Android; PR #2 tidak bisa auto-merge sampai diperbaiki.
- **F1 ada sebagai kode di branch `feature/f1-login` (`a69a6de`), sengaja tidak masuk build:** produksi menolak jalan tanpa `CLIENT_ID`, stub debug berlabel "Masuk sebagai admin uji" dan bisa dimatikan `--dart-define=ALLOW_STUB_LOGIN=false`. Belum bisa dibuktikan sampai backend ter-deploy; **jangan merge ke `main` sebelum itu**.
- **Build 23:36 (commit `0c6054d`) — empat temuan QA ditutup:** FAB "Catat" di beranda + D-23 (tombol yang pasti ditolak tidak ditampilkan, pesan "Setoran tujuan hanya bisa dikoreksi admin"); **kedua flavor versionCode 2** dari `pubspec.yaml` tanpa override (angka 1 vs 2 sebelumnya berasal dari artefak build berbeda, bukan kode); Pengaturan punya baris Kebijakan privasi + Hapus data akun lewat satu konstanta `lib/config/app_links.dart` (halaman masih placeholder "belum terbit"); cek update selalu menjawab dan simpan budget memberi snackbar berangka. `flutter test` **95 lulus**, analyze bersih. APK: sideload `280b5c39…`, play `458b07cd…`, keduanya versionCode 2. **Artefak kanonik sekarang `artifacts/nyatet-0.1.0+2-sideload-2338.apk` sha256 `02d09669…` (build 23:38, kode `0c6054d`)** — QA pindah ke berkas ini; `app-debug.apk` dihapus dan `artifacts/` masuk .gitignore (D-38). FAB + D-23 ada di `f8b728a` (housekeeping), **97 uji Dart lulus** termasuk uji service D-23 (anggota buat setoran sukses → edit/hapus ditolak dengan pesan D-23 → admin boleh). **Sengaja belum:** pesan terpisah "Penarikan tujuan hanya bisa dikoreksi admin." menunggu build berikutnya, karena artefak 2338 dibangun sebelum perubahan itu dan D-38 melarang build ulang di tengah uji. **QA putaran final belum jalan.**
- **QA perangkat build HEAD 23:18 (§M):** L14 Pengaturan — versi sideload `0.1.0 (1)`, play `0.1.0 (2)` (selisih flavor, harus diseragamkan); cek update ada di sideload dan **throttle 24 jam terbukti** (timestamp tetap 23:27 saat ditekan ulang) tapi **tanpa kalimat jeda**; build play 0 elemen cek update (benar). **Tautan privasi & hapus data belum ada di aplikasi** — sekarang sudah ditambahkan di build 23:36, belum diuji. Audit UX 3 layar: 0 target <48dp yang sah, label kata kerja + objek benar.
- **D-32 TERBUKTI DI PERANGKAT (QA, 23:45):** baseline 22:04 (schema v3, 202 transaksi, 3 tujuan) → `adb install -r` build HEAD 23:18 → **berhasil tanpa uninstall**, app langsung ke beranda (bukan splash), logcat 0 `SqliteException`/FATAL. Angka identik sebelum-sesudah: Masuk 12.500.000 · Terpakai 3.145.000 · Disisihkan 6.000.000 · Sisa 3.355.000 · belum dialokasikan 5.000.000; daftar transaksi tetap 202. **Ini bukti yang diminta D-32 sebelum rilis otomatis menyentuh HP keluarga.**
- **REL-02 masih manual** (27 Nov 19:07): 4 Actions secret (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`) belum terpasang, karena semua token GitHub yang ada di mesin ini ditolak `403 Resource not accessible by integration` (token app OpenBot) atau mati (keychain 401). Rilis v0.1.0+2 dibangun manual dari `main` dengan keystore upload; run `release` di main gagal dengan pesan jelas (run 45994942035), jadi tidak ada tag/Release baru. Hanya owner yang bisa memasang secret (PAT `Secrets: Read/write` atau satu perintah `set-github-secrets.sh`).
- **versionCode sekarang 2 / `0.1.0+2`** di `main` (diverifikasi di `pubspec.yaml`); upgrade berikutnya lewat Play butuh naik lagi, dan uji upgrade diulang dengan baseline yang sama (REL-02/D-27).
- **HEAD aplikasi `dc303ec`** (branch `feature/rel-03-update-checker`, PR #2): crash migrasi v2/v3→v4 diperbaiki + uji `migration_test.dart`, D-34/D-36 masuk, panah budget selalu ▼ (D-11). `flutter analyze` bersih, **87 uji Dart lulus**.
- **APK terbaru 23:10, `0.1.0 (1)`, namanya BUKAN `app-debug.apk`:** `app-sideload-debug.apk` (217 MB, ada cek update) dan `app-play-debug.apk` (181 MB, tanpa cek update). Ini pernah membuat QA mengira belum ada build baru — sebutkan dua nama ini saat menunjuk build terbaru.
- **Masih terbuka (dev):** FAB beranda (F8/D18-01, `home_shell.dart:38` hanya `index == 1`) dan D-23 (anggota masih bisa edit/hapus setoran tujuan, `access_policy.dart:50`). Rinciannya baru sampai ke dev 23:30 setelah dua kali hilang di jalur pesan.
- **Temuan panah:** `budget_repository.dart:49` memakai ▲ untuk "mendekati/melewati batas", bertentangan dengan D-11 (▲ = masuk). Sudah diperbaiki di `dc303ec`; D-11 dipertegas agar tidak terulang.
- **Kontrak F1/F2 siap dari backend** (26 Nov): `me`, `setup.createFamily`, `member.add/list/remove/setRole` sudah ada + 81/81 uji lulus + fixture 07/08. Verifikasi token Google asli belum jalan (menunggu akun admin + CLIENT_ID).
- **FS-02 selesai** dari sisi backend: 7 tab, role di server, alokasi ≠ budget ≠ tujuan, 4 keranjang D-17. 61/61 uji Node lulus.
- **Kode F4, F6, F8, F10 ada** (26 file Dart) di 2 commit: `5871579`, `11a5b89`. APK debug dibangun ulang **22:04** dan sudah memuat cockpit + alokasi (diverifikasi QA di perangkat).
- **QA perangkat (emulator Pixel 6, Android 15): 31 lulus, 3 gagal, 0 belum** (34 butir). Lulus: D16-03 (drill-down 9/7/21 baris, angka persis), F10-01 (2.500.000 − 500.000 = 2.000.000), Q-07 (filter 200 transaksi <1 frame), mask nominal, 0 target <48dp.
- **3 cacat perangkat yang harus diperbaiki:** (a) **D18-01/F8** beranda tak punya aksi Catat → 3 ketuk (FAB hanya muncul di tab Transaksi, `lib/home_shell.dart:39`); (b) **D-23** role Anak masih bisa membuka Edit setoran tujuan (`access_policy.canEdit` tak memeriksa `goal_deposit`, `lib/domain/access_policy.dart:50`); (c) tombol Hapus yang ditolak tidak memberi pesan apa pun.
- **3 CACAT TERBUKA di build 23:38 (sha `02d09669`, vc 2) — bukan kandidat rilis:** (1) **cockpit tidak refresh** setelah simpan cepat (UI 3.145.000 vs DB 3.175.000; benar hanya setelah app dibuka ulang) — cacat paling serius karena seluruh nilai app ada di angka beranda; (2) **build `play` masih memuat "Cek update sekarang"** + cek otomatis jalan setelah `pm clear` (melanggar D-26, risiko penolakan Play); (3) **tautan privasi/hapus data tidak membuka browser** — membuka halaman in-app "Halaman belum terbit" dengan satu-satunya tombol Back.
- **P0 UPGRADE: TERTUTUP (uji dua langkah, 27 Nov 00:45).** Legacy schema v2 (201 transaksi, 10 kategori, 1 tujuan, 1 sync_queue) → `adb install -r` build versionCode 2 (23:24, sha `6c9b4f32…`) → schema 4, **jumlah baris identik di semua tabel**, logcat 0 SqliteException/FATAL. Variasi database kosong juga lulus. Regresi di versionCode 2: FAB 2 ketuk, 5 info tanpa scroll, D-23, Gaji tanpa budget — semua tetap lulus.
- **LULUS SEBELUMNYA (build 23:18, arsip):** `adb install -r` build 23:18 di atas baseline 22:04: masuk beranda (bukan splash), **202 transaksi utuh**, angka identik (Masuk 12.500.000 · Terpakai 3.145.000 · Disisihkan 6.000.000 · Sisa 3.355.000), logcat 0 SqliteException/FATAL. D-32 terpenuhi.
- **Lulus di perangkat (build 23:18):** F8 (FAB beranda, 2 ketuk, 5 info tanpa scroll), D18-01, D-23 (anggota melihat alasan, 0 tombol Edit/Hapus), F7/D-34 (Gaji tanpa budget, panah ▼ 81%/101%). Ceklis utama: 34 butir, semua tertutup kecuali yang menunggu fitur baru (F1/F12/F3).
- **versionCode masih 1** — build 23:18 bukan kandidat rilis; `0.1.0+2` diminta sebelum AAB.
- **CACAT RILIS (P0, 26 Nov, sudah diperbaiki):** APK 22:04 **crash saat upgrade** dari build sebelumnya — app berhenti di splash. `SqliteException(1): Cannot add a column with non-constant default` di migrasi v2→v3 (`app_database.dart:262`), karena kolom `updatedAt` memakai default `CURRENT_TIMESTAMP`. Install bersih aman, jadi bug ini hanya menimpa pengguna yang sudah punya data — termasuk tester closed testing. Flutter Dev memperbaiki + menambah uji migrasi (D-32).
- **Rilis (26 Nov):** keystore upload (RSA 4096, sampai 2054) di luar repo, draf kebijakan privasi + Data Safety + aturan closed testing siap di `Shared/Nyatet-Rilis/`. **Penghalang baru:** hapus akun belum ada (D-33/F12) dan keystore hanya ada di satu laptop.
- **Mockup SELESAI diaudit (26 Nov, 30 layar):** semua layar lulus QA — L1a/b/c, L8/L8a/L8b, L11a/b/c, L12a/b/c, L13a–L13d, L14/L14b, plus UX-11c 5 state (95 kombinasi, 0 target <48dp). Ceklis mockup tidak bertambah lagi; sisa uji menunggu APK.
- **UI-SPEC v18 (26 Nov):** 30 layar. Tambah L14 Pengaturan (tautan privasi + hapus data + versi + status notifikasi) dan L14b cek update (hanya di build sideload; build Play 0 elemen cek update). **URL privasi & hapus data masih contoh** (`nyatet.app/...`) karena halaman belum terbit — app harus membaca URL dari satu konstanta konfigurasi.
- **QA mockup v16 (26 Nov, 23:10):** D-29 **lulus 3/3** — hitungan konsisten di 3 tempat (`.info .t`, `.info .s`, `.hint`), 0 sisa "61%", tombol aktif pada kasus semua ≥85%, dan status tetap benar setelah layar ditutup-buka. D-30 lulus, L8/panah/gating role lulus di v12.
- **QA mockup v12 (arsip):** 2 lulus, 1 lulus-dengan-koreksi, 2 gagal. Lulus: L8 (10/10 kategori terjangkau), panah (18 panah data terlihat + 2 di hint; angka 26 milik PM termasuk blok error yang tersembunyi), D-30. **Gagal:** D-29 (a) hitungan sisa field tidak ikut berubah, (b) tombol buntu saat semua field ≥85%. Role Anak: lulus setelah QA mengoreksi metodenya sendiri (klik programatik menembus `pointer-events:none`).
- **Hambatan:** (0) repo `nyatet/` sudah `git init` (2 commit, `main`) tetapi **belum punya remote GitHub** → REL-01; (1) 3 cacat perangkat di atas menahan QA pass; (2) contoh notifikasi bank baru 1 dari 12 → F3 belum bisa dikerjakan penuh.
- **Urutan lanjutan:** build & uji F8/F10 di perangkat → perbaikan kontrak app↔backend (D-22) → F7 (kategori & budget) → F3 bila sampel notifikasi lengkap → F5 → F11 akhir → F9/rilis.
- **Status cerita di bawah** hanya menandai kode/uji, bukan "selesai": cerita baru selesai bila QA lulus di APK yang memuatnya.

## Visi & Tujuan
Nyatet = aplikasi Android (Flutter) untuk mencatat uang masuk/keluar keluarga. Sumber data: notifikasi bank/e-wallet, foto nota (OCR), dan input manual. Data disimpan di satu Google Sheet milik keluarga, dirilis di Google Play.

**Tujuan inti (dari owner, D-13):** keluarga bisa **memastikan tujuan alokasi dana tercapai**, karena cashflow pada dasarnya adalah neraca yang harus balance.
Artinya aplikasi tidak berhenti di "mencatat": setiap bulan keluarga harus bisa menjawab 4 pertanyaan ini tanpa menghitung manual:
1. Berapa dana masuk bulan ini?
2. Sudah dialokasikan ke apa saja, dan berapa terpakai?
3. Berapa yang **belum dialokasikan**?
4. Tujuan dana mana yang on-track, mana yang kurang berapa?

**Tujuan terukur:**
- ≥80% transaksi tercatat otomatis dari notifikasi (tanpa diketik ulang).
- Input manual/foto nota <20 detik per transaksi.
- Bapak, Ibu, dan anak melihat rekap bulanan per kategori & per anggota dalam satu layar.
- **Angka selalu balance:** Masuk − Keluar = Sisa, dan Sisa ≥ jumlah yang belum dialokasikan; tidak ada angka yang saling bertentangan antar layar.
- **≥1 tujuan dana** dengan progres terlihat di beranda setiap bulan, dan keluarga bisa melihat status tercapai/kurang.

**Non-goals:** tidak baca SMS; tidak konek langsung ke API bank; tidak pindah uang; tidak ada iOS di MVP; tidak memberi saran keuangan (hanya angka & fakta).

## Aturan Prioritas
1. Nilai untuk keluarga dulu: **mencatat → tahu sisa → tahu alokasi tercapai**. Cerita yang menjawab 4 pertanyaan D-13 naik di atas cerita yang hanya menambah cara input.
2. Urutan: fondasi (FS-01, FS-02) → F1, F2, F3, F4, F6 → **F10 (alokasi & tujuan dana)** → F7, F8 (cockpit) → F5 (OCR) → F11 (UX pass) → F9 + rilis.
3. Cerita harus selesai satu iterasi & bisa dicek QA.
4. Semua fitur wajib jalan offline, kecuali login & undang anggota.
5. 19 prinsip UI/UX (UX-01…UX-19) berlaku untuk **semua** layar, bukan fitur terpisah; QA boleh menolak cerita mana pun yang melanggarnya.

---

## Backlog Terurut

### FS-01 — Fondasi: database lokal offline-first + mesin sinkronisasi
**Kenapa penting:** seluruh aplikasi offline-first; tanpa ini data lokal & sinkron ke Sheet tidak jalan.

**Cerita:** Sebagai developer, saya butuh penyimpanan lokal (drift/SQLite) dan antrean sinkronisasi agar perubahan tersimpan offline lalu terkirim ke Sheet saat online.

**Kriteria terima:**
- [ ] Skema lokal mencakup: transactions, members, categories, budgets, config_parser, audit_log (kolom sesuai PRD hlm. 5).
- [ ] Setiap perubahan masuk ke `sync_queue` lokal.
- [ ] Sinkronisasi berjalan per batch, dipicu workmanager setiap 15 menit dan saat ada sinyal.
- [ ] Tarik data dari Sheet secara **delta** (sejak `updated_at` terakhir), bukan seluruh isi.
- [ ] Bentrok diselesaikan last-write-wins (`updated_at` terbaru); versi lama tercatat di `audit_log`.
- [ ] Penghapusan selalu **soft delete** (`is_deleted = TRUE`); baris tidak pernah dihapus permanen.

---

### FS-02 — Fondasi: backend Google Apps Script + template Sheet + penegakan role
**Kenapa penting:** role wajib ditegakkan di sisi server, dan semua data keluarga hidup di Sheet.

**Cerita:** Sebagai developer, saya butuh Apps Script Web App (dengan LockService) sebagai API, template spreadsheet 6 tab, dan penegakan hak akses per role di server.

**Kriteria terima:**
- [ ] Setup keluarga membuat spreadsheet dengan 6 tab + header: transactions, members, categories, budgets, config_parser, audit_log.
- [ ] Apps Script menerima/mengembalikan data transaksi, dengan LockService mencegah tulis bersamaan.
- [ ] Role (admin/member) divalidasi di **server**, bukan hanya disembunyikan di UI.
- [ ] Scope OAuth di HP hanya `email` dan `profile`; akses Sheet/Drive dijalankan Apps Script atas nama admin.
- [ ] Batasan akses tabel PRD (lihat Keputusan D-03) berlaku di API.

---

### F1 — Login Google & setup keluarga
**Kenapa penting:** pintu masuk; tanpa buku keluarga tidak ada data bersama.

**Cerita:** Sebagai admin, saya login dengan Google lalu aplikasi membuatkan buku keluarga (spreadsheet) untuk saya.

**Kriteria terima:**
- [ ] Login Google berhasil; scope hanya email & profile.
- [ ] Setelah login pertama, spreadsheet keluarga terbentuk otomatis lengkap 6 tab + header.
- [ ] Pengguna yang login menjadi admin (role `admin`).
- [ ] Login ulang masuk ke buku keluarga yang sama (tidak membuat buku baru).

---

### F2 — Undang anggota
**Kenapa penting:** visi "per anggota" butuh anggota lain masuk ke buku yang sama.

**Cerita:** Sebagai admin, saya mencatat email Google anggota keluarga sebagai anggota tertunda dengan role yang saya tentukan, lalu anggota masuk sendiri dengan email itu (D-24).

**Kriteria terima:**
- [ ] Admin bisa menambah anggota lewat email Google dan memilih role (admin/member); tambah ulang email yang masih tertunda **tidak** menghasilkan error (idempoten).
- [ ] Email yang sudah aktif tidak bisa didaftarkan ulang — server membalas `CONFLICT` dengan pesan yang bisa ditampilkan.
- [ ] Anggota yang tertunda login pertama kali → status berubah `invited` → `active` dan `joined_at` terisi; ia langsung masuk buku keluarga dengan role yang ditentukan.
- [ ] **Aplikasi tidak menampilkan "email terkirim".** Setelah undangan dibuat, layar menampilkan email calon anggota + teks "minta mereka login dengan email ini" (D-24).
- [ ] Admin bisa mengeluarkan anggota (status berubah, akses berhenti; login berikutnya ditolak `FORBIDDEN`).
- [ ] Admin bisa mengubah role anggota; anggota biasa tidak bisa.
- [ ] Undangan & pengeluaran anggota **tidak** harus jalan offline (butuh koneksi).

---

### F3 — Tangkap notifikasi bank/e-wallet
**Kenapa penting:** sumber data otomatis utama (target 80% transaksi tercatat otomatis).

**Cerita:** Sebagai user, transaksi dari notifikasi bank/e-wallet masuk sebagai draf ke antrean tanpa saya ketik.

**Kriteria terima:**
- [ ] NotificationListenerService membaca notifikasi dari **12 aplikasi target** (BCA mobile, Livin by Mandiri, BRImo, BNI Mobile/wondr, GoPay, OVO, DANA, ShopeePay, SeaBank, Jago, blu by BCA Digital, + 1 slot cadangan). Slot ke-12 dibiarkan kosong sebagai cadangan (keputusan owner).
- [ ] Terbaca: nominal, arah (masuk/keluar), nama merchant/pengirim, 4 digit terakhir rekening (bila ada), dan waktu.
- [ ] Pola parsing (regex) dibaca dari tab `config_parser`, **bukan** hardcode; pola baru bisa ditambah tanpa update aplikasi.
- [ ] Notifikasi yang gagal di-parse tetap disimpan sebagai teks mentah (`raw_text`) agar pola bisa diperbaiki.
- [ ] Dedup dalam grup bank yang sama: `nominal PERSIS SAMA + arah sama + dalam 2 menit` → simpan **1** draf, walau berasal dari aplikasi berbeda (mis. myBCA + BCA mobile). Lihat D-12.
- [ ] Nominal yang **mirip tapi tidak sama** (beda 1 rupiah pun) tetap dianggap transaksi berbeda, bukan duplikat.
- [ ] Transfer antar-rekening sendiri ditandai `type = transfer` dan **tidak** dihitung masuk/keluar.
- [ ] Notifikasi dari aplikasi di luar daftar dibuang di HP, tidak disimpan/dikirim.
- [ ] Draf tidak langsung ditulis ke Sheet (hanya ke antrean).
- [ ] **Prasyarat:** ≥5 contoh notifikasi asli per aplikasi dikumpulkan sebelum coding. (Keputusan D-06)

---

### F4 — Antrean konfirmasi
**Kenapa penting:** otomatis saja tidak cukup — user harus bisa menerima/mengoreksi draf dengan cepat.

**Cerita:** Sebagai user, saya menyimpan draf transaksi dengan 1 tap, mengubah kategorinya, atau mengabaikannya.

**Kriteria terima:**
- [ ] Setiap draf notifikasi bisa **disimpan** (1 tap), **ubah kategori**, atau **diabaikan**.
- [ ] Tombol "Transfer antar-rekening sendiri" tersedia untuk menandai draf sebagai transfer.
- [ ] Draf yang disimpan masuk ke daftar transaksi dengan `source = notif`.
- [ ] Draf yang diabaikan tidak masuk transaksi.
- [ ] Antrean tetap bisa dibuka saat offline.

---

### F6 — Input manual & CRUD (dengan hak akses)
**Kenapa penting:** fallback saat notifikasi gagal + koreksi kesalahan, dengan batas hak akses.

**Cerita:** Sebagai user, saya membuat, mengedit, dan menghapus transaksi masuk/keluar sesuai role saya.

**Kriteria terima:**
- [ ] Bisa membuat transaksi manual: type in/out, amount, tanggal, kategori, anggota (member_email), catatan (`source = manual`).
- [ ] Bisa mengedit & menghapus transaksi mengikuti **tabel hak akses** (Keputusan D-03).
- [ ] Anggota hanya melihat transaksi miliknya sendiri.
- [ ] Anggota hanya bisa edit transaksi miliknya, maksimal **7 hari** sejak dibuat.
- [ ] Anggota **tidak bisa** menghapus transaksi.
- [ ] Admin melihat & bisa edit/hapus semua transaksi.
- [ ] Hapus = soft delete; ada riwayat perubahan di `audit_log`.
- [ ] Input manual selesai <20 detik per transaksi.
- [ ] **Quick-add (D-18):** satu layar maks 6 kontrol (tipe, nominal, kategori, tanggal, anggota, catatan) dengan default uang keluar / hari ini / diri sendiri; dari beranda ke transaksi tersimpan **≤2 ketuk**.

---

### F10 — Alokasi dana & tujuan dana keluarga
**Kenapa penting:** ini tujuan inti aplikasi (D-13). Tanpa alokasi, Nyatet cuma buku catatan; dengan alokasi, keluarga bisa memastikan dana benar-benar sampai ke tujuannya.

**Cerita:** Sebagai admin, saya menetapkan alokasi dana per kategori dan tujuan dana (mis. dana sekolah, dana darurat), lalu melihat apakah realisasinya sesuai rencana.

**Kriteria terima:**
- [ ] Admin bisa menetapkan **alokasi per kategori per bulan** (YYYY-MM), terpisah dari budget F7: alokasi = rencana pemakaian, budget = batas maksimum. Bila keduanya diisi, alokasi harus ≤ budget.
- [ ] Total alokasi **tidak boleh melebihi pemasukan yang sudah tercatat** bulan itu; bila lebih, simpan diblokir dan muncul pesan "alokasi lebih Rp X dari pemasukan". Bila pemasukan bulan itu **belum tercatat sama sekali**, alokasi tetap boleh disimpan sebagai **rencana** dan diberi label "rencana — pemasukan belum masuk".
- [ ] Angka **"belum dialokasikan"** selalu dihitung = pemasukan bulan − total alokasi, dan tampil di beranda & layar alokasi.
- [ ] **Setoran tujuan bukan pengeluaran** (D-17): di rekap, angka "terpakai" hanya `type = out`; setoran tujuan tampil sebagai **"disisihkan"** dengan angka sendiri. Budget kategori (F7) **tidak** boleh dihitung dari setoran tujuan.
- [ ] Admin bisa membuat **tujuan dana**: nama, target nominal, tenggat (opsional), alokasi per bulan, status aktif/selesai.
- [ ] Daftar tujuan diurutkan: **tenggat terdekat dulu**, yang tanpa tenggat di akhir, lalu nama A–Z (D-36).
- [ ] Progres tujuan = dana terkumpul ÷ target, ditulis **persen + nominal** (mis. "64% — Rp 6.400.000 dari Rp 10.000.000").
- [ ] Dana terkumpul hanya bertambah lewat transaksi bertanda **setoran tujuan** (bukan ditebak otomatis); penarikan dari tujuan mengurangi progres dan tercatat.
- [ ] Status tiap tujuan eksplisit: **tercapai / on-track / kurang Rp X** — tidak hanya warna.
- [ ] Anggota hanya melihat alokasi & tujuan; yang mengubah alokasi/tujuan hanya admin. **Setoran tujuan boleh dilakukan anggota** karena setoran adalah transaksi miliknya sendiri (D-20). **Penarikan dari tujuan hanya admin** (D-22) karena menarik dana keluar dari komitmen keluarga bukan keputusan anggota.
- [ ] **Koreksi setoran tujuan hanya admin** (D-23): anggota tidak bisa mengubah atau menghapus setoran yang sudah tercatat, walau miliknya sendiri dan masih dalam 7 hari — mengecilkan nominal setoran sama dengan menarik dana tanpa persetujuan.
- [ ] Semua bisa dipakai offline; perubahan masuk `sync_queue` seperti biasa.
- [ ] Tidak ada saran/rekomendasi otomatis (non-goal D-09 tetap).

---

**Status (26 Nov):** kode `allocation_repository`, `allocation_screen`, `goals_screen`, `report_service` ada, dengan uji `report_allocation_test`. Belum di-build ke APK, belum diuji QA. F10-01 menunggu APK.

---

### F5 — Foto nota (OCR)
**Kenapa penting:** input cepat dari struk fisik tanpa mengetik.

**Cerita:** Sebagai user, saya memfoto nota lalu form transaksi terisi otomatis.

**Kriteria terima:**
- [ ] Foto nota (kamera/galeri) menjalankan OCR (ML Kit).
- [ ] Terisi otomatis: total, tanggal, nama toko.
- [ ] User bisa mengoreksi sebelum menyimpan (`source = ocr`).
- [ ] Foto nota disimpan di Google Drive keluarga lewat **backend** `receipt.upload` (D-42), base64 dalam body JSON, `uploadKey` per baris antrean untuk idempotensi; `receipt_url` baru diisi setelah server membalas `fileId`.
- [ ] Klien memperlakukan balasan non-JSON (HTML karena timeout Apps Script) sebagai gagal sementara dan mengulang — tidak menandai antrean sukses tanpa `fileId`.
- [ ] Akurasi OCR total nota ≥85% tanpa koreksi (metrik, dicek QA pada data uji).
- [ ] Layar (UI-SPEC v11 §9): **L11a** ambil foto, **L11b** periksa hasil OCR, **L11c** nota di detail transaksi.
- [ ] Field hasil OCR dengan keyakinan <85% ditandai "periksa" dan **tidak** boleh tersimpan otomatis sebagai nilai pasti — user melihat mana yang perlu dicek.
- [ ] "Pakai & Simpan" **nonaktif** selama masih ada field bertag "periksa"; aktif setelah field itu disentuh/diubah user, dengan jumlah tersisa ditampilkan (D-29).
- [ ] Bila **semua** field ≥85%, tombol simpan aktif sejak layar tampil — kasus ini justru yang paling sering (cacat v12: tombol buntu).
- [ ] Hitungan "field perlu diperiksa" muncul dari satu sumber dan konsisten di semua tempat; setelah field terakhir diperiksa, tidak ada sisa teks yang bilang masih ada.
- [ ] Izin kamera ditolak → jalur galeri tetap tersedia dan disebutkan di layar, bukan halaman kosong.

---

**Status (26 Nov):** kode cockpit + drill-down ada di `lib/ui/screens/cockpit_screen.dart` & `drilldown_screen.dart`; belum ada di APK mana pun, belum diuji QA. D16-03 & F10-01 tetap "belum", bukan gagal.

---

### F7 — Kategori & budget bulanan
**Kenapa penting:** admin mengontrol klasifikasi & batas pengeluaran; peringatan anggaran.

**Cerita:** Sebagai admin, saya mengatur kategori dan batas (budget) per bulan.

**Kriteria terima:**
- [ ] Admin bisa menambah/mengubah/menonaktifkan kategori (id, name, type in/out, icon, is_active).
- [ ] Kategori awal tersedia: Makan, Belanja Dapur, Transport, Listrik/Air/Internet, Sekolah, Kesehatan, Cicilan, Hiburan, Gaji, Lain-lain.
- [ ] Admin bisa menetapkan budget per kategori per bulan (YYYY-MM). **Hanya untuk kategori tipe keluar (`out`)** — kategori masuk (Gaji) tidak punya budget, jadi tidak menampilkan field batas dan tidak menampilkan panah ▲ (D-32).
- [ ] Indikator **amber** muncul saat 80% budget tercapai, **merah** saat 100%.
- [ ] Anggota **tidak bisa** mengelola kategori/budget.
- [ ] Warna hanya untuk peringatan budget, selalu disertai panah ▲/▼.

**Status uji per 26 Nov 23:45 (QA, build HEAD 23:18, sha256 `5498397d…`): D-32 LULUS, F7 LULUS.**
- F7 di HEAD: D-34 (`Gaji` "tanpa budget", menu Aksi hanya "Ubah kategori"/"Nonaktifkan"); panah **▼** pada 81% "mendekati batas" dan 101% "melewati batas" (tidak ada ▲); 10 kategori, cari + gulir jalan.
- Belum bisa diuji: penolakan `setLimit` untuk kategori masuk tidak punya jalur di UI — cukup uji unit/backend.

**Status uji per 26 Nov 23:30 (QA, APK 22:04 — lebih tua dari commit `5d5cd18`): 5 lulus, 1 gagal.**
- Lulus: 10 kategori awal; admin tambah/ubah/nonaktifkan + cari + gulir; budget per bulan dengan amber 81% dan merah 101% + teks persen; role anggota tidak punya jalan masuk ke pengelolaan; D-17 (jumlah terpakai 10 kategori Rp 3.120.000 = ▼ Terpakai beranda, setoran Rp 5.900.000 tidak menaikkan pemakaian budget).
- **Gagal (D-34, sudah diperbaiki di `5d5cd18`):** di APK 22:04 baris Gaji masih punya "Atur budget" dan menyimpan Rp 3.000.000. Karena APK itu lebih tua dari commit perbaikannya, ini **belum diuji ulang**, bukan kegagalan yang masih terbuka.
- **Temuan terpisah yang nyata:** panah di baris budget memakai ▲ untuk "mendekati/melewati batas" (`lib/domain/budget_repository.dart:49`) — bertentangan dengan D-11 (▲ = masuk). Harus ▼.
- **Catatan metode:** "0 string 'Kategori & Budget' di classes.dex" tidak membuktikan APK tidak memuat F7 — kode Dart ada di `libapp.so`/`flutter_assets`, bukan `classes.dex`; APK 22:04 yang jelas punya F7 juga menghasilkan 0 dengan cara itu. Kehadiran fitur harus dibuktikan dengan memasang dan membuka.
- [ ] Layar (UI-SPEC v11 §9): **L8** daftar kategori + indikator budget, **L8a** form kategori, **L8b** atur budget bulanan.
- [ ] Budget bulan itu tidak boleh lebih kecil dari alokasi kategori yang sudah ditetapkan; L8b menolak dengan pesan yang menyebut dua angkanya.
- [ ] L8b menyediakan "salin bulan lalu" supaya menetapkan budget tidak berarti mengetik ulang 10 kategori.
- [ ] L8 bisa mencapai **semua 10 kategori** (scroll atau "Lihat semua"); jumlah di header = jumlah baris yang benar-benar bisa dilihat.
- [ ] Setiap indikator peringatan memakai **panah ▲/▼** di samping angkanya, bukan hanya warna atau teks warna.
- [ ] Role Anak: layar Kategori & Budget tidak bisa dibuka; tombol tambah, switch aktif, dan baris budget tidak bisa ditekan.

---

### F8 — Dashboard cockpit bulanan
**Kenapa penting:** tujuan utama — satu layar yang menjawab 4 pertanyaan D-13 tanpa menghitung manual (prinsip UX-19 cockpit).

**Cerita:** Sebagai user, saya membuka aplikasi dan langsung tahu dana masuk, yang terpakai, sisa yang belum dialokasikan, dan progres tujuan bulan ini.

**Kriteria terima:**
- [ ] **Tanpa scroll** di layar 6" terlihat 5 info: (1) dana masuk bulan ini, (2) terpakai (**hanya konsumsi**, D-17), (3) sisa/belum dialokasikan, (4) progres alokasi kategori teratas, (5) jumlah draf menunggu konfirmasi.
- [ ] Bila ada setoran tujuan bulan itu, angka **"disisihkan"** tampil terpisah dan tidak pernah digabung diam-diam ke "terpakai".
- [ ] Pilih bulan/tahun; tampilkan total masuk vs keluar + selisih, dan angka selalu konsisten dengan layar transaksi.
- [ ] **Drill-down penuh sampai transaksi** (D-16): beranda → angka → rincian (kategori/anggota) → daftar transaksi penyusun → detail transaksi → nota (bila ada). Maksimal **3 ketuk** dari beranda ke detail satu transaksi.
- [ ] Tiap level menampilkan konteksnya (bulan + filter aktif + total grup) dan tombol kembali mengembalikan posisi scroll & filter sebelumnya.
- [ ] **Setiap angka bisa diketuk** untuk membuka daftar transaksi penyusunnya (D-11 no.4) — termasuk angka di level kategori dan level anggota.
- [ ] Rincian per kategori (jumlah & total) dan per anggota.
- [ ] Progres tujuan dana (F10) tampil sebagai kartu ringkas; ketuk → detail tujuan.
- [ ] Beranda punya aksi **Catat** langsung (FAB) — dari beranda ke transaksi tersimpan **≤2 ketuk** tanpa pindah tab dulu (D-18). Cacat terukur 26 Nov: FAB hanya ada di tab Transaksi → 3 ketuk.
- [ ] Satu aksi utama (tambah transaksi) selalu terlihat tanpa scroll.
- [ ] Admin melihat dashboard keluarga penuh; anggota hanya ringkasan miliknya.
- [ ] Dashboard tetap bisa dibuka offline.
- [ ] Grafik memakai fl_chart (atau sesuai spesifikasi UI Designer).

**Status uji per 27 Nov 00:05 (QA, artefak kanonik 23:38): 2 ketuk LULUS, tapi ada cacat angka.**
- FAB → Simpan = 2 ketuk, transaksi masuk (daftar 202→203, −Rp 30.000), FAB tidak muncul di Alokasi/Tujuan. Benar.
- **Cacat: angka cockpit basi setelah simpan dari beranda.** DB sudah 3.175.000 / sisa 3.325.000, beranda masih 3.145.000 / 3.355.000; baru benar setelah app di-force-stop dan dibuka ulang. Ini melanggar tujuan "angka selalu balance, tidak ada angka yang bertentangan antar layar" (D-16) — bukan sekadar tampilan. Wajib diperbaiki sebelum rilis.

---

### F11 — UX pass: 19 prinsip terverifikasi di semua layar
**Kenapa penting:** prinsip UX yang tidak masuk kriteria terima akan hilang saat coding. Cerita ini yang menahannya sampai rilis.

**Cerita:** Sebagai QA, saya bisa membuktikan tiap layar mematuhi UX-01…UX-19, atau menolak rilis.

**Kriteria terima:**
- [ ] Setiap prinsip UX-01…UX-19 dicek di **setiap** layar yang ada saat itu, dengan hasil lulus/gagal per prinsip.
- [ ] Bukti: screenshot sebelum/sesudah + catatan ukuran (target tap ≥48dp, jumlah pilihan, jumlah kartu).
- [ ] Rilis **tidak boleh** terjadi bila ada prinsip yang gagal tanpa keputusan tertulis dari PM bahwa pengecualiannya diterima.
- [ ] Hasil pass UX dicatat di file QA, bukan hanya di chat.
- [ ] **Tidak ada kontrol terpotong:** setiap kontrol (segmented, chip, tombol, input) terlihat penuh — tinggi wadah ≥ tinggi isinya, dan tidak ada elemen yang menyusut karena ruang habis. Kontrol yang terpotong = gagal walau ukuran target ketuknya 48dp.
- [ ] **Performa (Q-07):** dengan data uji **200 transaksi**, pencarian di daftar transaksi selesai **<1 detik** dan scroll tetap mulus. Data uji disiapkan Flutter Dev, diukur QA.

**Status uji per 26 Nov 01:15 (QA, mockup v6):** 28 dari 31 butir dieksekusi → 26 lulus, **2 gagal**:
- **UX-11 gagal:** chip 36 px, ikon topbar & tombol sekunder 40 px — di bawah 48 dp.
- **UX-19 gagal:** isi beranda 836 px pada area tampil 641 px (frame 390×780), jadi "progres alokasi" & "jumlah draf" tenggelam di bawah lipatan.
- Belum dieksekusi (butuh APK/data nyata): D16-03, F10-01, Q-07.
**Status uji per 26 Nov 01:50 (QA + ukur PM, mockup v7/v8):** 27 lulus, **1 gagal**, 3 belum (butuh APK).
- **UX-19 lulus:** beranda 479 px isi di area 633 px, elemen terakhir berhenti di 485 px (148 px ruang kosong).
- **UX-11 masih gagal, 1 elemen:** `#scr-detail` baris "Nota → Lihat foto" = 42 px. Baris yang bisa diketuk tetap wajib ≥48dp. Chip, ikon topbar, tombol sekunder, btn-icon, switch, segmented sudah 48 px.
- **Status v10 (26 Nov 02:20, ukur PM):** bersih. 0 target ketuk <48dp di 15 layar, 0 kontrol terpotong, beranda 479 px isi di 633 px tampil (148 px ruang sisa). Hanya **Input Lengkap** yang menggulir (740 vs 692) — wajar untuk form penuh; jalur cepat tetap L6a quick-add tanpa scroll.
- **Riwayat:** v9 punya `.segmented` menyusut jadi 4 px (terpotong) karena flex + `overflow:hidden`; juga membuat semua layar terukur "isi = tampil" seolah muat padahal isinya dipencengkan. Diperbaiki v10 dengan `flex-shrink:0` + `min-height` pada segmented.
- Butir ini wajib lulus sebelum closed testing; rilis tetap diblokir selama ada satu elemen <48dp atau kontrol terpotong.

**Status uji per 26 Nov 02:35 (QA, mockup v10):** **29 lulus, 0 gagal, 3 belum.** Tiga yang belum butuh APK/data nyata: D16-03 (konsistensi total drill-down), F10-01 (angka belum dialokasikan), Q-07 (performa 200 transaksi).
**APK debug pertama sudah ada** (`com.nyatet.nyatet` v0.1.0, minSdk 24) tapi cakupannya baru F4 (antrean draf) + F6 (quick-add, daftar transaksi) + FS-01; **belum ada cockpit F8, alokasi/tujuan F10** — jadi tiga butir di atas tetap menunggu, bukan gagal.

**Status uji per 26 Nov 23:20 (QA, mockup v14): 4 lulus, 1 catatan kecil, 0 gagal.**
- Baris L8 role Anak benar-benar mati (`pointer-events:none` di 14 baris + 3 kontrol; 2 klik nyata → tetap di L8, 0 toast); ringkasan OCR ikut berubah ("61%" 0 hasil di seluruh layar); D-34 lulus (4 baris budget, Gaji tanpa batas dan tanpa panah ▲, alasan terbaca); regresi UX-11c 0 target <48px di 76 kombinasi, beranda 633/633 tanpa scroll.
- **Catatan kecil:** teks bantu di bawah field OCR masih "Keyakinan rendah — ketuk atau ubah field ini…" padahal field sudah "diperiksa ✓".

**Status uji per 26 Nov 22:45 (QA, mockup v12): 5 lulus penuh, 2 perlu perbaikan kecil, 0 gagal.**
- Lulus: L8 10 kategori + 10 ikon; panah + persen pada tiap baris budget (106% merah, 80% amber, 33% netral); role Anak read-only tanpa switch/tombol tambah; warna status tujuan netral (D-31); konteks saat error (D-30); UX-11c 76 kombinasi 0 target <48px.
- **Perbaikan kecil 1:** baris kategori/budget di tampilan Anak masih punya `onclick` — diketuk melempar user ke beranda. Harus benar-benar mati, bukan pindah layar.
- **Perbaikan kecil 2 (D-29):** setelah field "periksa 61%" disentuh, tag berubah dan tombol aktif, tapi ringkasan tetap menulis "1 field perlu diperiksa" + "Toko 61%".
- Catatan: footnote mockup masih menulis D-29 untuk warna (seharusnya D-31); L8 belum menampilkan panah ▲ karena kategori masuk tanpa budget (D-32).
- Beranda v12 sudah memuat FAB "+" (perbaikan F8/D18-01 versi desain); di APK 22:04 belum ada.

**Status uji per 26 Nov 22:05 (QA, APK 22:04 — pertama yang memuat F8/F10, emulator Pixel 6 / Android 15): 31 lulus, 3 gagal, 0 belum** dari 34 butir + v11 mockup: 6 lulus, 3 gagal, 1 belum.
- **Lulus di perangkat:** D16-03 (kategori 9 baris = Rp 1.010.000 = Terpakai; anggota 21 baris = Rp 405.000 — persis), F10-01 (2.500.000 − 500.000 = 2.000.000 + label "rencana"), Q-07 (200 transaksi, hasil cari <1 frame), mask Rupiah, huruf ditolak, 0 target <48dp di 5 layar, back sistem, antrean draf F4.
- **Gagal 1 — F8 + D18-01:** beranda tidak punya aksi Catat (FAB hanya saat tab Transaksi, `lib/home_shell.dart:39`), jadi beranda → tersimpan = 3 ketuk.
- **Gagal 2 — D-23:** role Anak masih bisa membuka Edit/Hapus setoran tujuan; `access_policy.canEdit` belum mengecualikan `goal_deposit`, pesan larangan tidak muncul, dan Hapus yang ditolak tanpa umpan balik.
- **Gagal 3 (mockup v11, L8):** hanya 5 dari 10 kategori; peringatan budget tanpa panah ▲/▼; role Anak masih bisa mengelola kategori & budget.
- **Belum bisa diuji:** draf duplikat F4 (seeder belum memuatnya), akurasi OCR ≥85% (butuh nota asli).
- **UX-11c lulus:** 76 kombinasi layar×state, 0 target <48px ("Coba lagi" 48×91, "Ulangi" 48×72).

---

### F12 — Hapus akun & data (prasyarat App content Play)
**Kenapa penting:** Play mewajibkan jalur hapus akun di dalam app **dan** tautan web untuk aplikasi yang punya akun. Tanpa ini closed testing 12 tester tidak bisa dimulai 27 Jan — jadi ini bukan pekerjaan rilis 9 Feb.

**Cerita:** Sebagai anggota, saya bisa menghapus akun saya sendiri dan tahu persis data apa yang hilang dan apa yang tetap sebagai riwayat keluarga.

**Kriteria terima:**
- [ ] Anggota bisa menghapus akunnya sendiri dari Pengaturan (konfirmasi dialog dengan tombol destruktif "Hapus akun saya", **tanpa** mengetik — lihat D-46), dan sesi langsung berakhir.
- [ ] Data pribadi (email, nama) dihapus dari backend; transaksi lamanya **tetap** ada di buku keluarga sebagai "anggota dihapus" — uang keluarga tidak hilang saat satu orang keluar.
- [ ] Admin tidak bisa menghapus akunnya selama masih ada anggota aktif lain sampai ia memindahkan peran admin; admin terakhir bisa menghapus **buku keluarga** (semua data) dengan konfirmasi mengetik nama keluarga.
- [ ] `audit_log` menyimpan peristiwa penghapusan tanpa data pribadi yang sudah dihapus.
- [ ] Ada halaman web publik berisi langkah meminta penghapusan + email kontak; URL-nya dicantumkan di kebijakan privasi dan di Play Console.
- [ ] `family.delete` ikut men-trash **folder Drive nota** keluarga (`receiptFolderTrashed`) dan ringkasan hasil sebut "foto nota" sebagai salah satu yang dihapus.
- [ ] Backend memakai hapus sungguhan/anonymisasi untuk data akun, **bukan** soft delete (D-33).
- [ ] Layar L12a/L12b/L12c (UI-SPEC v16): dua kolom "yang dihapus" vs "yang tetap", pada L12a konfirmasi **dialog 3 akibat + tombol `Hapus akun saya` tanpa mengetik** (D-46), dan pada L12c (buku keluarga) ketik nama keluarga **persis** (divalidasi server: `VALIDATION` bila tidak cocok).
- [ ] Tombol hapus akun tidak dirender untuk anggota berstatus `invited`.

**Status per 26 Nov 23:05:** **sisi backend selesai dan teruji** — `account.delete` + `family.delete` (idempoten), data pribadi benar-benar hilang (baris `members`, email di `transactions.member_email` → `deleted:<memberId>`, email/nama di `audit_log` termasuk di dalam JSON `before/after`, pemetaan `fam:<email>` + `meta.owner` disapu), transaksi tetap sebagai data keluarga sesuai D-33. 88/88 uji Node lulus, termasuk uji privasi yang memindai seluruh sel + Script Properties. Fixture: `docs/fixtures/09-f12-delete-account.json`, `10-f12-delete-family.json`.
- **Status per 27 Nov 09:10: kode aplikasi selesai di branch `feature/f12-delete-account` (commit `f69211e`, stacked di `feature/f1-login`)**, `flutter test` 124 lulus, tidak merge, versi tetap 0.1.0+2, tanpa APK. Bukti: `test/account_deletion_test.dart` (9 uji), `lib/auth/account_deletion.dart`, `lib/ui/screens/delete_account_flow.dart`.
- **Belum tertutup:** belum bisa diuji di perangkat (butuh `CLIENT_ID` + akun admin + Web App ter-deploy), dan halaman web publik + email kontak masih menunggu owner.

### F13 — Demo web (mencoba Nyatet tanpa HP)
**Kenapa penting:** owner ingin membuka dan mencoba aplikasi di browser, tanpa memasang APK dan tanpa emulator. Ini juga cara tercepat menunjukkan hasil ke orang lain.

**Batas tegas:** ini **demo**, bukan produk. Tidak ada login, tidak ada backend, tidak ada sinkronisasi. Data disimpan di browser (IndexedDB lewat drift wasm). Layar harus menyebut "Mode demo — data di browser ini" supaya tidak ada yang mengira sudah tersinkron ke Sheet keluarga.

**Kriteria terima:**
- [ ] `flutter build web` menghasilkan build yang jalan dari host statis (tanpa server tambahan), dan bisa dibuka dari HP maupun desktop.
- [ ] Database: `WasmDatabase` (drift wasm + worker) menggantikan `NativeDatabase`, lewat conditional import — build Android tidak berubah perilakunya.
- [ ] Fitur yang tampil: beranda cockpit (4 keranjang), quick-add, daftar transaksi + detail, kategori & budget, alokasi, tujuan. Data awal 200 transaksi (seeder) + tombol "Reset data demo".
- [ ] Fitur yang **tidak** ada di web disebut apa adanya: OCR nota, tangkap notifikasi, cek update, kerja latar. Tombolnya tidak dirender (bukan dirender lalu error).
- [ ] Angka di beranda ikut berubah setelah transaksi disimpan di browser (cacat P1 tidak boleh muncul lagi di web).
- [ ] Tidak ada kunci, token, atau URL rahasia di bundel web.

**Status 27 Nov 12:00 — demo jalan dan sudah kucoba sendiri:** branch `feature/f13-web-demo` commit `cc7acf6`, `flutter build web --release` → `build/web` 42 MB / 43 berkas (termasuk `sqlite3.wasm` 741K, `drift_worker.js` 355K), jalan dari `python3 -m http.server` tanpa header khusus (drift wasm jalur fallback). Terlihat di browser: banner "Mode demo — data di browser ini, tanpa sinkronisasi" + "Reset data demo", 4 keranjang, progres alokasi, aset keluarga. Dev menguji P1 di web: Rp 30.000 dari Catat → 200→201, Terpakai 3.120.000→3.150.000 tanpa reload. Uji independen dijalankan QA Tester di `http://127.0.0.1:8778`.
- **Batasan hosting (jangan dilupakan):** `openbot.site` **tidak bisa** memuat build ini (batas 20 berkas / 2 MB per situs, 1 MB per berkas; `AssetManifest.bin` juga tipe yang ditolak). Jadi demo lokal hanya hidup di mesin ini lewat server statis; untuk dibuka dari HP perlu host lain (Vercel/GitHub Pages) — keputusan hosting menunggu owner.
- **Utang teknis:** `refreshMoneyProviders` (fix P1) disalin ke branch F13 karena `main` belum memuatnya. Setelah PR #2 merge, branch F13 wajib di-rebase dan salinan itu dihapus.
- **Aksesibilitas:** banner demo belum ada di pohon semantic Flutter web (hanya tombol Reset). Dev diminta menambahkan `Semantics` label — penanda kejujuran "ini data palsu" harus terbaca pembaca layar.

### F14 — Nomor referensi transaksi (pasca-rilis `v0.1.0+2`)
**Kenapa penting:** saat angka tidak cocok dengan mutasi bank, satu-satunya cara mencocokkan adalah nomor referensi yang tercetak di notifikasi/mutasi. Tanpa kolomnya, nomor itu hilang saat transaksi dicatat.

**Cerita:** Sebagai anggota, saya ingin nomor referensi tersimpan bersama transaksi, supaya saya bisa mencocokkan catatan dengan mutasi bank tanpa menghitung ulang manual.

**Keadaan sekarang (dicek PM):** tidak ada kolomnya di mana pun — Sheet `transactions` (`src/00_constants.gs:37`) dan tabel lokal (`lib/data/database/app_database.dart:41`) tidak punya field referensi. Jadi ini pekerjaan baru, bukan perbaikan.

**Kriteria terima:**
- [ ] Kolom `ref_no` ada di tabel lokal dan Sheet, ditambahkan di **akhir** header; baris lama bernilai kosong (bukan migrasi teks) dan tetap terbaca.
- [ ] `ref_no` boleh kosong (nullable), maksimal 64 karakter, disimpan apa adanya (tanpa mengubah huruf) tapi dibandingkan tanpa peduli huruf besar/kecil saat dicari.
- [ ] **Tidak ada constraint unik dan tidak dipakai untuk dedup** — aturan dedup tetap D-12 (nominal sama + arah sama + ≤2 menit).
- [ ] Terisi dari tiga jalur: (a) notifikasi lewat `field_map` grup `ref` di `config_parser`; (b) ketikan di form input manual; (c) OCR nota bila terbaca (gate D-29 tetap: keyakinan rendah wajib disentuh).
- [ ] Nomor referensi yang tidak ditemukan tidak mengisi apa pun (bukan `-`, bukan `0`), dan tidak ada form yang mewajibkannya.
- [ ] Detail transaksi menampilkan baris "No. referensi" hanya bila terisi; daftar transaksi tidak menampilkan kolom ini.
- [ ] Kenaikan skema dibuktikan lewat **uji upgrade dari data lama** (D-32), bukan install bersih; `install -r` tidak menghapus data.
- [ ] Kontrak backend untuk `transactions.create/update/list` memuat `ref_no`; uji backend lulus termasuk baris lama tanpa `ref_no`.
- [ ] Tersalin ke Sheet dan kembali tanpa berubah setelah sinkronisasi dua arah.

---

### F15 — Pencarian global, filter per layar, urutan (pasca-rilis `v0.1.0+2`)
**Kenapa penting:** keluarga mencari "uang itu di mana" dari ingatan samar (nama warung, nominal, nomor referensi). Kalau cari hanya ada di satu layar dan filternya beda-beda tanpa aturan, jawabannya butuh 4 kali pindah layar.

**Cerita:** Sebagai anggota, saya ingin satu kolom cari yang menemukan transaksi, kategori, tujuan, dan anggota sekaligus, lalu bisa menyaring dan mengurutkan hasilnya sesuai layar yang sedang saya buka.

**Kriteria terima:**
- [ ] Kolom cari global ada di beranda; hasil dikelompokkan per jenis (transaksi, kategori, tujuan, anggota) dengan **jumlah per kelompok**.
- [ ] Cakupan transaksi: nama merchant, catatan, `ref_no`, dan nama akun. `raw_text` notifikasi **tidak** diindeks (memuat nomor rekening penuh — D-50).
- [ ] Mengetuk satu hasil membuka layar tujuan **dengan filter dan posisi gulir terpasang**, bukan beranda yang di-reset (D-16).
- [ ] Filter milik tiap layar, tidak dipaksakan seragam: transaksi (bulan, jenis masuk/keluar/transfer, kategori, anggota, sumber), kategori (aktif/nonaktif), anggota (aktif/tertunda), tujuan (aktif/tercapai).
- [ ] Urutan sama untuk jenis data yang sama di semua tempat: transaksi default **tanggal terbaru**, pilihan tanggal/nominal/merchant A–Z; kategori default **terpakai terbesar** lalu nama A–Z; tujuan **tenggat terdekat** (D-36); anggota status lalu nama.
- [ ] Jumlah hasil 0 punya keadaan kosong berisi kata yang dicari + tombol hapus filter, bukan layar kosong.
- [ ] Cari + filter jalan **offline** dari data lokal, dan Q-07 tetap: 200 transaksi, hasil <1 detik.
- [ ] Kolom cari dan tiap kontrol filter tetap ≥48dp dan terbaca pembaca layar; filter aktif terlihat sebagai chip yang bisa dilepas satu per satu.

**Status 28 Nov 01:30 — ditugaskan, bukan ditunda:** F14 backend → Backend Apps Script (header `ref_no` + kontrak + uji), F14 aplikasi + F15 → Flutter Dev (kolom + migrasi + uji upgrade D-32, cari global + filter + urutan), spec visual F15 → UI Designer. Keduanya tetap **pasca-rilis** `v0.1.0+2`; tidak menahan rilis, karena rilis tersangkut D-47.
**Status 28 Nov 03:40 — QA vc 3 LULUS SELURUHNYA (dicek PM):** U1/D-47, U2/P1, U3/D-45, U4 flavor play (`b509ba1e…e51d`, 0 baris cek update, logcat `distribution=play updateChecker=false`), U5/D-48, U7/D-32 — **tidak ada yang gagal**; U6/D-23 tidak dapat diuji (tidak ada jalur sesi anggota, D-52: build tanpa login hanya untuk internal testing). Emulator kembali ke sideload `c872e7c7…00a9` vc 3, `firstInstallTime` tetap `01:02:42`. **`v0.1.0+3` layak jadi kandidat Play Console; unggah menunggu izin owner dan akun Play Console (belum terdaftar di mesin ini: tidak ada kredensial API).** D-51/D-47 lulus di perangkat (19 node Pengaturan, 0 istilah menu uji, tidak ada jalur ganti sesi). P1: FAB Rp 30.000 → Terpakai 3.150.000, Sisa 3.450.000 tanpa force-stop. P3/D-45: dua baris nonaktif beralasan, 0 `ACTION_VIEW`. D-48: persen + terpakai + bar per kategori, total 3.120.000 = cockpit, tanpa NaN. Upgrade `install -r` vc 2 → vc 3: `firstInstallTime` tetap 01:02:42, angka identik, 0 FATAL/SqliteException. Dicek PM: terpasang `versionCode=3`, `versionName=0.1.0`, `lastUpdateTime` 02:10:56. Temuan jeda cek manual ditutup **D-53**. **Unggah Play Console tetap menunggu U4 + izin owner.**
**Status 28 Nov 03:05 — artefak `v0.1.0+3` dibangun dan dicek PM:** sideload `c872e7c7…00a9` (61.430.070 B), AAB `e49ea07a…e9b0` (60.806.423 B), `aapt2` sendiri: `versionCode='3' versionName='0.1.0'`, sertifikat `CN=Nyatet Upload` `2a2e77c1…987d`. **APK play sudah ada** `nyatet-v0.1.0+3-play.apk` `b509ba1e…e51d` (dicek PM: `libapp.so` play `d4261f3e…1513` ≠ sideload `6fe7c2d2…ec55`, jadi bukan berkas sama), dikirim ke QA untuk U4. Temuan jujur Rilis: literal `Menu pengujian` masih ada di `libapp.so` meski cabangnya mati → **D-51** menetapkan standar lulus D-47 = gerbang const + `libapp.so` identik antar `DEV_TOOLS` + 0 elemen di perangkat; artefak tidak gugur karena literal mati. QA mulai U1/U2/U3/U5/U6/U7 dari sideload; U4 menunggu APK play, U8 dilewati.
**Status 28 Nov 02:50 — ceklis QA vc 3 dan satu batas uji:** U8 (D-23, setoran tujuan oleh anggota) **tidak bisa dijalankan** di vc 3 karena tidak ada jalan masuk sesi anggota: login F1 belum ada di `main` (`git grep "GoogleSignIn|CLIENT_ID|signIn"` = 0) dan backend belum di-deploy (D-39). Dicatat sebagai ketergantungan, bukan gagal, dan **tidak menahan rilis**. U4 (build play) hanya bisa dengan **APK flavor play** — sudah diminta ke Rilis bersama AAB + APK sideload. Baseline upgrade memakai artefak `62009501…` (vc 2, sertifikat rilis) sebagai titik awal, bukan sebagai yang dinilai.
**Status 28 Nov 02:35 — D-47 ditutup dan `main` siap build `0.1.0+3`:** gate `kDevToolsEnabled = !kReleaseMode && DEV_TOOLS` (`lib/config/dev_tools.dart:15`, fungsi murni `resolveDevToolsEnabled` + uji `release+flag=true → false`), merge squash `9786ce2`; F7 `490a572`; versi `ca71ae0` (`0.1.0+3`). Dicek PM di worktree bersih: `flutter test` **115 lulus** di `main`, **119 lulus** di branch F15 `09be93c` (panel `Filter · N`, chip kategori/anggota, `txScrollOffsetProvider` + `initialScrollOffset`, Semantics cari/chip). PR #4 (`09906f8`) masih OPEN `MERGEABLE`. Rilis Android diberi lampu hijau **bangun** AAB/APK `0.1.0+3` + bukti 0 elemen menu uji, **belum unggah**; QA menunggu hash untuk uji D-47/P1/P2/P3/D-48/upgrade/D-23.
**Status 28 Nov 02:20 — F15 inti jalan (branch `feat/f15-search-filters` `7dab981`, stacked di F14):** cari global berkelompok + jumlah, `raw_text` tidak diindeks (diverifikasi: `search_service.dart` hanya menyebutnya di komentar, memakai `t.refNo`), 7 uji baru, **`flutter test` 118 lulus** (dijalankan PM di worktree bersih). Belum tertutup, sudah diperintahkan: chip kategori/anggota di L3, panel `Filter · N` + `Reset semua` + × per chip, pemulihan posisi gulir, label Semantics cari/chip. **Ketergantungan dicatat:** hasil grup "Anggota" sementara membuka L3 karena L9 belum ada (F2) — dialihkan ke L9 saat F2 dibangun.
**Status 28 Nov 02:05 — D-45/D-46 ditegakkan di UI (mockup v20, UI-SPEC v20, dicek PM):** L14 0 tautan aktif, 2 baris nonaktif beralasan `Halaman belum terbit`, `nyatet.app` 0 kemunculan; L12a dialog 3 akibat, `#akun-confirm` 0, `checkConfirm` tinggal 1 pemakaian (L12c). Tabel keadaan spec baris 442 sudah dikoreksi (`dialog ditutup → "Tidak ada yang dihapus" + Buka Dialog Lagi`); string `Ketik HAPUS` 0 kemunculan di UI-SPEC (dicek PM). **PR #4 di-rebase dan siap merge:** head `09906f8`, `mergeable: MERGEABLE`, `mergeStateStatus: CLEAN`, checks `ci` SUCCESS ×2 + `usul-rilis` SUCCESS, diff hanya `README.md`; belum di-merge (menunggu putusan owner).
**Status 28 Nov 01:55 — F14 sisi aplikasi selesai (commit `0f9bfff`, branch `feat/f14-ref-no`, skema v5, uji migrasi v4→v5 nyata lulus, 111 uji):** transport tetap `ref_no` (cocok dengan backend skema v3). F15 mulai dikode setelah spec v19 turun. Ikut selesai di putaran ini: D-47 (`3791b53`, `kDevToolsEnabled` di `lib/config/dev_tools.dart:9`, menu uji tidak ter-compile di rilis) dan D-48/F7 (`1acf305`, terpakai + persen + bar per kategori). Belum ada APK baru; uji upgrade di perangkat menunggu build QA.
**Status 28 Nov 01:45 — spec F15 (UI-SPEC v19, 31 layar, L15 baru) selesai; dua konflik lama ditutup:** L14 kembali ke D-45 (baris nonaktif, alasan `Halaman belum terbit`, alamat `nyatet.app/...` dilarang tampil) dan L12a kembali ke D-46 (dialog, tanpa ketik `HAPUS`). Kriteria F12 di atas sudah dikoreksi supaya tidak ada dua kebenaran.

---

### F16 — Dashboard helicopter view: tahun → bulan → minggu → hari, drill sampai transaksi
**Kenapa penting:** keluarga bertanya dua arah — "tahun ini bocor di mana" lalu "hari itu beli apa". Satu sudut waktu saja memaksa dua aplikasi di dalam satu.

**Cerita:** Sebagai anggota, saya ingin mengubah sudut pandang dashboard dari setahun sampai sehari, lalu masuk sampai satu transaksi, supaya pertanyaan "dari mana angka ini" bisa kujawab tanpa menghitung manual.

**Kriteria terima:**
- [ ] Satu kontrol periode dengan 4 pilihan **Tahun, Bulan, Minggu, Hari**; pilihan aktif ditandai teks (bukan hanya warna, D-14), target ketuk ≥48dp, dan pilihan terakhir diingat setelah aplikasi dibuka ulang.
- [ ] Tiap periode menampilkan 4 keranjang D-17 (masuk, terpakai, disisihkan, sisa) + perbandingan ke periode setara sebelumnya dengan label eksplisit (mis. "vs bulan lalu"), tidak pernah memakai kata "naik/turun" tanpa pembanding.
- [ ] **Minggu = ISO 8601 (Senin–Minggu).** Minggu yang melintasi batas bulan menampilkan rentang tanggal; totalnya = jumlah transaksi bertanggal di rentang itu (tidak dibagi rata per bulan).
- [ ] Setiap angka bisa diketuk → daftar transaksi penyusun pada periode itu: 4 keranjang, kategori, anggota, tujuan.
- [ ] **Dimensi "Lihat per" (D-61), terpisah dari periode:** pilihan **Anggota** (view by user), **Kategori**, **Pemasukan**, **Pengeluaran**, dan **Arus kas (cashflow)**. Satu kontrol ringkas yang menampilkan pilihan aktif, ≥48dp, pilihannya diingat, dan **tanpa deretan chip** (D-64): daftar pilihan muncul saat kontrol itu diketuk.
- [ ] Tiap dimensi menampilkan baris grup berisi **total + jumlah transaksi**; baris bisa diketuk → daftar transaksi grup itu pada periode yang sama, dengan dimensi tetap terlihat di breadcrumb.
- [ ] **Per anggota** memakai nama anggota; transaksi tanpa anggota masuk grup "Tanpa anggota" (bukan disembunyikan).
- [ ] **Pemasukan** dan **Pengeluaran** hanya berisi transaksi berjenis itu; totalnya harus sama dengan angka "masuk" dan "terpakai" pada periode yang sama (D-17) — beda = bug.
- [ ] **Arus kas** menampilkan alur 4 keranjang D-17 (masuk → terpakai + disisihkan → sisa) beserta nominal tiap langkah, bukan satu angka "keluar" gabungan.
- [ ] Dimensi dan periode tidak saling mengunci: mengganti dimensi mempertahankan periode, mengganti periode mempertahankan dimensi.
- [ ] Urutan grup mengikuti D-50 keputusan 3 (kategori: terpakai terbesar; anggota: status lalu nama) dan tetap sama di semua level.
- [ ] Jalur drill wajib: **Tahun → Bulan → Minggu → Hari → daftar transaksi → detail → nota**. Level Hari boleh dilewati (dari Minggu langsung daftar transaksi).
- [ ] **Breadcrumb** di setiap level (mis. `2026 › Nov › Mgg 4 › 28`) + total + jumlah transaksi + filter aktif; ketukan breadcrumb kembali ke level itu dengan filter dan posisi gulir utuh (D-16).
- [ ] Maksimal **3 ketuk dari level mana pun** ke detail satu transaksi (breadcrumb tidak dihitung) — lihat D-58.
- [ ] Aturan angka D-16 tetap: total level atas **sama** dengan jumlah transaksi level bawah; beda = bug, bukan selisih wajar.
- [ ] **Edit & hapus dari daftar transaksi dan dari detail**, mengikuti hak akses D-03/F6: anggota hanya transaksi miliknya, maksimal 7 hari, dan **tidak bisa** menghapus; admin bisa semua.
- [ ] Hapus = soft delete + `audit_log` + **snackbar "Urungkan" 5 detik**; setelah edit/hapus, semua angka yang sedang terbuka ikut berubah tanpa `force-stop` (cacat cockpit basi F8 tidak boleh kembali).
- [ ] Hari tanpa transaksi dan periode kosong punya keadaan kosong berisi periodenya + tombol pindah periode, bukan layar kosong.
- [ ] Offline penuh. Performa (Q-07, 200 transaksi): pindah periode **<1 detik**; membuka tahun berisi 12 bulan **<2 detik**.
- [ ] Anggota hanya melihat periode miliknya; admin melihat keluarga penuh.

**Status:** belum dikode. Spec visual: UI Designer (L16–L17), **diganti gaya v2** `SPEC-UI-v2.md` §8–§9 (D-65/D-66). Urutan kerja: F16 dikerjakan sebagai U8 di F19, paling akhir.

---

### F17 — Kolom cari di setiap halaman + banyak kata dipisah koma
**Kenapa penting:** keluarga mencari dari ingatan samar dan sering menyebut dua hal sekaligus ("gopay bensin"). Kalau cari hanya di beranda dan hanya satu kata, orang berhenti memakai cari lalu menghitung manual.

**Cerita:** Sebagai anggota, saya ingin mengetik beberapa kata yang dipisah koma di halaman mana pun yang sedang kubuka, supaya hasilnya menyempit ke yang kumaksud tanpa pindah layar dulu.

**Kriteria terima:**
- [ ] Kolom cari ada di **setiap layar yang menampilkan data**: beranda, transaksi, kategori, budget, tujuan, anggota, serta detail kategori/anggota/tujuan — bukan hanya beranda (melanjutkan D-50 keputusan 1).
- [ ] Cakupan default = jenis data layar itu. Bila hasil kosong di layar itu, tampil satu tombol **"Cari di semua"** yang membuka hasil global berkelompok (transaksi/kategori/tujuan/anggota) dengan jumlah per kelompok.
- [ ] Beberapa kata dipisah **koma = AND**: setiap kata wajib cocok, tiap kata boleh mengenai field berbeda (merchant, catatan, `ref_no`, nomor transaksi F18, nama akun). Urutan kata tidak berpengaruh, spasi tepi diabaikan, koma di akhir diabaikan, maksimal 5 kata.
- [ ] Koma **selalu** pemisah: mencari nominal diketik polos tanpa titik/koma (mis. `150000`); aplikasi tidak menebak format ribuan. Aturan ini ditulis di bantuan singkat di bawah kolom cari.
- [ ] Kata aktif tampil sebagai **satu baris ringkasan di dalam kolom cari** (mis. `makan, raka · 2 kata`), **bukan deretan chip** (D-64); kata dihapus dengan menyunting kolom atau satu tombol `Hapus semua`. Jumlah hasil dan jumlah kata aktif selalu terlihat.
- [ ] `raw_text` notifikasi tetap **tidak** diindeks (D-50 keputusan 4); `ref_no` dan nomor transaksi dibandingkan tanpa peduli huruf besar/kecil.
- [ ] 0 hasil: tampilkan kata yang dicari + tombol hapus kata/filter, bukan layar kosong.
- [ ] Mengetuk hasil membuka layar tujuan dengan filter, kata cari, dan posisi gulir terpasang (D-16).
- [ ] Offline; 200 transaksi **<1 detik** (Q-07); kolom dan chip ≥48dp serta terbaca pembaca layar.

**Status:** belum dikode; perluasan F15 yang sudah merged. Spec visual: UI Designer (komponen cari), **diganti gaya v2** `SPEC-UI-v2.md` §3.2 + §7.1 (tanpa chip, D-64/D-68); layar hasil global L20 tetap dari UI-SPEC.

---

### F18 — Nomor transaksi yang selalu ada, di samping nomor referensi bank
**Kenapa penting:** nomor adalah syarat sesuatu bisa **disebut** ke orang lain (bank, pasangan, anak). Input manual sering tanpa nomor referensi, jadi tanpa nomor buatan aplikasi transaksi itu tidak bisa ditunjuk kecuali lewat tanggal + nominal.

**Cerita:** Sebagai anggota, saya ingin setiap transaksi punya satu nomor yang bisa kusebut dan kucari, supaya saya bisa menunjuk transaksi tertentu tanpa menjelaskan tanggal dan nominalnya.

**Kriteria terima:**
- [ ] Dua nomor dibedakan tegas dan tidak pernah tertukar di layar: **No. transaksi** (selalu ada, dibuat aplikasi) dan **No. referensi** (dari nota/notifikasi, boleh kosong, D-49).
- [ ] Format No. transaksi **`NYT-YYMMDD-NNN`** (NNN = urutan harian 3 digit per keluarga), dibuat **sekali** saat transaksi dibuat, **tidak berubah** saat diedit, dan unik: uji `count(distinct nomor) = count(*)`.
- [ ] Baris lama (sebelum kolom ada) diberi nomor saat upgrade, urut tanggal lalu id; dibuktikan lewat **uji upgrade dari data lama** (D-32), bukan install bersih.
- [ ] No. transaksi tampil di detail transaksi (baris pertama, bisa disalin) dan sebagai teks kecil di daftar; tidak boleh mengalahkan nominal secara visual.
- [ ] Nomor referensi bank dipakai apa adanya bila ada; aplikasi **tidak pernah** menimpanya dengan nomor buatannya sendiri.
- [ ] Keduanya bisa dicari lewat F17, dan keduanya **tidak** dipakai untuk dedup (D-12 tetap satu-satunya aturan).
- [ ] Kontrak backend memuat kolom nomor transaksi; tersalin ke Sheet dan kembali tanpa berubah.
- [ ] Konflik nomor saat sinkronisasi (dua HP membuat nomor sama) **tidak boleh menghilangkan transaksi**: nomor lokal dipertahankan dan bentrokan dicatat di `audit_log`, transaksi kedua tetap tampil.

**Status:** belum dikode. Menyentuh skema → migrasi baru + uji upgrade D-32. Spec visual: UI Designer (baris nomor di detail + daftar), **gaya v2** `SPEC-UI-v2.md` §3.1/§3.2.

> **Urutan paket UI v2 (D-66):** F18 nomor transaksi **tetap lebih dulu** — baris v2 menampilkan nomor, jadi mengerjakan UI v2 sebelum nomor ada berarti baris itu diubah dua kali. Sesudah F18: F19 U1 → U2 → U3 → U4 → U5 → U6 → U7 → U8.

---

### F19 — Paket UI v2 "cockpit": satu angka utama per layar, sisanya saat diketuk
**Kenapa penting:** owner (28 Nov) menyebut UI sekarang **"sangat tidak nyaman di semua halaman"**. Mockup v21 menang pada kelengkapan, kalah pada kepadatan: satu layar menampilkan banyak label, chip, dan legenda sekaligus, sehingga angka yang dicari keluarga tenggelam. Bagi keluarga, satu-satunya angka yang layak jadi judul di beranda adalah **sisa kas**; sisanya pertanyaan lanjutan yang hanya perlu muncul kalau ditanya.

**Cerita:** Sebagai anggota, saya ingin tiap layar hanya menampilkan angka inti dengan satu judul, dan bisa mengetuk angka mana pun untuk melihat asal-usulnya (rumus + transaksi penyusun), supaya saya tahu sisa kas tanpa membaca banyak label dan tetap bisa membuktikan angkanya.

**Sumber tampilan:** `Shared/Nyatet-Mockup-v2/SPEC-UI-v2.md` (prinsip, token, 11 layar, peta zona, dashboard, gaya chart) + `mockup-nyatet-v2.html` + PNG per layar. Menggantikan `UI-SPEC-Rekap-Keuangan-Keluarga.md` **hanya untuk layar yang tercantum di D-65**.

**Kriteria terima bersama (berlaku di semua cerita di bawah):**
- [ ] Normal tanpa warna: amber hanya budget 80–99%, merah hanya ≥100% atau saldo negatif, dan **selalu** disertai panah + persen/angka (D-14). **Hijau tidak dipakai** untuk makna "masuk" (sementara, D-67).
- [ ] Setiap `IconButton` punya `tooltip`; setiap target ketuk **≥48dp** pada 360dp; tidak ada kontrol terpotong (D-28).
- [ ] Tidak ada paragraf penjelasan, legenda teks, tips, skor, atau kesimpulan di layar (kecuali legenda mini chart §9.1 yang diputuskan di D-67).
- [ ] Satu komponen input tanggal bersama dipakai semua layar; tidak ada `showDatePicker` mentah.
- [ ] Layout stabil: skeleton setinggi kartu asli, tidak ada konten melompat saat data masuk.
- [ ] Format tanggal `28 Nov 2026 09:41` (24 jam); rupiah lengkap `Rp 1.250.000` di daftar, ringkas `12,5 jt`/`860 rb` hanya di tile.
- [ ] Satu hero per layar (26sp bold, angka tabular); tidak ada dua angka bersaing sebagai judul.
- [ ] **Label periode seragam `Nov 2026 ▾`** di Beranda, Transaksi, dan Dashboard — bukan `1 Nov 2026`/`6 Nov 2026`; tanggal contoh harus valid (D-70 butir 7).
- [ ] **Kontras lolos WCAG:** teks tag amber memakai `#7A5200` di `#FFEFCF` (**6,1:1**), garis kontrol memakai `#767680` (≥3:1, bukan `#C6C5D0` = 1,71:1), label chart memakai `#46464F` (9,34:1) (D-70 butir 6).
- [ ] **Papan state wajib ada sebelum U2 dikode:** kosong (berisi periode/nama data + aksi), memuat (skeleton setinggi kartu), error (bagian gagal saja, konteks tetap — D-30), offline (banner + aksi), dan role anak read-only. **Mode gelap tidak dikerjakan dulu (D-73).**

**U1 — Fondasi: token v2, `NumberSourceSheet`, komponen tanggal**
- [ ] Token v2 (primary `#39579C`, surface `#FFFFFF`, divider `#ECECF4`, amber `#9A6700`/`#FFEFCF`, teks tag amber `#7A5200`, red `#BA1A1A`/`#FFDAD6`, garis kontrol `#767680`, radius 16) dipakai lewat satu kelas tema, bukan warna harfiah di layar. **Hanya tema terang (D-73).**
- [ ] **Papan state** (satu file/widget contoh) berisi 6 keadaan di atas, dipakai ulang tiap layar; skeleton setinggi kartu asli sehingga tidak ada konten melompat.
- [ ] Setiap target ketuk **≥48dp**, item bottom nav **≥56dp**, termasuk segmented, ikon AppBar, tombol tonal, dan tombol keypad; diukur di perangkat, bukan hanya di mockup.
- [ ] Setiap `IconButton` punya `tooltip` yang juga terbaca TalkBack.
- [ ] `NumberSourceSheet` dipakai minimal oleh **3 angka berbeda** (Sisa kas, Terpakai, satu baris alokasi): judul `angka · periode`, nilai, kotak rumus dengan angka sebenarnya, `N transaksi · rentang tanggal`, 5 transaksi teratas, tombol `Buka di Transaksi` yang membawa filter sama.
- [ ] 1 ketuk angka = sheet asal-usul; **tekan lama** = lompat ke tempat angka itu diedit (mis. dialog atur alokasi). Keduanya bisa dibedakan di perangkat.
- [ ] Sheet tidak menampilkan angka yang berbeda dari angka yang diketuk; kalau periode berubah saat sheet terbuka, sheet ikut periode yang sama (uji ganti bulan saat sheet terbuka).
- [ ] Komponen tanggal bersama: satu widget, format sama, dipakai minimal 2 layar; keyboard sistem tidak muncul untuk input tanggal.

**U2 — Beranda cockpit (termasuk Detail transaksi sebagai ujung drill)**
- [ ] Sisa kas = **satu-satunya hero**; 3 tile keranjang (Masuk/Terpakai/Disisihkan) nominal ringkas; tidak ada TextField cari besar di beranda (cari lewat ikon ⌕, F17).
- [ ] **5 info tanpa scroll** di 360×760: sisa kas + 3 tile + minimal 1 baris alokasi/tujuan (janji F8 dipertahankan).
- [ ] Banner draf **hanya bila draf > 0**; uji dua keadaan (0 draf → banner tidak ada; 3 draf → banner ada dan membuka antrean draf).
- [ ] Kartu "Alokasi perlu perhatian": maks 3 baris, hanya yang ≥80%, urut rasio terpakai/alokasi menurun, baris bawah `N kategori lain normal`, `Semua ›` membuka tab Alokasi.
- [ ] Kartu Tujuan: maks 2 baris, `%` + kekurangan; `✓ tercapai` tanpa bar merah.
- [ ] Tile → daftar transaksi keranjang itu; hero/ⓘ → sheet asal-usul; baris alokasi/tujuan → detail; FAB `+ Catat` **hanya di Beranda** (sementara, D-67).
- [ ] Detail transaksi: bar `Edit`/`Hapus` **freeze di bawah**, **baris pertama nomor transaksi `NYT-YYMMDD-NNN` (bisa disalin) dan `No. referensi` hanya bila terisi** (F18, tidak pernah tertukar), thumbnail nota bila ada, jejak audit; kembali mengembalikan posisi gulir layar asal.

**U3 — Catat (quick add v2)**
- [ ] Nominal besar di tengah + baris sisa alokasi kategori terpilih (merah + ▼ bila negatif).
- [ ] Keypad angka sendiri (1–9, 0, 00, 000, ⌫, koma) + `Simpan` tinggi 2 baris; **keyboard sistem tidak muncul** (dibuktikan di perangkat/emulator).
- [ ] Tiap tombol keypad **≥48dp**; **area field bisa digulir** dan keypad + `Simpan` tetap freeze; diuji pada text scale **1.0 dan 1.3** tanpa memotong tombol (D-70 butir 5).
- [ ] Grid 4×2 kategori tersering 30 hari + `Lainnya` → pemilih kategori penuh; kategori yang tidak muncul tetap bisa dipilih.
- [ ] Segmented ▼ Keluar / ▲ Masuk / ⇄ Transfer; tanggal + anggota default sekarang + saya; catatan opsional.
- [ ] Buka → simpan ≤ **3 ketuk + angka** (D-18) untuk pengeluaran biasa; dihitung di uji.
- [ ] Tombol `📷 Foto nota` **selalu terlihat** (AppBar), membuka layar hasil baca nota (U4).

**U4 — Hasil baca nota (OCR)** — bergantung pada F5
- [ ] Field terisi otomatis dan bisa diedit: nominal (**baris TOTAL/JUMLAH/GRAND TOTAL, bukan TUNAI/KEMBALI**), tanggal, merchant, kategori (tebakan dari riwayat merchant sama; kosong bila belum pernah).
- [ ] Field tak terbaca = latar amber + `▲` + `belum dipilih`/`tidak terbaca`, tanpa teks penjelasan lain; **field keyakinan <85% wajib disentuh sebelum `Simpan` aktif** (D-29), dan keadaan itu tergambar di spec/mockup.
- [ ] **OCR gagal total punya state sendiri**: `tidak terbaca` + dua aksi (foto ulang / isi manual), tidak menyimpan transaksi kosong dan tidak menyembunyikan hasil sebagian (D-43).
- [ ] Simpan → `source = ocr`, foto disimpan lokal + diunggah saat sync (`receipt_url`), kategori kosong → antrean draf.
- [ ] OCR gagal total **tidak** menyimpan transaksi kosong dan tidak menyembunyikan hasil sebagian (D-43).
- [ ] `N item terbaca · Lihat ›`; foto dikompres ≤1600px; thumbnail terlihat di detail transaksi.

**U5 — Transaksi (v2 + F17 cari)**
- [ ] **Satu baris ringkasan filter + tombol `Filter · N`** (D-64c, D-68): tidak ada deretan chip dan tidak ada panel filter kedua.
- [ ] Baris ringkasan hasil: `N transaksi` kiri, `▲ x · ▼ y` kanan; ketuk = sheet asal-usul.
- [ ] Daftar dikelompokkan per hari dengan header **sticky** `Hari ini, 28 Nov` / `Kemarin, 27 Nov` / `26 Nov` + total harian.
- [ ] Baris: ikon kategori 32dp, judul, sub `Kategori · Anggota · jam · sumber` (sumber hanya bila bukan manual), **nomor transaksi sebagai teks kecil**, nominal kanan dengan penanda ▲ ▼ ◆ ⇄, warna netral.
- [ ] Cari (F17/D-59) ada di AppBar, koma = AND, ringkasan kata satu baris, 0 hasil punya jalan `Cari di semua` → L20 dan kembali dengan state utuh.
- [ ] Posisi gulir per tab dipertahankan (`IndexedStack`); 200 transaksi **<1 detik** (Q-07).

**U6 — Alokasi**
- [ ] Kartu atas `Masuk Rp …` + bar bertumpuk (alokasi primary, tujuan primary 50%, belum kosong) + label 3 bagian + `Salin dari <bulan lalu>`.
- [ ] Daftar kategori urut rasio terpakai/alokasi menurun; baris: nama, tag hanya ≥80%, `terpakai / alokasi`, bar, `Sisa Rp …`/`Lewat Rp …`.
- [ ] Ketuk baris = sheet asal-usul; tekan lama = dialog atur alokasi; setelah dialog simpan, angka berubah tanpa perlu buka ulang layar.
- [ ] Total alokasi tidak boleh melebihi masuk tanpa peringatan eksplisit; `belum dialokasikan` mengikuti D-19.

**U7 — Tujuan**
- [ ] Kartu ringkas `Terkumpul / dari target / N tujuan`; tiap kartu: nama, tenggat, `terkumpul / target`, %, bar **netral**, `Kurang Rp X · perlu Rp Y/bln`.
- [ ] `perlu/bln = kurang ÷ sisa bulan sampai tenggat (min 1)`; uji 1 tujuan yang tenggatnya bulan ini → pembagi 1, bukan 0.
- [ ] `◆ Setor` hanya muncul untuk role yang boleh (D-20/D-23); tercapai → `✓ tercapai` tanpa tombol.

**U8 — Dashboard + Level drill (menggabungkan F16)**
- [ ] Masuk lewat ikon 📊 di Beranda (D-67/D-68); segmented `Tahun | Bulan | Minggu | Hari` diingat; baris `‹ Nov 2026 · N transaksi ›`.
- [ ] 4 keranjang 2×2 nominal penuh + baris pembanding eksplisit (`vs Okt 2026: Terpakai ▼ Rp 320.000`).
- [ ] Grafik: Tahun 12 bar (J F M A M J J A S O N D), Bulan 4–5 blok 7 hari, Minggu 7 (Sen–Min), Hari mengikuti **D-71**: tanpa bar jam, dengan daftar transaksi diurutkan per jam. Satu bar = bayangan masuk ↑ + bayangan keluar ↓ + bar balance di tengah (merah hanya bila <0).
- [ ] Area ketuk chart = **lebar kolom penuh × tinggi area chart** (Tahun 12 kolom ≈ 30dp), bukan lebar bar 13–27px; tiap bar bisa dipilih dengan TalkBack dan nilainya muncul di baris angka bawah chart. Pengecualian lebar 48dp untuk Tahun dicatat di D-70 butir 4.
- [ ] **Konsistensi angka wajib dites:** jumlah bayangan masuk semua bar = tile Masuk; jumlah bayangan keluar = Terpakai + Disisihkan; jumlah balance = Sisa kas periode. Beda = bug.
- [ ] `Lihat per` = satu kontrol (Anggota/Kategori/Pemasukan/Pengeluaran/Arus kas), bukan chip (D-64); total baris Pengeluaran = tile Terpakai, Pemasukan = tile Masuk.
- [ ] Level drill: breadcrumb tahun penuh + ringkasan `N transaksi · ▲ · ▼ · ◆` + `Filter · N`; header hari sticky dengan total harian; baris memuat nomor transaksi kecil.
- [ ] Jalur Beranda → 📊 → baris grup → baris transaksi → detail = **3 ketuk ke detail** (D-58); breadcrumb kembali mengembalikan filter + posisi gulir.
- [ ] Hari tanpa transaksi = keadaan kosong berisi periodenya + tombol pindah periode (bukan `0 transaksi · Rp 0`, dan bukan layar kosong).

**U9 — Login Google & setup keluarga (pintu masuk, wajib sebelum U2 dipakai orang)**
- [ ] Layar login bergaya v2: satu hero = tombol **`Masuk dengan Google`** (≥48dp, selebar layar), satu kalimat nilai (bukan paragraf), satu baris `Data disimpan di Google Sheet keluarga Anda`. Ikon/logo boleh, tapi tidak boleh ada dua ajakan bersaing.
- [ ] Scope OAuth **hanya email & profile**; tidak ada tombol login lain (bukan email/sandi) dan tidak ada pemilih role di layar ini.
- [ ] Setup keluarga dipangkas dari 3 langkah (L1) menjadi **2**: (1) nama keluarga, (2) buat buku. Langkah "peran saya" dibuang karena hanya menampilkan `admin` yang dibaca server — kartu read-only itu menambah satu ketukan tanpa keputusan apa pun (D-74).
- [ ] `Buat buku keluarga` idempoten: ditekan dua kali / dibuka ulang tidak membuat buku kedua; server mengembalikan `created:false` dan aplikasi menampilkan buku yang sama.
- [ ] Lima state wajib: kosong (nama kosong → tombol nonaktif), memuat (`Membuat buku keluarga…`), error (alasan server apa adanya + `Coba lagi` + `Keluar`), sukses (nama keluarga + baris `Google Sheet` + `Masuk ke beranda`), offline (tidak mencoba membuat buku sendiri).
- [ ] Sesi berakhir (`UNAUTHENTICATED`) punya layar sendiri: **draf yang belum tersinkron tidak boleh hilang**, jumlah draf terlihat, tombol `Masuk lagi dengan Google`.
- [ ] Status akses anggota (menunggu diaktifkan / dicabut / belum terhubung) memakai kalimat berbeda per keadaan, bukan satu layar error generik.

**U10 — Status & sambungan Google Sheet (layar yang belum ada sama sekali)**
- [ ] Baris **`Google Sheet`** di Pengaturan: nama buku keluarga, status koneksi, waktu sinkron terakhir. Status: `Tersambung` (netral), `Terputus`/`Butuh izin` (amber + panah, bukan hijau), `Belum terhubung` (netral + aksi).
- [ ] Aksi: `Buka Sheet` (membuka browser, `ACTION_VIEW`), `Salin tautan`, dan `Sambungkan ulang` yang menjalankan alur izin Google sekali lagi. Tidak ada token, `client_id`, atau URL mentah yang ditampilkan.
- [ ] Saat sinkron gagal, **banner di Beranda** menyebut sebab yang bisa dimengerti (`Izin Google Sheet dicabut` / `Sedang offline`, bukan kode error), dengan aksi `Perbaiki` → U10 dan `Tutup`; banner hilang sendiri setelah sinkron sukses.
- [ ] Data tetap bisa dicatat saat terputus (draf di HP), dan jumlah draf tertunda terlihat di baris itu — bukan hanya di banner.
- [ ] Tidak ada layar "integrasi" terpisah berisi penjelasan panjang: satu baris status + satu panel aksi. Alasannya sederhana: yang ditanyakan keluarga cuma "data saya masuk ke Sheet mana, dan sudah tersimpan atau belum".
- [ ] Pengujian wajib menyertakan tiga keadaan nyata: tersambung, izin dicabut, offline — karena inilah tiga hal yang membuat orang kehilangan kepercayaan pada rekap.

**Status:** belum dikode. Tampilan: `SPEC-UI-v2.md` (Claude). Review UI Designer: tugas terpisah. Urutan kerja: lihat D-66. Bergantung pada F18 (nomor) untuk U2/U5/U8, F17 untuk U5, F5 untuk U4. **U9/U10 baru masuk 28 Nov (D-74)**; desainnya dikerjakan UI Designer lebih dulu, kodenya menunggu F1 siap (D-39).

---

### F9 — Kepatuhan Google Play & privasi (persiapan rilis)
**Kenapa penting:** risiko review terbesar ada di akses notifikasi; tanpa ini rilis tertunda.

**Cerita:** Sebagai publisher, aplikasi memenuhi syarat Google Play untuk akses notifikasi & Data Safety.

**Kriteria terima:**
- [ ] **Prominent disclosure** (layar khusus) tampil sebelum meminta izin akses notifikasi: menjelaskan data yang dibaca (hanya 12 aplikasi), tujuannya, dan ke mana disimpan (Sheet keluarga).
- [ ] Formulir Data Safety: deklarasi info keuangan, email, foto; tanpa berbagi pihak ketiga; enkripsi saat dikirim; bisa dihapus atas permintaan user.
- [ ] Play Console: deklarasi fitur keuangan "pencatatan keuangan pribadi".
- [ ] Kebijakan privasi dipublikasikan di URL publik dan ditautkan dari aplikasi.
- [ ] Tidak memakai foreground service untuk listener notifikasi; sinkronisasi pakai workmanager (aman dari batasan Android 14+).
- [ ] Rencana closed testing: ≥12 tester selama 14 hari — **hanya pada build yang punya akun + hapus akun (D-44)**; kalau belum, 27 Jan dipakai internal testing.
- [ ] **Tautan privasi & hapus data: satu perilaku, tanpa flag (D-45).** URL kosong sampai halaman terbit → baris **nonaktif + alasan tertulis**; saat URL diisi → baris aktif membuka **browser** (`ACTION_VIEW`). Tidak ada layar in-app "Halaman belum terbit" dan tidak ada `--dart-define` khusus. Jalur aktif diuji unit dengan launcher yang di-inject.
- [ ] **Status uji 27 Nov (build 0752):** P3 gagal — baris Kebijakan privasi membuka halaman in-app "Halaman belum terbit", activity tetap `MainActivity`, tidak ada Intent browser. Perbaikan mengikuti **D-45** (baris nonaktif sampai URL terbit; tanpa flag). Instruksi PM sebelumnya yang memakai flag `LINKS_LIVE` **ditarik** karena bertabrakan dengan D-45.
- [ ] **Status 27 Nov 08:35 — perbaikan P3 selesai di kode, menunggu uji perangkat.** Commit `8c956a8`: `kLinksLive`/`linksLiveProvider`/`kLinksPendingMessage` dihapus, `AppLinks.privacyPolicy`/`deleteData` jadi string kosong, baris nonaktif beralasan di Pengaturan, layar `legal_placeholder_screen.dart` dihapus. Uji unit: URL kosong → disabled; URL contoh → `openBrowser` + launcher dipanggil dengan URI itu; baris nonaktif → 0 panggilan launcher. Artefak 0831 (vc 2): sideload `f2196295ea03e4372b4427d3fb8354fd83432ece129f604dab9e8cfcdb90d07d`, play `b36f47835bdbc7923f89353340c42885cfabe6c3611867c37523599d7cbf5714`. **LULUS di perangkat 27 Nov 18:32** (QA, artefak 0831, hash diverifikasi dari `base.apk` terpasang): "Kebijakan privasi / Halaman belum terbit" dan "Hapus data akun / Halaman belum terbit", keduanya `enabled=false clickable=false`; diketuk → tetap `MainActivity`, logcat 0 baris ACTION_VIEW/browser; layar in-app lama hilang. Jalur URL terisi tetap hanya diuji unit.

---

## Jalur Distribusi GitHub (REL-01…REL-05)

**Kenapa bagian ini ada:** sebelum ini APK tidak bisa dilacak ke commit, dan tidak ada cara keluarga memasang versi baru tanpa kabel USB. Dua hal itu membuat "aplikasi yang dipakai keluarga" belum mungkin. Urutan kerja: REL-01 → REL-05 → REL-02 → REL-03 → REL-04.

### REL-01 — Repo GitHub publik + CI yang membuktikan build
**Kenapa penting:** tanpa remote, tidak ada PR, tidak ada tag, tidak ada unduhan — semua cerita lain di bagian ini bergantung pada ini.

**Cerita:** Sebagai pemilik produk, semua commit Nyatet tersimpan di repo GitHub publik yang setiap perubahannya otomatis diuji.

**Kriteria terima:**
- [ ] Repo `dwikyfarid/nyatet` **publik** ada; `origin` terpasang di repo lokal; `git ls-remote origin main` mengembalikan commit yang sama dengan lokal.
- [ ] Workflow `ci.yml` jalan pada setiap push dan PR: `flutter analyze`, `flutter test`, lalu build **per flavor** (`--flavor sideload -t lib/main_sideload.dart`, `--flavor play -t lib/main_play.dart`); artefak APK bisa diunduh dari halaman run.
- [ ] **Status 27 Nov 08:30: LULUS.** Rilis Android memperbaiki `ci.yml` (deteksi flavor → build dua flavor dengan `-t`, unggah dua APK, langkah build tetap ada) dan `release-pr.yml` (penyebab gagal 8 detik: `GITHUB_TOKEN` tanpa izin `contents` untuk auto-merge + auto-merge dipasang pada PR manusia). Run 45920353036 hijau 7m20s, artefak `nyatet-debug-apk` berisi dua APK; `gh pr checks 2` = ci pass + usul-rilis pass, PR #2 CLEAN (head `81405ce`). Branch protection tetap: `ci` required, push langsung ditolak (GH006).
- [ ] CI selesai ≤15 menit; status merah memblokir merge ke `main` (branch protection: required check `ci`).
- [ ] `.gitignore` menolak `*.jks`, `*.keystore`, `key.properties`, `google-services.json`, dan file data keluarga; tidak ada satu pun kunci/token di riwayat repo.

### REL-02 — Otomasi rilis: naik versi → PR → auto-merge → tag → GitHub Release
**Kenapa penting:** ini permintaan owner: setiap naik versi, PR dan merge berjalan sendiri tanpa kerja manual.

**Cerita:** Sebagai pemilik produk, ketika versi aplikasi dinaikkan, PR rilis terbuka dan merge sendiri setelah CI hijau, lalu tag dan Release berisi APK muncul.

**Kriteria terima:**
- [ ] **Definisi "naik versi":** nilai `version:` di `pubspec.yaml` berubah (format `x.y.z+build`; `build` = versionCode Android). Tidak ada penanda lain yang dihitung.
- [ ] Branch yang menaikkan versi dan CI-nya hijau → workflow membuka PR ke `main` berjudul `release: vX.Y.Z+build` bila belum ada, lalu **auto-merge (squash)** aktif; merge hanya terjadi bila check `ci` lulus. CI merah = PR tetap terbuka, tidak ada tag.
- [ ] Setelah merge ke `main`: tag annotated `vX.Y.Z` dibuat **hanya** bila nilai versi di commit itu memang bertambah dibanding tag terakhir; tag tidak dibuat dua kali.
- [ ] GitHub Release berisi aset `nyatet-vX.Y.Z.apk` (rilis signed) + catatan rilis dari bagian teratas `CHANGELOG.md`.
- [ ] Bila build APK rilis gagal, tidak ada tag dan tidak ada Release; run ditandai gagal dengan pesan yang menyebut penyebabnya.
- [ ] Tidak ada jalur lain ke `main`: merge hanya lewat PR (branch protection), commit langsung ke `main` ditolak.
- [ ] **Satu versi untuk semua flavor:** `versionName`/`versionCode` dibaca dari `pubspec.yaml` untuk sideload **dan** play. Tidak boleh ada flavor yang menaikkan `versionCode` sendiri — bukti 26 Nov: sideload `0.1.0 (1)` vs play `0.1.0 (2)` dalam satu commit. Dua build dengan nomor berbeda = dua "rilis" yang tidak bisa dilacak.
- [ ] **Status 27 Nov 19:07: jalur manual terbukti, otomasi belum.** PR #2 di-merge squash ke `main` = `7de54d1` (vc tetap 2), lalu Rilis membangun manual dari commit itu: AAB `sha256 546c68af…8514`, APK sideload `sha256 62009501…6e47`, keduanya `CN=Nyatet Upload` (`2a2e77c1…987d`); `bundletool validate` exit 0, `apksigner` "Verifies". Tag/Release tidak dibuat karena run otomatis gagal tanpa secret. **Sisa: 4 secret Actions** (hanya owner) supaya jalur otomatis bisa jalan pertama kali.

### REL-03 — Cek update di aplikasi (build sideload)
**Kenapa penting:** keluarga tidak punya Play Store untuk aplikasi ini sampai rilis; cara memasang versi baru harus ada di dalam aplikasi.

**Cerita:** Sebagai anggota keluarga, aplikasi memberi tahu saya kalau ada versi baru di GitHub, dan saya bisa memasangnya dari aplikasi.

**Kriteria terima:**
- [ ] Di Pengaturan ada baris "Versi aplikasi" berisi versionName + versionCode terpasang, tombol **"Cek update sekarang"**, dan "Terakhir dicek: <waktu>".
- [ ] Cek otomatis maksimal **1×/24 jam** saat aplikasi dibuka; tidak memblokir UI dan tidak jalan saat offline.
- [ ] Sumber: GitHub Releases API repo publik `dwikyfarid/nyatet` (HTTPS). Versi dibandingkan dengan **versionCode**; bila aset tidak menyediakan, pakai versionName.
- [ ] Bila ada versi lebih baru: dialog berisi versi baru, ukuran file, ≤3 baris catatan rilis, tombol **"Unduh & pasang"** dan **"Nanti"**. "Nanti" menutup dialog dan tidak menanyakan lagi sampai 24 jam berikutnya.
- [ ] Unduh APK ke cache; **verifikasi sebelum memasang:** ukuran file sama dengan `size` aset, nama paket `com.nyatet.nyatet`, dan **sertifikat tanda tangan sama** dengan APK yang terpasang. Beda → unduhan ditolak dengan pesan jelas ("APK tidak cocok dengan aplikasi ini"), file dihapus.
- [ ] Pemasangan lewat intent pemasangan Android dengan panduan izin "Instal aplikasi tak dikenal"; **tidak pernah memasang tanpa persetujuan user** di layar pemasangan sistem.
- [ ] Offline / gagal jaringan / rate limit GitHub → pesan "Tidak bisa cek update" + tombol coba lagi; tidak crash, tidak menghalangi pemakaian.
- [ ] Tidak ada token, kunci, atau kredensial apa pun di aplikasi maupun repo untuk fitur ini (repo publik, cukup tanpa autentikasi).

### REL-04 — Build Play Store tanpa fitur update GitHub
**Kenapa penting:** Play melarang aplikasi yang dipasang dari Play memperbarui dirinya di luar Play; fitur ini tidak boleh ikut ke jalur Play.

**Cerita:** Sebagai publisher, build Play bersih dari mekanisme update mandiri sehingga rilis tidak melanggar kebijakan.

**Kriteria terima:**
- [ ] Dua build target: `sideload` (memuat REL-03) dan `play` (tanpa REL-03).
- [ ] QA pada build `play`: tidak ada baris "Cek update sekarang" di Pengaturan, dan log tidak memuat permintaan ke `api.github.com` selama 10 menit pemakaian.
- [ ] Build `play` memakai versionCode yang sama dengan build `sideload` pada versi yang sama, dan ditandatangani untuk jalur Play.

**Status uji 27 Nov 00:05: GAGAL — regresi.** Di build play 23:38 (sha `e4f5b3ae…`, vc 2) baris "Cek update sekarang" **muncul lagi** dan cek otomatis berjalan ("Terakhir dicek 23:47" sesaat setelah `pm clear`), padahal build play 23:18 bersih. Artinya pemisahan flavor patah saat build ulang, tepat pada hal yang bisa membuat Play menolak aplikasi. Uji ulang wajib di build play berikutnya, termasuk pantau `api.github.com` selama 10 menit.

**Akar masalah (dev, 27 Nov 00:58):** bukan Gradle — `flutter build apk --debug` tanpa `-t` membangun kedua flavor dari `lib/main.dart` (cek update aktif) lalu menimpa `app-play-debug.apk`. Perbaikan: `tooling/build_all.sh` selalu memakai `-t lib/main_sideload.dart` / `-t lib/main_play.dart`; konstanta `kUpdateCheckerEnabled` + `kDistribution` per entrypoint dengan uji pengunci; aplikasi mencetak `Nyatet distribution=play|sideload updateChecker=true|false` di logcat. **LULUS di build 0752** (QA: 0 elemen cek update, logcat `distribution=play` + `updateChecker=false`). Aturan tetap: setiap build wajib lewat `tooling/build_all.sh`, dan laporan QA wajib menyebut hash + baris logcat distribusi.

### REL-05 — Kunci tanda tangan rilis stabil
**Kenapa penting:** update hanya bisa dipasang di atas versi lama bila kuncinya sama; kalau kunci berubah, keluarga harus uninstall dan data lokal hilang.

**Cerita:** Sebagai publisher, setiap APK rilis ditandatangani kunci yang sama dan kuncinya tidak pernah bocor.

**Kriteria terima:**
- [ ] Keystore rilis ada di luar repo + GitHub Secrets; `key.properties` dibuat saat CI, tidak di-commit.
- [ ] APK `vX` dan `vX+1` ditandatangani kunci yang sama (sidik sertifikat sama); uji: pasang `vX+1` di atas `vX` tanpa uninstall → berhasil, data lokal utuh.
- [ ] Aset APK di GitHub Release = file yang lolos QA (SHA-256 dicatat di catatan rilis).
- [ ] Lokasi keystore + kata sandinya diserahkan ke owner sekali lewat chat pribadi (bukan di repo/backlog).
- [ ] **Prasyarat otomasi (27 Nov): 4 secret Actions belum terpasang** — `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`. Tanpa itu rilis APK signed tidak jalan saat PR rilis di-merge. Token `gh` milik Rilis ditolak 403 ke Actions secrets, jadi jalurnya: **owner menjalankan `Shared/Nyatet-Rilis/scripts/set-github-secrets.sh`** (keystore ada di laptop owner), atau Rilis membangun + mengunggah APK manual sampai secret terpasang.

---

## Prinsip UI/UX Wajib (UX-01…UX-19)
Berlaku untuk **semua layar**. Ini kontrak antara PM, UI Designer, Flutter Dev, dan QA — bukan saran. Cara cek ditulis supaya QA bisa lulus/gagal tanpa debat rasa. Detail visual (warna, spacing, komponen) tetap milik UI Designer.

| ID | Prinsip | Jadi apa di Nyatet | Cara QA cek |
|---|---|---|---|
| UX-01 | Psychology of colors | Warna semantik tetap: hijau hanya dana masuk/dalam alokasi, amber ≥80% budget, merah ≥100%; tak ada warna dekoratif yang bisa disalahartikan | Tiap warna semantik punya teks/panah pendamping (aturannya D-11); audit warna per layar |
| UX-02 | Form panjang → langkah + progres | **Ambang:** form dengan **>7 field wajib dipecah** jadi ≤3 langkah dengan "Langkah 2 dari 3". Form ≤6 kontrol (input transaksi cepat) tetap **satu layar** (D-18) | Tidak ada layar >7 field sekaligus; setiap stepper punya penanda progres |
| UX-03 | Bisa ketik cari **dan** scroll | Semua daftar (transaksi, kategori, anggota) punya kolom cari di atas dan tetap bisa digulir | Uji 200 transaksi: cari <1 detik, hasil menyempit, scroll tetap jalan saat filter aktif |
| UX-04 | Input mask | Nominal otomatis jadi format Rupiah (`45.800`), tanggal pakai pemilih, tidak bisa simpan nominal kosong/nol | Ketik `45800` → tampil `45.800`; huruf ditolak; simpan tanpa nominal diblokir |
| UX-05 | Teks tombol jelas & actionable | Tombol pakai kata kerja + objek: "Simpan transaksi", "Tambahkan ke tujuan" | Tidak ada tombol "OK", "Ya", "Submit", "Lanjut" tanpa konteks |
| UX-06 | Spasi mengelompokkan | Jarak dalam satu grup < jarak antar-grup | Ukur di mockup & app: rasio jarak antar-grup ≥2× jarak dalam grup |
| UX-07 | Hindari super minimal | Tiap layar punya konteks: judul, total/status, dan umpan balik — bukan cuma field kosong | Tidak ada layar tanpa judul/konteks; layar kosong pun punya penjelasan + aksi |
| UX-08 | Navigasi pendek & manis | Maks 4 tujuan bottom nav; beranda → transaksi tersimpan **≤2 ketuk** lewat quick-add (D-18) | Hitung ketuk: tap "Tambah" → isi nominal → tap "Simpan" = 2 ketuk (mengetik tidak dihitung ketuk); kedalaman ≤2 |
| UX-09 | Hick's law | Maks 7 pilihan per grup keputusan (kategori, anggota, aksi); sisanya di "Lainnya" | Hitung target yang bisa diketuk dalam satu grup; >7 = gagal |
| UX-10 | Aesthetic-usability effect | Satu set komponen, tipografi, radius, ikon di seluruh app | Tidak ada dua gaya tombol/kartu berbeda antar layar |
| UX-11 | Fitts's law | Aksi utama besar & dekat jempol | Target ketuk ≥48dp; aksi utama di sepertiga bawah layar |
| UX-12 | Jakob's law | Pakai pola Android yang dikenal: bottom nav, tombol tambah, pull-to-refresh, back sistem | Back sistem berfungsi di semua layar tanpa keluar app |
| UX-13 | Goal gradient | Progres terlihat: "3 dari 5 draf dikonfirmasi", "Langkah 2 dari 3", bar alokasi | Setiap alur multi-langkah menampilkan kemajuan |
| UX-14 | Von Restorff | Satu elemen terpenting menonjol per layar (sisa dana / draf baru), sisanya tenang | Tiap layar punya ≤1 aksen kuat |
| UX-15 | Law of proximity | Label menempel ke field-nya; grup berbeda dipisah ruang/pembatas | Cek jarak label–field < jarak field–field berikutnya |
| UX-16 | Peak-end rule | Akhir alur terasa berhasil & informatif: "Tersimpan — sisa bulan ini Rp X" | Tiap simpan/hapus punya umpan balik berisi angka berguna, bukan toast generik |
| UX-17 | Miller's law | Info dipecah 5±2 potong; angka utama maks 5 kartu per layar, rincian di baliknya | Hitung kartu/angka utama per layar; >5 tanpa pengelompokan = gagal |
| UX-18 | Law of similarity | Elemen sejenis tampil sama, beda fungsi tampil beda; ikon kategori konsisten (D-11 no.6) | Semua kartu transaksi berstruktur sama; ikon kategori sesuai daftar |
| UX-19 | Cockpit | Beranda = cockpit: semua kebutuhan sekali lihat, satu aksi utama, drill-down ke transaksi | Tanpa scroll di layar 6" terlihat 5 info + 1 CTA; 3 ketuk sampai detail transaksi |

---

## Keputusan Produk (Decision Log)

### D-01 — Nama aplikasi
- **Keputusan:** **Nyatet**.

### D-02 — Stack, arsitektur, & kepemilikan pengerjaan
- **Keputusan:** Flutter (Android); database lokal drift (SQLite); state Riverpod; grafik fl_chart; login google_sign_in; notifikasi notification_listener_service + Kotlin; OCR google_mlkit_text_recognition; sinkronisasi workmanager; backend Google Apps Script Web App + LockService. Data lokal dulu, lalu sinkron ke Sheet.
- **Keputusan owner (Q-01, Q-02):** Android Dev mengerjakan Flutter **dan** backend Apps Script (tidak ada agen backend terpisah).

### D-03 — Role & hak akses (ditegakkan di server)
- **Admin (Bapak/Ibu):** lihat semua transaksi; buat ya; edit semua; hapus semua (soft delete); dashboard keluarga penuh; kelola kategori & budget ya; undang/keluarkan anggota ya.
- **Anggota (Anak):** lihat transaksi milik sendiri; buat ya; edit milik sendiri maks 7 hari sejak dibuat; hapus tidak; dashboard hanya ringkasan miliknya; kelola kategori/budget tidak; undang/keluarkan tidak.
- Hak akses diatur per **role**, bukan per orang; ditegakkan server, bukan hanya disembunyikan di UI.

### D-04 — Penghapusan
- **Keputusan:** selalu soft delete (`is_deleted = TRUE`); baris tidak pernah dihapus permanen dari Sheet.

### D-05 — Batas edit anak
- **Keputusan:** 7 hari sejak dibuat (sudah dikonfirmasi di PRD).

### D-06 — Parsing notifikasi
- **Keputusan:** pola regex di tab `config_parser` (bukan di kode); field: nominal, arah, merchant/pengirim, 4 digit rekening, waktu; dedup dasar pakai hash sumber+nominal+waktu (per menit), duplikat dalam 2 menit; transfer antar-rekening = `type transfer`, tidak dihitung masuk/keluar; gagal parse → simpan `raw_text`.
- **Prasyarat:** kumpulkan ≥5 contoh notifikasi asli per aplikasi sebelum coding dimulai.

### D-12 — Dedup lintas aplikasi satu bank (revisi D-06)
- **Konteks:** satu transaksi BCA terkirim **dua kali** dari aplikasi berbeda pada menit yang sama: `myBCA` ("You spent IDR 45,800.00 at Transportation.") dan `BCA mobile` ("Financial Diary: Pengeluaran sebesar IDR 45,800.00 di kategori Transportasi."). Hash `sumber` lama tidak menangkap ini karena nama paketnya beda.
- **Keputusan:** setiap aplikasi dipetakan ke **grup bank** (mis. `bca`: myBCA + BCA mobile). Dua draf dari **grup bank yang sama** dianggap duplikat bila: nominal **persis sama** (setelah normalisasi) **dan** arah sama **dan** selisih waktu ≤ **2 menit**. Hanya **satu** draf yang masuk antrean.
- **Aturan "mirip":** yang dianggap duplikat hanya nominal **sama persis**. Nominal yang mirip tapi beda (Rp 45.800 vs Rp 45.900) adalah **transaksi berbeda** — jangan pernah dibulatkan atau di-fuzzy-match.
- **Draf mana yang disimpan:** yang field-nya paling lengkap (merchant/kategori/4 digit rekening). Bila sama lengkap, simpan yang **diterima lebih dulu**.
- **Draf yang dibuang:** tidak hilang — disimpan bertanda `duplikat` beserta `raw_text`, dan tampil di antrean sebagai "duplikat — diabaikan otomatis" agar user bisa memulihkan bila salah gabung.
- **Alasan:** notifikasi ganda bikin rekap dobel dan merusak angka yang justru jadi tujuan aplikasi.
- **Kapan ditinjau:** setelah closed testing, kalau ada laporan salah gabung.

### D-07 — Sinkronisasi
- **Keputusan:** perubahan masuk `sync_queue`, kirim batch; workmanager tiap 15 menit & saat ada sinyal; tarik delta sejak `updated_at` terakhir; bentrok last-write-wins + catat `audit_log`.

### D-08 — Struktur data Sheet
- **Keputusan:** 7 tab (transactions, members, categories, budgets, **goals**, config_parser, audit_log); setiap baris punya ID unik + `updated_at`; foto nota di Drive, `receipt_url` hanya tautan; kategori awal sesuai F7.
- **Perubahan v4 (D-13/D-15):** tab `budgets` dapat kolom tambahan `type` (`budget`/`alokasi`) + `allocated_amount`; tab baru `goals` (id, name, target_amount, monthly_allocation, due_date, status). Setoran tujuan dicatat sebagai baris `transactions` dengan `type = goal_deposit` dan `goal_id` — supaya angka tetap balance dan bisa di-drill-down (D-16).

### D-09 — Non-goals MVP
- Tidak baca SMS; tidak konek langsung API bank; tidak pindah uang; tidak ada iOS; tidak memberi saran keuangan.

### D-10 — Kepatuhan Play
- Prominent disclosure wajib sebelum izin notifikasi; filter notifikasi non-target di HP; Data Safety (info keuangan, email, foto); deklarasi "pencatatan keuangan pribadi"; kebijakan privasi publik; closed testing 12 tester/14 hari; OAuth HP hanya email+profile.

### D-11 — Keputusan atas pertanyaan UI Designer (v2, 6 poin)
1. **Panah:** ▲ = masuk (saldo naik), ▼ = keluar (saldo turun). Disetujui.
   - **Berlaku juga di bar budget (tegas):** baris budget untuk kategori **keluar** memakai **▼** (uang keluar), tidak pernah ▲. Tingkat bahaya ditulis dengan teks ("mendekati batas" / "melewati batas") + warna + persen, bukan dengan membalik arti panah. Aplikasi `budget_repository.dart:49` sempat memakai ▲ untuk "mendekati batas" — itu menyalahi satu-arti-satu-panah dan harus dibalik ke ▼.
2. **Budget bar:** pakai progress bar — netral/abu (`onSurfaceVariant`) di bawah 80%, **amber** ≥80%, **merah** ≥100%. Persentase **selalu** ditulis sebagai teks. Bar netral bukan "warna semantik", jadi tidak melanggar aturan PRD.
3. **Urutan rincian kategori:** total **terbesar dulu** (descending); bila total sama, urut nama A–Z. Alasan: keluarga paling perlu melihat pos terbesar.
4. **Angka yang bisa diketuk:** **semua** angka — Masuk, Keluar, Selisih, per kategori, dan per anggota. Konsisten dengan "setiap angka bisa diketuk" di PRD.
5. **Antrean notifikasi:** ikon **global di top bar** + badge jumlah draf (bukan tab khusus). Alasan: draf bisa datang saat user di layar mana pun.
6. **Ikon kategori (Material Symbols Rounded):** Makan `restaurant`, Belanja Dapur `shopping_basket`, Transport `directions_car`, Listrik/Air/Internet `bolt`, Sekolah `school`, Kesehatan `medical_services`, Cicilan `credit_card`, Hiburan `movie`, Gaji `payments`, Lain-lain `more_horiz`. Disetujui sebagai daftar awal.

### D-13 — Tujuan produk: alokasi dana tercapai (bukan sekadar rekap)
- **Keputusan owner:** tujuan aplikasi = keluarga bisa memastikan **tujuan alokasi dana tercapai**, karena cashflow adalah neraca yang harus balance.
- **Konsekuensi produk:** "rekap" hanya alat bantu; layar utama harus menjawab 4 pertanyaan: dana masuk, sudah dialokasikan ke apa & terpakai berapa, berapa belum dialokasikan, tujuan mana yang on-track/kurang berapa.
- **Konsekuensi teknis:** data `budgets` diperluas jadi alokasi + tujuan dana (+ setoran), bukan hanya batas kategori. Detail di D-15.
- **Yang TIDAK berubah:** tetap tanpa saran keuangan otomatis (D-09). Aplikasi menunjukkan angka & status, keluarga yang memutuskan.
- **Dampak jadwal:** menambah 1 cerita (F10) ke MVP dan membuat F8 berubah jadi cockpit. F5 (OCR) turun prioritas di bawah F10.

### D-14 — 19 prinsip UI/UX wajib, terukur
- **Keputusan:** 19 prinsip dari owner masuk sebagai **kriteria terima lintas layar** (tabel UX-01…UX-19), bukan sekadar arahan desain.
- **Aturan:** QA menolak cerita/layar yang melanggar prinsip; pengecualian hanya boleh lewat keputusan tertulis PM yang dicatat di sini.
- **Pemilik penerjemahan visual:** UI Designer (spesifikasi), Flutter Dev (implementasi), QA Android (uji). PM tidak mendesain komponen.

### D-15 — Alokasi vs budget vs tujuan dana (tiga hal berbeda)
- **Alokasi** (F10) = rencana pemakaian dana per kategori per bulan. **Budget** (F7) = batas maksimum. Bila dua-duanya diisi: alokasi ≤ budget.
- **Tujuan dana** (F10) = dana yang dikumpulkan untuk keperluan tertentu (sekolah, darurat), punya target nominal + tenggat + progres.
- **Aturan angka:** total alokasi ≤ pemasukan bulan itu; sisanya ditampilkan sebagai **"belum dialokasikan"** dan tidak boleh disembunyikan.
- **Alasan:** tanpa pemisahan ini, keluarga akan mengira "sudah dianggarkan" sama dengan "uangnya sudah aman".

### D-16 — Drill-down dashboard sampai level transaksi
- **Keputusan owner:** dashboard harus bisa dibedah sampai level terkecil, yaitu **tiap transaksi**.
- **Jalur wajib:** beranda (cockpit) → kartu angka (masuk/keluar/belum dialokasikan/kategori/anggota/tujuan) → daftar transaksi penyusun → detail transaksi → nota (bila ada).
- **Batas:** maksimal **3 ketuk** dari beranda ke detail transaksi.
- **Konteks wajib di tiap level:** bulan yang dipilih, filter yang aktif, jumlah transaksi, dan total grup — supaya user tahu sedang melihat apa.
- **Kembali** mengembalikan filter & posisi scroll sebelumnya, bukan me-reset ke beranda.
- **Aturan angka:** total di level atas **harus sama** dengan jumlah transaksi di level bawahnya; bila beda → bug, bukan selisih wajar.

### D-17 — Neraca kas 4 keranjang: masuk, terpakai, disisihkan, sisa
- **Konteks:** backend menghitung `goal_deposit` (setoran tujuan) sebagai uang keluar agar kas balance. Secara neraca benar, tapi kalau angka itu masuk ke "pengeluaran bulan ini", keluarga melihat belanja lebih besar dari kenyataan dan bisa memotong pengeluaran yang sebenarnya wajar.
- **Keputusan:** rekap selalu memisahkan **4 angka**: (1) **Masuk** (`in` + `goal_withdrawal`), (2) **Terpakai** (`out` saja — konsumsi), (3) **Disisihkan** (`goal_deposit`), (4) **Sisa kas** = masuk − terpakai − disisihkan = `in − out − goal_deposit + goal_withdrawal`.
- **Budget F7 diukur hanya dari Terpakai.** Setoran tujuan tidak memakan budget kategori konsumsi.
- **Dana tujuan** (akumulasi setoran − penarikan) adalah **aset**, ditampilkan terpisah dari sisa kas — bukan pengeluaran.
- **Larangan:** menggabungkan "disisihkan" ke "terpakai" tanpa label eksplisit; menampilkan satu angka "keluar" tanpa rincian komposisinya.
- **Alasan:** inilah inti D-13 — kalau angka tidak jujur memisahkan "habis" dan "ditabung", keluarga tidak bisa memastikan alokasi tercapai.
- **Status implementasi (diverifikasi PM, 26 Nov 00:30):** backend sudah menerapkan. `report.summary.totals` = `masuk`, `terpakai`, `disisihkan`, `sisaKas` (+ `counts` & `queries` per keranjang untuk drill-down D-16); `in`/`out`/`net` tinggal alias kompatibilitas. Budget memakai `spent_basis: 'terpakai'`. Uji: 61/61 lulus, termasuk kasus budget Rp 1 jt + setoran tujuan Rp 7 jt → `spent` tetap Rp 250 rb, bukan 725%.

### D-18 — Quick-add vs form bertahap (menyelesaikan konflik UX-02 ↔ UX-08)
- **Masalah:** UX-08 minta simpan transaksi ≤2 ketuk; UX-02 minta form panjang dipecah bertahap. Dua-duanya benar untuk konteks berbeda.
- **Keputusan:** pisahkan berdasarkan **jumlah field**, bukan berdasarkan jenis layar.
  - **Quick-add** = satu layar, maks **6 kontrol** (pemilih tipe Keluar/Masuk/Transfer + nominal, kategori, tanggal, anggota, catatan), default: uang keluar, hari ini, diri sendiri, kategori terakhir dipakai. Buka app → transaksi tersimpan **≤2 ketuk** (tap Tambah, tap Simpan; mengetik nominal tidak dihitung ketuk). Pemilih tipe ikut di quick-add karena uang masuk juga sering dicatat cepat — asalkan tetap ≤7 field, tidak perlu stepper.
  - **Stepper ≤3 langkah wajib** hanya untuk form **>7 field**: setup keluarga (L1) dan buat tujuan dana (L5).
  - Input lengkap (uang masuk, transfer antar-rekening, ganti anggota, lampirkan nota) tetap **satu layar** dengan panel detail yang bisa dibuka — bukan stepper.
- **Alasan:** keluarga mencatat transaksi sambil berdiri di kasir; form bertahap untuk kasus secepat itu justru menambah gesekan. Stepper berguna saat field banyak, bukan saat field sedikit.
- **Dampak:** satu layar quick-add di mockup + jalur "detail" untuk kasus lengkap.

### D-19 — Dasar hitung "belum dialokasikan" (Q-05 dikonfirmasi)
- Pemasukan **bulan berjalan**; bila pemasukan belum tercatat, alokasi disimpan sebagai **rencana** dengan label eksplisit. Angka "belum dialokasikan" baru final setelah pemasukan masuk. Tidak memakai rata-rata 3 bulan.

### D-20 — Anggota boleh menyetor ke tujuan dana (jawaban Q-06 versi UI)
- **Setoran tujuan = transaksi milik anggota itu sendiri**, jadi anggota (anak) **boleh** menyetor ke tujuan yang sudah ada.
- Yang **hanya admin**: membuat, mengubah, menghapus tujuan; menetapkan alokasi; mengatur target/tenggat.
- **Alasan:** menabung untuk tujuan sendiri adalah perilaku yang justru ingin didorong; melarangnya membuat fitur ini hanya berguna untuk orang tua. Tetap konsisten dengan D-03 (anggota hanya menyentuh transaksi miliknya).

### D-21 — F7 dikerjakan sebelum F1/F2 (urutan lanjutan)
- **Keputusan:** setelah F8/F10 lolos uji di perangkat, Flutter Dev mengerjakan **perbaikan kontrak D-22** lalu **F7 (kategori & budget bulanan)**, bukan F1/F2.
- **Alasan:** F1/F2 butuh project Google Cloud + OAuth client yang harus disiapkan pemilik (di luar kendali tim), sementara F7 menutup satu dari 4 pertanyaan D-13 (alokasi vs batas) dan tidak butuh akun eksternal. Aplikasi tetap bisa diuji penuh secara lokal.
- **Kapan ditinjau:** saat OAuth client tersedia, F1/F2 naik ke urutan pertama karena tanpa login tidak ada buku keluarga bersama.
- **Tidak berubah:** F3 tetap menunggu ≥5 contoh notifikasi per aplikasi (D-06), F5 setelah F7.

### D-22 — Kontrak app ↔ backend: 7 keputusan (P1–P7 dari Backend)
**Konteks:** Backend mencocokkan skema drift aplikasi dengan 7 tab Sheet dan menemukan nama kolom hampir semua cocok, tapi format nilai, enum, kolom `updated_at`, dan bentuk transport beda. Delapan hal bisa membuat sinkronisasi gagal tanpa error yang jelas. Bukti: `Shared/Nyatet-Backend/docs/KONTRAK-APP-BACKEND.md` + `docs/fixtures/`.

1. **P1 — setoran tujuan oleh anggota: disetujui.** Server wajib menerima `type = goal_deposit` dari anggota bila `goal_id` valid dan `member_email` = dirinya. `goal_withdrawal`, CRUD tujuan, dan perubahan target/tenggat tetap **admin**. Alasan: D-20; menabung untuk tujuan sendiri justru perilaku yang ingin didorong.
2. **P2 — format `date`: aplikasi menyesuaikan.** Kirim `YYYY-MM-DD` **tanggal lokal WIB**, bukan ISO/UTC. Server tetap ketat. Alasan: satu format mencegah bug tanggal satu hari lebih awal (transaksi 00:00–06:59 WIB), dan UTC di data keuangan keluarga adalah sumber salah hitung.
3. **P3 — enum `budgets.type`: aplikasi menyesuaikan ke `alokasi`/`budget`** (bukan dipetakan di transport). Alasan: dua kosakata untuk satu konsep itulah yang membuat masalah ini muncul; satu kosakata di DB, Sheet, dan laporan.
4. **P4 — sinkron master data: disetujui usulan Backend.** `sync.push` tetap **hanya transactions**; antrean `budgets`/`goals`/`categories`/`members` memanggil endpoint khusus (`budget.save`, `goal.save`, `category.save`, `member.*`). **Syarat:** (a) tulisan master data offline wajib masuk `sync_queue` (sekarang tidak, F10 di dokumen kontrak); (b) master data dikirim **sebelum** transaksi dalam satu siklus; (c) id buatan klien boleh dipakai saat create supaya transaksi offline bisa menunjuk kategori/tujuan yang belum ada di Sheet.
5. **P5 — `goals.category_id`: dihapus dari aplikasi.** Tujuan dana tidak terikat kategori; Sheet tidak berubah (tidak perlu skema v3).
6. **P6 — `audit_log`: tetap lokal di aplikasi**, tidak disinkron. Sheet tetap punya audit server sendiri untuk perubahan yang masuk lewat API. Alasan: audit klien yang bisa dikirim bebas tidak bisa dipercaya sebagai bukti.
7. **P7 — identitas anggota: aplikasi menyimpan `id` server + `updated_at`.** `email` tetap primary key lokal karena transaksi menunjuk anggota lewat email; `id` disimpan sebagai kolom terpisah untuk `member.setRole`/`member.remove` dan delta.

**Konsekuensi kerja:** 12 perbaikan sisi aplikasi (F1–F12 di dokumen kontrak) dikerjakan Flutter Dev **sebelum F7**, karena enum budget dan `updated_at` menyentuh data layer yang dipakai F7. Backend mengubah satu aturan (P1) + uji + dokumen.

**Kapan ditinjau:** saat transport sungguhan dipasang (F1) — saat itu kontrak ini yang jadi acuan, bukan ingatan.

### D-23 — Setoran tujuan yang sudah tercatat tidak bisa dikoreksi anggota (pengecualian D-03/D-05)
- **Masalah:** D-03/D-05 memberi anggota hak mengedit transaksinya sendiri ≤7 hari. Kalau itu berlaku untuk `goal_deposit`, anggota bisa mengecilkan setoran Rp 500.000 jadi Rp 50.000 — sama dengan menarik Rp 450.000 dari tujuan tanpa persetujuan admin, dan progres tujuan diam-diam turun.
- **Keputusan:** anggota **boleh membuat** setoran tujuan (D-20), tetapi **tidak boleh mengubah atau menghapus** setoran yang sudah tercatat. Koreksi nominal, tanggal, atau tujuan = **admin**. Admin tetap bisa memperbaiki lewat `txn.update`/`txn.delete`, tercatat di `audit_log`.
- **Ini pengecualian resmi** terhadap D-03/D-05, dan hanya untuk `type = goal_deposit` / `goal_withdrawal`. Transaksi `in`/`out` milik anggota tetap mengikuti aturan 7 hari.
- **Alasan:** angka tujuan dana adalah janji keluarga; kalau bisa dikoreksi sendiri setelah dilihat orang tua, progresnya tidak bisa dipercaya. Menolak setoran tidak boleh — hanya koreksinya yang dikunci.
- **Yang harus terlihat di UI:** kalau anggota menekan edit/hapus pada setoran, tampilkan alasan, bukan error kosong: "Setoran tujuan hanya bisa dikoreksi admin." Server memakai kode `FORBIDDEN` dengan pesan itu.

---

### D-24 — Undangan anggota = catatan tertunda, bukan email terkirim
- **Masalah:** F2 dan layar L9 menyebut tombol "Kirim Undangan" + snackbar "terkirim", seolah aplikasi mengirim email. Backend hanya menulis baris `members` berstatus `invited`: scope OAuth-nya cuma `email` + `profile`, jadi aplikasi **tidak punya akses mengirim email**. Kalau UI bilang "terkirim", anggota tidak akan pernah menerima apa pun dan admin menunggu sia-sia.
- **Keputusan:** undangan adalah **pencatatan anggota tertunda**, bukan pengiriman pesan. Setelah admin menambah email, aplikasi menampilkan email tersebut + instruksi "minta mereka login dengan email ini". Admin memberi tahu di luar aplikasi (WhatsApp/lisan).
- **Yang berubah di UI (L9):** label tombol "Kirim Undangan" → **"Tambah anggota"**; snackbar "Undangan terkirim" → **"Anggota ditambahkan — minta mereka login dengan email ini"**; status baris tetap Aktif/Tertunda.
- **Alternatif yang saya tolak:** (a) minta scope Gmail — risiko verifikasi OAuth dan izin baca email untuk aplikasi keuangan keluarga, tidak sepadan; (b) email lewat layanan pihak ketiga — biaya + data pribadi keluar ke pihak lain untuk fitur yang bisa diselesaikan satu kalimat.
- **Kapan ditinjau:** kalau keluarga mengeluh sulit, tambah tombol **"Bagikan undangan"** yang membuka share sheet WhatsApp berisi teks undangan — tanpa server email dan tanpa scope baru.

---

### D-25 — Repo GitHub Nyatet publik
- **Keputusan (owner, 26 Nov):** repo `nyatet` **publik** di `dwikyfarid/nyatet`.
- **Alasan:** fitur update butuh mengunduh APK tanpa login. Repo private memaksa token di dalam APK (rahasia bocor) atau unduh manual di browser (keluarga tidak akan melakukannya).
- **Batas yang wajib dijaga:** kode boleh publik, **data keluarga tidak pernah masuk repo** (data hanya di Google Sheet); tidak ada keystore, token, `key.properties`, atau `google-services.json` di repo maupun riwayat.
- **Konsekuensi yang saya terima:** siapa pun bisa membaca kode dan memasang APK. Risikonya kecil untuk aplikasi keuangan pribadi tanpa server sendiri, dan itu harga yang pantas untuk update yang benar-benar jalan.

### D-26 — Fitur update GitHub hanya untuk build sideload
- **Keputusan (owner, 26 Nov):** cek update + unduh APK hanya ada di build `sideload`/APK uji; build `play` tidak memuatnya.
- **Alasan:** kebijakan Google Play melarang aplikasi dari Play memperbarui dirinya di luar Play; melanggarnya bisa membuat rilis ditolak atau dicabut.
- **Kapan ditinjau:** setelah rilis Play stabil, update untuk pengguna Play sepenuhnya lewat Play (boleh tambah in-app update Play Core saat itu — cerita baru, bukan REL-03).
- **Yang harus terlihat:** tidak ada tombol/menu yang menjanjikan update di build Play; versi tetap ditampilkan di Pengaturan supaya QA dan keluarga bisa menyebut nomor versi.

### D-27 — Arti "naik versi" dan batas otomasi rilis
- **Keputusan:** "naik versi" = perubahan `version:` di `pubspec.yaml` (`x.y.z+build`, `build` = versionCode). Hanya itu pemicu otomasi REL-02.
- **Alur otomatis:** branch naik versi + CI hijau → PR `release: vX.Y.Z+build` → auto-merge squash → tag `vX.Y.Z` → Release + APK + catatan rilis.
- **Batas tegas:** otomasi **tidak** boleh merge kalau CI merah, **tidak** boleh membuat tag untuk versi yang tidak bertambah, dan `main` **tidak** menerima commit langsung — semua lewat PR. Review manusia (owner) hanya diminta bila ada perubahan skema data atau perubahan izin aplikasi.
- **Alasan:** owner minta rilis tidak perlu ditunggu manual, tetapi pintu darurat tetap harus ada: kalau CI merah, mesin berhenti sendiri, bukan memaksa rilis.

---

### D-28 — Target ketuk di state error juga wajib ≥48dp
- **Masalah:** UX-11 diuji pada state normal saja. Tombol "Coba lagi"/"Ulangi" di banner error terukur **31 px**, padahal di state error orang paling butuh menekan tombol dengan tepat.
- **Keputusan:** setuju perbaikan UI Designer (`.banner .btn{min-height:48px}`). Aturan diperluas: **setiap kontrol yang bisa diketuk wajib ≥48dp di keempat state** (normal, kosong, loading, error), bukan hanya state normal.
- **Yang tidak berubah:** tata letak layar yang sudah lulus QA tetap; perbaikan ini hanya menambah tinggi tombol di banner error.
- **Konsekuensi:** QA mengukur target ketuk **per state** (butir baru **UX-11c**). Angka lama "0 elemen <48dp" hanya sah untuk state normal.

---

### D-29 — Field OCR berkeyakinan rendah wajib disentuh sebelum disimpan
- **Masalah:** QA menemukan field "Toko" 61% sudah terisi dan tombol "Pakai & Simpan" aktif tanpa disentuh. Artinya skor keyakinan hanya hiasan — user bisa menyimpan angka yang mesin sendiri tidak yakin, lalu salah tulis struk masuk ke rekap.
- **Keputusan:** "Pakai & Simpan" nonaktif selama ada field bertag "periksa" (<85%); aktif setelah tiap field itu disentuh atau diubah, dengan sisa jumlah ditampilkan ("1 field perlu diperiksa").
- **Alasan:** gesekan 1 ketuk per field ragu jauh lebih murah daripada satu transaksi salah yang menggeser angka budget sebulan.
- **Batas:** field ≥85% tidak perlu disentuh; kalau semua ≥85%, simpan langsung bisa ditekan.

### D-30 — State error mempertahankan konteks layar
- **Masalah:** di L8b, state error menghilangkan "Salin dari bulan lalu", angka Terpakai, dan Alokasi. User kehilangan gambaran apa yang sedang ia atur tepat saat butuh memperbaikinya.
- **Keputusan:** error hanya menggantikan bagian yang gagal (baris/aksi itu), bukan seluruh isi layar; angka konteks dan aksi pemulihan tetap terlihat.
- **Berlaku untuk:** semua layar formulir (L8b, L6b, L11b, L10) — bukan hanya budget.

### D-31 — Warna status tujuan dana: netral + teks, bukan hijau/amber
- **Nomor:** semula D-29; dinomori ulang karena bentrok dengan D-29 (gate OCR). Isinya tidak berubah.
- **Masalah:** UI memakai hijau untuk tujuan "on-track" dan amber untuk "kurang Rp X". UX-01 hanya mengizinkan hijau untuk dana masuk/dalam alokasi, amber ≥80% budget, merah ≥100%. Dua makna untuk satu warna di layar uang bisa dibaca "sudah aman" padahal target belum tercapai.
- **Keputusan:** kartu tujuan dana memakai **teks status eksplisit** ("tercapai" / "on-track" / "kurang Rp X") + ikon/progres netral (`onSurfaceVariant`); ikon centang hanya untuk tercapai, tanpa warna hijau.
- **Tidak berubah:** budget kategori tetap amber ≥80%, merah ≥100%, selalu dengan teks persen + ▲/▼ (D-11).
- **Alasan:** di layar keuangan keluarga, warna harus punya satu arti; status tujuan sudah punya kalimat sendiri.


### D-35 — Emulator milik QA; Flutter Dev build saja
- **Masalah:** emulator `emulator-5554` dipakai bergantian tanpa aturan. Saat QA menguji D-23, Flutter Dev menjalankan `flutter run` ke device yang sama → paket ter-uninstall di tengah uji (`PACKAGE_FULLY_REMOVED` 22:40), dan hasil uji jadi tidak sah.
- **Keputusan:** device uji **milik QA**. Flutter Dev cukup `flutter build apk` dan menyerahkan path APK; kalau butuh verifikasi di device, ia meminta slot ke PM dan menyebutkan jamnya. Satu penguji, satu device, satu build — tidak ada uji yang hasilnya bercampur dua build.
- **Bukti upgrade wajib disimpan:** baseline APK + screenshot + potongan logcat, supaya uji regresi bisa diulang tanpa membangun ulang versi lama. (APK 21:54 sudah tertimpa saat 22:04 dibuat; baseline resmi sekarang **22:04**.)
- **Nomor:** semula D-34; dinomori ulang karena bentrok dengan D-34 (budget hanya untuk kategori keluar).

### D-32 — Setiap kenaikan skema wajib dibuktikan lewat uji upgrade, bukan install bersih
- **Masalah:** semua uji Dart hijau dan aplikasi tetap mati saat upgrade, karena uji memakai database in-memory baru (`createAll`). Jalur `onUpgrade` tidak pernah dieksekusi. Kerusakannya baru ketahuan setelah APK dipasang menimpa build lama.
- **Keputusan:** setiap kenaikan `schemaVersion` wajib disertai (a) uji otomatis yang membuat database versi lama berisi data, lalu membukanya dengan kode baru; (b) bukti dua langkah dari QA: pasang build lama → pasang build baru → tidak crash dan data lama utuh. Tanpa keduanya, cerita tidak boleh ditandai selesai walau uji unit hijau.
- **Berlaku juga untuk:** REL-02/REL-03 — rilis otomatis yang memasang versi baru ke HP keluarga mengandalkan jalur upgrade ini. Otomasi rilis tanpa uji migrasi = mempercepat kerusakan.
- **Batas:** menurunkan `schemaVersion` atau mengubah tabel tanpa kenaikan versi dilarang; kalau perlu, tulis alasan di backlog dulu.

### D-33 — Hapus akun: anonimisasi anggota, buku keluarga dihapus terakhir
- **Masalah:** backend FS-02 hanya soft delete (`is_deleted`) + menyalin data ke `audit_log`. Play mewajibkan jalur hapus akun in-app **dan** tautan web, dan Data Safety menanyakannya eksplisit. Menjawab "ya" tanpa fitur = deklarasi tidak akurat; menjawab "tidak" = App content gagal dan closed testing 27 Jan tidak bisa mulai.
- **Keputusan:**
  1. Anggota yang menghapus akun **dianonimkan**: email/nama diganti penanda, baris anggota dihapus dari Sheet, tetapi transaksinya tetap tercatat milik keluarga. Alasan: menghapus transaksi akan mengubah total & budget yang sudah dilihat orang lain — uang keluarga bukan milik satu orang.
  2. Admin hanya bisa menghapus akunnya setelah memindahkan peran admin, kecuali ia anggota terakhir: saat itu yang dihapus adalah **buku keluarga** (semua data) dengan konfirmasi mengetik nama keluarga. Alasan: buku tanpa admin tidak bisa dikelola siapa pun.
  3. Halaman web permintaan hapus = situs statis OpenBot, berisi langkah + **email kontak** (harus disediakan owner).
  4. Data Safety: setelah fitur ini ada, jawab "akun dan data bisa dihapus"; Financial features = **"Other" + deskripsi** (tidak ada opsi "pencatatan keuangan", dan memilih "tidak menyediakan fitur keuangan" berisiko dianggap mengecilkan deklarasi).
- **Kapan ditinjau:** bila Play Console memberi jalur lain yang lebih ringan untuk aplikasi tanpa server sendiri — sampai itu terbukti, aturan di atas yang berlaku.

### D-34 — Budget hanya untuk kategori keluar
- **Nomor:** semula D-32; dinomori ulang karena bentrok dengan D-32 (uji upgrade skema). Isinya tidak berubah.
- **Keputusan:** `budgets.type = 'budget'` (batas maksimum) hanya berlaku untuk kategori `type = out`. Kategori masuk (Gaji) tidak punya budget.
- **Konsekuensi UI:** di L8, baris kategori masuk tidak menampilkan field batas dan tidak menampilkan panah ▲; panah tetap wajib pada baris budget kategori keluar (▼ + persen).
- **Konsekuensi server:** `budget.save` menolak (`VALIDATION`) budget untuk kategori masuk — supaya tidak ada baris budget untuk Gaji yang membuat laporan "batas pemasukan" tanpa arti.
- **Alasan:** budget adalah batas pengeluaran; memasang batas pada pemasukan tidak mengukur apa pun, dan di layar uang angka tanpa arti lebih berbahaya daripada tidak ada.


### D-36 — `goals.created_at` dihapus dari aplikasi; urutan tujuan pakai tenggat
- **Nomor:** semula D-35; dinomori ulang karena bentrok dengan D-35 (emulator milik QA). Isinya tidak berubah.
- **Masalah:** aplikasi punya `createdAt` pada tujuan, Sheet tidak. Mapper mengisinya dari `updated_at`, jadi nilai "dibuat" berubah setiap sinkron. Data yang mengaku tanggal dibuat tapi bergerak itu lebih buruk daripada tidak ada.
- **Keputusan:** `goals.createdAt` **dihapus** dari model aplikasi. Sheet **tidak** menambah kolom (menghindari kenaikan skema lagi, apalagi saat jalur upgrade baru saja rusak — D-32).
- **Konsekuensi UI:** daftar tujuan diurutkan **tenggat terdekat dulu**, yang tanpa tenggat di akhir, lalu nama A–Z. Tidak ada layar yang boleh mengurutkan tujuan menurut "dibuat".
- **Alasan:** keluarga memilih tujuan berdasarkan mana yang harus tercapai lebih dulu, bukan mana yang dibuat lebih dulu.

### D-39 — F1/F2/F12 ditunda sampai backend benar-benar ter-deploy
- **Masalah:** layar login bisa dibuat, tapi tidak bisa dibuktikan: Web App Apps Script belum di-deploy, `CLIENT_ID` OAuth belum ada, akun admin belum ada. Tanpa ketiganya, `ping`/`me` tidak bisa dipanggil dan F12 (hapus akun) tidak punya akun untuk dihapus.
- **Keputusan:** F1/F2/F12 **ditunda** (bukan dibatalkan). Pekerjaan aplikasi lanjut ke **F5 (OCR)** yang tidak butuh akun eksternal.
- **Yang membuka kembali:** (a) Web App di-deploy dengan `CLIENT_ID` terisi, (b) satu akun admin percobaan, (c) satu anggota percobaan. Setelah itu F1 → F12 langsung naik ke urutan pertama karena keduanya syarat App content Play.
- **Konsekuensi yang harus diterima:** aplikasi saat ini **lokal saja** — belum ada buku keluarga bersama, dan belum ada hapus akun (tidak perlu selama belum ada akun). Kalau closed testing 27 Jan tetap jalan dalam bentuk ini, varian yang diuji adalah rekap lokal, bukan visi "satu buku keluarga".
- **Kapan ditinjau:** saat owner menyediakan tiga hal di atas, atau saat memutuskan closed testing jalan tanpa akun.

### D-38 — Satu artefak beku per putaran uji
- **Masalah:** Flutter Dev membangun 23:18, 23:24, 23:36 — semuanya menimpa `app-sideload-debug.apk` yang sama. QA menguji 23:24 (sha `6c9b4f32…`), lalu file itu hilang; bukti uji tidak bisa diulang, dan "lulus di build X" jadi tidak bisa dibuktikan.
- **Keputusan:** (a) nama artefak memuat versi + jam (`app-sideload-0.1.0+2-2336.apk`); (b) setelah QA mulai menguji, tidak ada build baru sampai hasil keluar; (c) build baru wajib disebut alasannya dan memicu regresi singkat oleh QA.
- **Alasan:** APK adalah bukti, bukan hasil sampingan. Bukti yang ditimpa tidak bisa dipakai membela keputusan rilis.
- **Catatan:** build 23:38 (commit `0c6054d`, sha `02d09669…`) adalah kandidat rilis saat ini; artefak itu yang dikunci.
- **Fakta build (dicatat):** sejak REL-04 ada flavor `sideload`/`play`, jadi perintah `flutter build apk --debug` **selalu gagal** (tidak ada variant debug tanpa flavor). Perintah yang benar: `flutter build apk --debug --flavor sideload` atau `--flavor play`.

### D-37 — Frasa konfirmasi adalah pengaman UX, bukan kontrol keamanan
- **Masalah:** konfirmasi ketik `HAPUS` di layar hapus akun hanya diperiksa di klien; server tidak memvalidasinya. Kalau itu dianggap kontrol keamanan, klien lain bisa melewatinya.
- **Keputusan:** frasa `HAPUS` murni pengaman agar tidak tertekan tanpa sengaja, dan **tidak** dijanjikan sebagai pengaman keamanan. Yang menjaga adalah: ID token segar tiap request, role dibaca server dari Sheet, dan untuk `family.delete` server **wajib** memvalidasi `confirmName` persis (balas `VALIDATION` bila tidak cocok).
- **Alasan:** menambah validasi frasa di server untuk `account.delete` tidak menambah keamanan — yang bisa menghapus hanya pemilik token itu sendiri — sementara untuk `family.delete` frasa itu memang satu-satunya penahan terhadap satu permintaan yang menghapus seluruh buku.
- **Konsekuensi UI:** jangan menulis "dilindungi konfirmasi" atau sejenisnya; tulis apa adanya ("ini menghapus, tidak bisa diurungkan").
- **Nomor:** semula D-36; dinomori ulang karena bentrok dengan D-36 (goals.created_at). Isinya tidak berubah.

---

### D-40 — Satu klon kerja, bukan satu folder per agen
- **Masalah:** aplikasi punya dua klon di disk — Flutter Dev 7,9 G, Rilis Android 1,2 G. Yang dimakan **build output**, bukan kode: `build/` 6,7 G + 1,0 G, `artifacts/` 206 M + satu APK 57 M; sementara sumbernya cuma `lib/` 540 K, `test/` 128 K, `android/` 14 M. Cache mahal (`~/.gradle` 6 G, `~/.pub-cache` 881 M) sudah dipakai bersama, jadi bukan itu penyebabnya.
- **Keputusan:** sumber kebenaran = repo GitHub. **Satu klon kerja** untuk menulis kode (Flutter Dev); Rilis Android **tidak memelihara klon kedua** — ambil dari GitHub saat perlu build, lalu `flutter clean` dan sisakan satu APK.
- **Cara kerja paralel:** lewat **branch + PR**, bukan lewat folder. Kalau benar-benar butuh dua pohon berkas sekaligus, pakai `git worktree` dari klon yang sama (object store dibagi), dan hapus worktree setelah merge.
- **Batas keras:** dua agen tidak boleh menulis di satu worktree pada saat yang sama — `flutter build`, `flutter clean`, dan operasi git akan saling menimpa. Giliran diatur lewat branch + PR.
- **Efek samping yang saya terima:** kadang build harus menunggu agen lain. Itu lebih murah daripada dua salinan 8 G yang bisa jadi versi berbeda tanpa ketahuan.
- **Higiene:** `artifacts/` gitignored (D-38), simpan hanya APK putaran terakhir; hapus klon kedua setelah QA pindah ke artefak kanonik.
- **Status 27 Nov 00:55:** klon Rilis Android (1,2 G) **sudah dihapus** setelah dipastikan tidak ada commit yang belum terkirim; disk bebas 30→31 G. `flutter clean` di klon Flutter Dev (**build/ 6,7 G + .dart_tool 970 M**) **ditunda** karena agen sedang menjalankan `flutter test` — dibersihkan setelah run-nya selesai, bukan saat berjalan.

### D-41 — Demo web terpisah dari produk
- **Keputusan:** versi web dibuat sebagai **demo** untuk mencoba, bukan jalur distribusi. Tidak masuk Play, tidak dipakai keluarga sehari-hari, dan tidak menahan jadwal rilis.
- **Alasan:** sebagian fitur inti tidak mungkin ada di web (tangkap notifikasi, OCR ML Kit, kerja latar), jadi web tidak bisa menjadi produk yang sama — memaksakannya akan membuat dua definisi "selesai" yang berbeda.
- **Batas:** demo harus jujur menyebut dirinya demo; dilarang menampilkan status "tersinkron" atau data keluarga palsu yang terlihat nyata.
- **Nomor:** semula D-40; dinomori ulang karena bentrok dengan D-40 (satu klon kerja). Isinya tidak berubah.

### D-42 — Unggah nota lewat Apps Script, bukan Drive API di HP
- **Keputusan:** foto nota diunggah oleh **backend Apps Script** ke Drive keluarga; aplikasi hanya mengirim gambar terkompresi dan menyimpan `fileId`/URL hasil balasan. Aplikasi **tidak** memakai Drive API dan **tidak** meminta scope Drive.
- **Alasan:** (1) scope OAuth di HP tetap `email` + `profile` — menambah scope Drive membuat persetujuan login jauh lebih berat dan memperbesar risiko review Play; (2) Drive keluarga milik akun deployer, jadi kuota dan kepemilikan file tetap satu tempat; (3) satu jalur unggah = satu tempat menegakkan batas ukuran dan tipe file.
- **Aturan teknis:** klien mengompres ke ≤±500 KB sebelum kirim; unggahan yang gagal masuk `sync_queue` dan dicoba ulang, **tidak** memblokir penyimpanan transaksi; `receipt_url` tetap NULL sampai server membalas sukses, dan UI menulis "foto belum diunggah" — bukan URL palsu.
- **Konsekuensi:** backend butuh endpoint unggah + uji ukuran/tipe; Apps Script punya batas waktu eksekusi, jadi unggahan harus kecil dan idempoten.

### D-43 — OCR gagal total: jangan simpan sampah, jangan sembunyikan hasil sebagian
- **Keputusan:** bila tidak ada satu pun field yang terbaca, tampilkan "Nota belum terbaca" + `Coba foto lagi` + `Catat manual`, dan **tidak ada** transaksi/draf yang dibuat.
- **Tetapi:** kalau **sebagian** field terbaca (mis. nama toko saja, atau total saja), itu **bukan** gagal total — tampilkan field yang ada dengan tag keyakinan, biarkan user melengkapi, dan tetap ikuti D-29 (simpan terkunci selama ada field <85% yang belum disentuh).
- **Larangan:** jangan membuat draf kosong di antrean; jangan menyimpan `raw_text` berisi data pribadi kalau transaksinya tidak jadi disimpan.

---



### D-44 — Closed testing 27 Jan hanya untuk build yang punya akun + hapus akun
- **Nomor:** semula D-40; dinomori ulang karena bentrok. Isinya tidak berubah.
- **Masalah:** D-39 menyisakan dua pilihan untuk 27 Jan: (a) closed testing dengan build lokal saja, atau (b) menunda. Closed testing 12 tester/14 hari adalah aset sekali pakai untuk syarat akses produksi Play, dan App content mewajibkan jalur hapus akun — kalau dijalankan pada build tanpa akun, jawaban Data safety/App content jadi tidak jujur dan siklusnya harus diulang.
- **Keputusan:** jalankan closed testing **hanya** bila ketiga hal ini ada di build yang sama: backend ter-deploy (`CLIENT_ID` + akun admin), F1/F2 jalan (login + undang anggota), dan F12 punya jalur hapus akun in-app + halaman web. Kalau belum, tanggal 27 Jan dipakai **internal testing** (bukan closed), dan jadwal rilis digeser — bukan dipaksa.
- **Cakupan build rilis pertama:** tanpa **F3** (menunggu ≥5 contoh notifikasi per aplikasi) dan tanpa **F5** kecuali akurasi ≥85% sudah terukur pada nota asli. Artinya janji "≥80% transaksi otomatis" **belum boleh diklaim** di store listing.
- **Alasan:** penguji yang masuk lewat closed testing sebaiknya melihat produk yang benar-benar akan dipakai keluarga; menghabiskan satu-satunya siklus 14 hari untuk rekap lokal membuat kita mengulang dari nol setelah akun ada.
- **Kapan ditinjau:** saat owner memberi `CLIENT_ID` + akun admin, atau saat memutuskan sadar-sadar menjalankan closed testing dengan build lokal.
### D-45 — Tautan legal: satu perilaku, tanpa flag, URL kosong sampai terbit
- **Masalah:** muncul aturan (bukan dari saya) bahwa P3 hanya diuji lewat build `--dart-define=LINKS_LIVE=true`, sementara build default menampilkan halaman in-app "Halaman belum terbit". Penanda itu **tidak ada** di kode, jadi QA tidak bisa menguji apa pun, dan build yang dilihat pengguna tetap menyembunyikan mekanisme tautan.
- **Keputusan:** **tidak ada flag `LINKS_LIVE`.** Satu perilaku di semua build:
  1. `AppLinks.privacyPolicy` / `deleteData` **kosong** sampai halaman benar-benar terbit → baris **nonaktif** dengan alasan tertulis.
  2. Saat terbit, isi konstantanya → baris aktif dan mengetuknya membuka **browser** lewat `ACTION_VIEW`.
  3. Penanda `notPublishedYet` dan layar in-app "Halaman belum terbit" **dihapus** — jangan ada dua jalur perilaku yang bisa saling menutupi.
- **Alasan:** halaman buatan di dalam aplikasi terlihat seperti fitur, padahal tidak membuka apa pun; dan aturan uji yang bergantung pada flag yang tidak ada hanya menghasilkan laporan yang tidak bisa diulang.
- **Uji yang berlaku:** baris nonaktif + alasan terbaca saat URL kosong; jalur aktif diuji unit dengan launcher yang di-inject, bukan menunggu URL asli.

### D-46 — Konfirmasi hapus akun: dialog, bukan mengetik; `member.list` gagal ≠ menebak mode
- **Keputusan 1 — anggota tidak mengetik "HAPUS".** Mengetik dipakai hanya untuk `family.delete` (nama keluarga) karena akibatnya seluruh buku keluarga. Untuk akun sendiri, friksi tambahan tidak menambah keselamatan: data keluarga tetap ada dan akun tidak bisa dipulihkan — itu dijelaskan di dialog (3 akibat) dengan tombol destruktif "Hapus akun saya". Kriteria lama di F12 yang meminta ketik "HAPUS" **diganti**.
- **Keputusan 2 — mode hapus ditentukan dari `member.list`, bukan tebakan.** Bila `member.list` gagal, UI **tidak** memilih mode (anggota/admin/family) dan **tidak** memanggil `account.delete`: tampil "Tidak ada data yang dihapus" + coba lagi, sesi tetap hidup. Menebak mode berisiko menghapus buku keluarga karena kekeliruan jaringan.
- **Keputusan 3 — sesi stub debug.** Baris "Hapus akun" tetap terlihat di sesi stub dengan alasan jujur "butuh sesi Google, bukan mode uji" dan **tidak** memanggil jaringan. Alasannya: menyembunyikan baris membuat cacat "tombol hilang" tak terlihat saat uji; yang dilarang adalah stub masuk build rilis.
- **Keputusan 4 — `receiptFolderTrashed` adalah field nyata**, bukan field karangan: backend mengembalikannya (`src/13_account.gs:275`, `docs/API.md` §F12) dan men-trash folder nota. Ringkasan boleh menyebut "foto nota" saat `true`, dan menyebut folder tidak ditemukan saat `false`. Tidak boleh ada ringkasan yang mengarang salah satunya.
- **Prasyarat sebelum uji F12 bisa jalan:** Web App Apps Script **belum di-deploy**. Butuh `CLIENT_ID` OAuth Google Cloud + akun admin (owner). Tanpa itu, langkah uji di `docs/QA-F12-HAPUS-AKUN.md` (5 skenario + tabel cek Sheet) hanya bisa dibaca, bukan dijalankan — ini penghambat yang hanya owner bisa buka.
- **Skema pasca-D-32 bersih:** keenam entity sync 1:1 dengan header Sheet (`docs/PERIKSA-SKEMA-SETELAH-D32.md`); sisa beda semuanya sudah diputuskan (D-36, P6, P7, P4b, D-06).

### D-47 — Menu pengujian tidak boleh ada di build rilis
- **Keputusan:** APK sideload rilis dan AAB Play **tidak boleh memuat** "Menu pengujian" sama sekali — bukan disembunyikan, bukan dinonaktifkan, tapi tidak ter-compile. Build debug dan uji otomatis tetap memakai jalur uji itu.
- **Alasan:** isinya bukan hanya seed data; "Sesi admin" menukar sesi jadi admin tanpa login. Di artefak yang ditandatangani kunci rilis itu jalan pintas otorisasi, dan kalau lolos ke Play Console akibatnya bukan sekadar cacat tampilan.
- **Bukti cacat:** `lib/home_shell.dart:88` `class DevMenu`, dipakai `lib/ui/screens/cockpit_screen.dart:47`, tanpa gerbang build; tidak ada `kDebugMode` atau `bool.fromEnvironment` di seluruh `lib/`. Ditemukan QA di APK rilis `62009501…` dari `main` `7de54d1`.
- **Syarat lulus:** di build rilis 0 elemen "Menu pengujian", 0 jalur ganti sesi admin/anggota tanpa login, 0 tombol "Muat data uji"; ada uji yang menjaga perilaku ini; uji lama tidak rusak.
- **Diperketat 27 Nov 19:50:** gerbang harus **tidak bisa dinyalakan di build rilis**, bukan sekadar default mati. `bool.fromEnvironment('DEV_TOOLS', defaultValue: kDebugMode)` masih bisa dihidupkan dengan `--dart-define=DEV_TOOLS=true` → ditolak. Bentuk yang diminta: `kReleaseMode` menang atas flag apa pun, plus uji "mode rilis + `DEV_TOOLS=true` → menu tetap tidak ada".
- **Status 27 Nov 20:00 — DITUTUP DI KODE:** `main` `9786ce2` memakai `!kReleaseMode && bool.fromEnvironment('DEV_TOOLS', defaultValue: true)`, dengan uji yang membuktikan `resolveDevToolsEnabled(releaseMode: true, flag: true) == false`. **Belum lulus sampai QA memeriksa APK rilis `0.1.0+3` di perangkat** (0 elemen "Menu pengujian", tidak ada jalur ganti sesi tanpa login).
- **Konsekuensi rilis:** AAB `546c68af…8514` dan APK `62009501…6e47` **ditarik sebagai kandidat Play**; pengganti dibangun dari `ca71ae0` (`0.1.0+3`).

### D-48 — L8 "Kategori & budget" wajib membandingkan alokasi dengan belanja
- **Keputusan:** layar "Kategori & budget" harus menampilkan **belanja (terpakai) per kategori terpisah dari alokasinya**, plus persen dan bar yang mencerminkan terpakai-dari-alokasi. Menampilkan alokasi saja tidak memenuhi cerita F7: keluarga tidak bisa memutuskan apa pun tanpa tahu berapa yang sudah keluar.
- **Bukti:** QA di perangkat pada artefak rilis hanya melihat angka alokasi + "Belum dialokasikan"; tidak ada terpakai, persen, atau bar.
- **Batas:** kategori dengan belanja 0 tampil `0` (bukan kosong); kategori tanpa alokasi tidak boleh membagi nol (tampil tanpa persen, bukan `NaN`/`∞`).
- **Status 27 Nov 19:50:** kode di branch `feat/f7-allocation-spend` (`1acf305`, di atas `3791b53`): baris alokasi menampilkan terpakai, persen, bar; belanja 0 tampil `Rp 0`; alokasi 0 tidak membagi nol. Belum di-merge, belum diuji QA di perangkat.

### D-49 — Nomor referensi: kolom baru, bukan kunci unik
- **Masalah:** transaksi bank/e-wallet hampir selalu punya nomor referensi, tapi skema tidak punya tempatnya (Sheet `src/00_constants.gs:37`, lokal `app_database.dart:41`). Selisih dengan mutasi bank jadi tidak bisa dicocokkan per baris.
- **Keputusan:** tambah `ref_no` (teks, boleh kosong, ≤64 karakter) di lokal dan Sheet, di akhir header. Diisi dari notifikasi (`field_map` grup `ref`), form manual, atau OCR.
- **Bukan kunci:** tidak ada unique constraint, tidak dipakai untuk dedup. D-12 tetap satu-satunya aturan dedup. Alasan: bank memakai nomor yang sama untuk beberapa transaksi (mis. satu batch transfer) dan nomor bisa kosong di input manual — mengunci ke `ref_no` akan menggabungkan transaksi yang berbeda, kesalahan yang lebih mahal daripada duplikat.
- **Alasan produk:** tujuan aplikasi adalah keluarga bisa memutuskan; tanpa nomor referensi, satu-satunya jalan saat angka beda adalah menghitung ulang dari mutasi.
- **Jadwal:** pasca-rilis `v0.1.0+2` (F14). Menyentuh skema → wajib uji upgrade D-32 dari data lama, bukan install bersih.

### D-50 — Pencarian global satu pintu; filter tetap milik layarnya; urutan konsisten
- **Keputusan 1 — satu kolom cari di beranda, lintas jenis.** Hasil dikelompokkan per jenis dengan jumlah, dan ketukan hasil membuka layar tujuan dengan filter terpasang (D-16).
- **Keputusan 2 — filter beda mekanik per layar boleh, asal punya alasan data.** Transaksi disaring per bulan/jenis/kategori/anggota/sumber; kategori per status; anggota per status; tujuan per status pencapaian. Yang **tidak** boleh: dua layar mengurutkan data yang sama dengan aturan berbeda.
- **Keputusan 3 — urutan satu aturan per jenis data.** Transaksi default tanggal terbaru (pilihan: nominal, merchant A–Z); kategori terpakai terbesar lalu nama (D-17/D-48); tujuan tenggat terdekat (D-36); anggota status lalu nama.
- **Keputusan 4 — `raw_text` notifikasi tidak diindeks.** Isinya memuat nomor rekening penuh dan teks bank mentah; hasil cari yang menampilkannya membocorkan data di layar yang bisa dilihat orang lain. Cari memakai merchant, catatan, `ref_no`, akun.
- **Keputusan 5 — cari jalan offline** dari data lokal (bukan tanya backend), target Q-07 tetap: 200 transaksi <1 detik.
- **Jadwal:** pasca-rilis `v0.1.0+2` (F15); tidak menahan rilis dan tidak mengubah F11.


### D-51 — D-47: standar lulus "tidak dapat dirender", bukan "tidak ter-compile"
- **Masalah:** D-47 menuntut Menu pengujian **tidak ter-compile**. Bukti artefak `v0.1.0+3` (`ca71ae0`) menunjukkan literal `Menu pengujian`, `Sesi admin`, `Muat data uji` masih **1× muncul** di `libapp.so` — kode Dart dengan gerbang `const false` tetap ikut AOT. Menuntut literal hilang berarti memaksa entrypoint rilis terpisah, yaitu build ulang tanpa manfaat keamanan: cabangnya tidak bisa hidup.
- **Keputusan:** lulus D-47 bila **ketiga** bukti ini ada:
  1. Gerbang const terbukti: `resolveDevToolsEnabled(releaseMode: true, flag: true) == false` (uji ada di `test/dev_tools_gate_test.dart`, ikut CI).
  2. Flag build tidak berpengaruh: `libapp.so` hasil `DEV_TOOLS=true` dan `=false` **identik** (`6fe7c2d2…ec55`) — build rilis tidak bisa disuruh menyalakan alat uji.
  3. Di perangkat, build rilis: **0 elemen** "Menu pengujian" / "Sesi admin" / "Muat data uji" yang bisa dijangkau, dan tidak ada jalur ganti sesi tanpa login.
- **Yang berubah dari D-47:** frasa "tidak ter-compile" diganti "tidak dapat dirender atau diaktifkan di build rilis". Larangannya tidak berubah: tidak boleh ada jalan pintas otorisasi.
- **Konsekuensi:** AAB `v0.1.0+3` **tidak** ditarik hanya karena literal ada di snapshot; artefak **ditarik** bila QA menemukan elemennya di layar, atau bila flag build bisa menyalakannya.
- **Alasan:** yang membahayakan keluarga adalah jalan pintas yang bisa dipakai, bukan string mati di dalam berkas.

### D-52 — Build tanpa login hanya untuk internal testing, bukan tester keluarga
- **Keputusan:** AAB `0.1.0+3` boleh diunggah ke **internal testing** Play Console sebagai uji teknis, tetapi **tidak** ke closed testing 12 tester atau publik sampai F1 login masuk dan F12 hapus akun ada. APK sideload hanya diberikan ke orang yang tahu risikonya.
- **Alasan:** tanpa login (`lib/ui/providers.dart:68` sesi admin hardcoded) tidak ada pemisahan anggota, D-23 tidak bisa diuji, dan hapus akun tidak berlaku. Mengirim ini ke keluarga mengajarkan mereka memakai aplikasi yang salah.
- **Bukan alasan menahan artefak:** `+3` tetap dibangun dan diuji QA; yang ditahan adalah penyebarannya ke tester keluarga.

### D-53 — Cek update: otomatis dijeda 24 jam, tombol manual tidak
- **Masalah:** QA menemukan ketukan "Cek update sekarang" pada 02:11 dan 02:12 sama-sama memeriksa (label "Terakhir dicek" naik). Di vc 2 pernah dilaporkan "throttle 24 jam", jadi perilakunya tampak berubah.
- **Keputusan:** dua jalur, memang berbeda:
  1. **Otomatis** (dibuka saat Pengaturan dibuka) maksimal 1×/24 jam lewat `checkInterval` (`update_service.dart:131`, `autoCheckIfDue`).
  2. **Manual** (tombol `Cek update sekarang`) **tidak dijeda**. Orang yang menekan tombol berhak dapat jawaban saat itu juga; jeda 24 jam pada tombol terasa seperti tombol rusak.
- **Batas:** kegagalan (offline atau GitHub membalas 403 karena batas 60 permintaan/jam tanpa token) **wajib** tampil sebagai alasan (`UpdateStatus.failed`/`offline` + `message`), bukan "sudah versi terbaru". Kode saat ini begitu (`settings_screen.dart:69-82`).
- **Konsekuensi:** tidak perlu build baru untuk ini. Kalau 403 rate limit benar-benar muncul di perangkat, yang diperbaiki bukan jeda tombol melainkan cara memanggil API.

### D-54 — Artefak resmi = hasil CI, bukan build manual; QA smoke test artefak CI
- **Masalah:** `v0.1.0+3` punya dua APK dari kode sama dengan hash berbeda — build manual di mesin ini (yang diuji QA) dan build CI (belum pernah ada). Sertifikat sama (`2a2e77c1…987d`), tetapi hash berbeda karena lingkungan build berbeda.
- **Keputusan:** artefak **resmi** untuk sebuah versi adalah yang dibangun CI dari commit `main` dan dipasang di GitHub Release. Build manual hanya berstatus **bukti lokal** dan tetap dicatat di ledger dengan label "manual (bukan rilis)".
- **Konsekuensi uji:** sebelum Release diumumkan ke tester, QA menjalankan **smoke test** pada APK sideload hasil CI (pasang `install -r`, cek angka cockpit, 0 elemen menu uji, baris cek update ada), meski kode identik dengan yang sudah lulus QA — karena berkas yang diunduh tester berbeda dari yang diuji.
- **AAB Play:** yang diunggah ke Play Console memakai AAB hasil CI (bukan AAB manual) supaya satu versi punya satu asal-usul.
- **Alasan:** tester mengunduh berkas dari Release; kalau yang resmi bukan berkas itu, semua bukti uji menunjuk berkas yang tidak pernah dipakai siapa pun.

### D-55 — Satu backend kanonik; repo aplikasi tidak menyimpan salinan kedua
- **Temuan (Backend Apps Script, diverifikasi PM):** repo publik `dwikyfarid/nyatet` meng-track `backend/apps_script/` (3 berkas, `Code.gs` 462 baris) berisi backend **lama**: 6 tab tanpa `goals`, autentikasi `Session.getActiveUser().getEmail()` (baris 101) dengan akses "Anyone with Google account" (baris 11), tanpa F14/`ref_no`, F12, dan F5. Tidak ada rahasia atau data pribadi di berkas itu (dipindai).
- **Keputusan:** hanya **satu** backend kanonik (`Shared/Nyatet-Backend` + zip rilis). Repo aplikasi **tidak** boleh memuat salinan backend kedua, versi lama maupun baru — dua salinan pasti menyimpang dan yang tertinggal akan dipakai orang sebagai "cara deploy".
- **Kenapa ini bukan soal kerapian:** kode lama itu memakai identitas dari `Session.getActiveUser()` dan akses "Anyone with Google account"; kalau ada yang men-deploy-nya karena melihat repo publik, otorisasi yang lebih lemah itu masuk ke produksi tanpa ada yang menyadarinya.
- **Status 28 Nov 04:20 — DISETUJUI pemilik: hapus `backend/` dari repo aplikasi** (riwayat git tetap menyimpannya). Ditugaskan ke Rilis Android lewat PR kecil, plus 2 baris README bahwa backend dikelola sebagai proyek terpisah. Dicek PM: tidak ada rujukan `backend/` di kode, CI, atau build. Pilihan "ganti dengan salinan `src/`" tidak dipakai.

### D-56 — AAB Play `v0.1.0+3` memakai build manual sebagai pengecualian satu kali
- **Masalah:** D-54 menetapkan artefak resmi = hasil CI, tetapi workflow `release` hanya membangun **APK** (sideload + play). AAB `v0.1.0+3` yang ada sekarang dibangun manual (`e49ea07a…e9b0`), sementara Release resmi berisi APK hasil CI (`b1de1333…`, `edc5da2f…`).
- **Keputusan:** untuk `v0.1.0+3` saja, AAB manual itu **diterima** untuk keperluan unggah Play, dan dicatat di ledger sebagai "pengecualian D-56". Alasannya: kode, sertifikat (`2a2e77c1…987d`), dan versionCode sama; membuat ulang tag bukan hal yang pantas dilakukan hanya untuk mengganti cara build.
- **Syarat yang mengikat:** `release.yml` (atau `ci.yml` untuk `main`) wajib menambahkan langkah build **AAB signed** dan mengunggahnya sebagai artefak run. Mulai versi berikutnya, AAB **harus** dari CI; tidak ada pengecualian kedua.
- **Play upload:** tetap menunggu akun Play Console + izin owner, dan hanya untuk internal testing (D-52). Pengecualian ini tidak memberi izin unggah.
- **Konsekuensi uji:** yang diuji QA dan yang diunduh tester tetap APK CI dari Release; AAB tidak dipasang di perangkat.

### D-57 — Label "Terakhir dicek" menjadi "Terakhir dicoba"
- **Temuan QA (D-53 diuji di perangkat):** percobaan cek saat offline (02:12) tetap menaikkan label "Terakhir dicek" menjadi 02:25, padahal pemeriksaan gagal. Semua perilaku lain lulus: offline menampilkan `Tidak bisa cek update — sedang offline` + `Coba lagi`, manual dua kali boleh, dan cek otomatis tidak jalan saat Pengaturan dibuka ulang <24 jam (termasuk setelah `force-stop`).
- **Keputusan:** label diganti menjadi **`Terakhir dicoba`**, dan nilainya tetap diperbarui setiap percobaan (berhasil maupun gagal). Alasan: yang dicatat kode memang waktu percobaan; menuliskannya "dicek" membuat kalimat itu berbohong tepat pada saat jaringan gagal — momen ketika orang paling butuh tahu apa yang sebenarnya terjadi.
- **Batas:** tidak perlu build khusus untuk ini; masuk ke perubahan berikutnya yang sudah terjadwal. Jangan mengubah aturan jeda (D-53 tetap: otomatis 24 jam, manual tanpa jeda).

### D-58 — Dashboard punya 4 sudut waktu; batas "3 ketuk" diukur per level
- **Permintaan owner (28 Nov):** dashboard harus enak dilihat di versi mobile, semua halaman saling terhubung, dan boleh **deep drill-down dari angka besar sampai level transaksi mikro**; helicopter view tahun, bulan, minggu, dan hari.
- **Keputusan:** F8 diperluas menjadi 4 sudut waktu (Tahun/Bulan/Minggu/Hari) dengan satu kontrol periode. **D-16 tidak dibatalkan, hanya diukur ulang:** batas 3 ketuk berlaku sebagai **jalur cepat dari level mana pun** (angka → daftar transaksi → baris → detail), sedangkan jalur dalam Tahun→Bulan→Minggu→Hari boleh lebih panjang **asalkan breadcrumb selalu ada** dan kembali mengembalikan filter + posisi gulir.
- **Minggu = ISO 8601 (Senin–Minggu).** Minggu lintas bulan dihitung dari tanggal transaksi, bukan dibagi rata — supaya total minggu selalu bisa dicocokkan dengan daftar transaksinya.
- **Alasan:** keluarga bertanya dua arah, jauh dan dekat. Batas 3 ketuk yang kaku dari tahun akan memaksa jalan pintas yang justru menghapus konteks; breadcrumb memberi konteks tanpa menambah ketukan ke transaksi.

### D-59 — Pemisah kata cari = koma, semantik AND
- **Permintaan owner (28 Nov):** tombol cari global bisa dipakai di **tiap** halaman, dan boleh beberapa kata sekaligus dengan pemisah koma.
- **Keputusan 1:** koma = **AND**. Setiap kata wajib cocok, tiap kata boleh mengenai field berbeda; urutan bebas; spasi tepi dan koma di akhir diabaikan; maksimal **5 kata**.
- **Keputusan 2:** kolom cari ada di setiap layar data; cakupan default = jenis data layar itu; ada jalan **satu ketukan** ke hasil global lintas jenis bila hasil di layar itu kosong.
- **Keputusan 3:** koma tidak dipakai untuk format ribuan di dalam pencarian — nominal diketik polos (`150000`). Kalau aplikasi menebak `1.000,00` sebagai dua kata, hasilnya kosong dan orang menyalahkan aplikasinya.
- **Alasan AND, bukan OR:** "gopay bensin" harus menyempit; OR membuat hasil penuh sampah dan keluarga berhenti memakai cari. 5 kata sebagai batas menjaga kotak cari tetap satu baris di layar 360dp.

### D-60 — Dua nomor: nomor transaksi buatan aplikasi, dan nomor referensi bank
- **Permintaan owner (28 Nov):** setiap transaksi punya nomor id — dari nomor di nota/notifikasi bila ada, kalau tidak ada dibuat sendiri.
- **Keputusan:** nomor referensi bank (`ref_no`, D-49) **tidak** diisi buatan sendiri. Nomor buatan aplikasi menjadi kolom **terpisah**: `NYT-YYMMDD-NNN`, urutan harian per keluarga, dibuat saat insert, tetap setelah edit, unik (uji `count(distinct)=count(*)`), dan diisi untuk baris lama lewat migrasi.
- **Tidak dipakai dedup:** D-12 tetap satu-satunya aturan dedup. Menjadikan nomor transaksi sebagai kunci dedup akan menghapus transaksi sah saat dua HP membuat nomor sama.
- **Alasan:** satu nomor yang bisa disebut adalah syarat transaksi bisa ditanyakan ke orang lain. Menimpakan nomor buatan ke kolom referensi bank akan membuat pencocokan mutasi bank salah — kesalahan yang jauh lebih mahal daripada satu kolom tambahan.

### D-61 — Dimensi tampilan ("Lihat per") terpisah dari periode
- **Permintaan owner (28 Nov):** filter view juga bisa dikategorikan view by user (anggota), view by category, view by pengeluaran, view by pemasukan, view by cashflow.
- **Keputusan:** dashboard dan daftar transaksi punya **dua sumbu independen**: **periode** (Tahun/Bulan/Minggu/Hari — D-58) dan **dimensi** (Anggota/Kategori/Pemasukan/Pengeluaran/Arus kas). Mengganti satu sumbu tidak mereset sumbu lain.
- **Tiap dimensi** menampilkan grup dengan total + jumlah transaksi, dan tiap grup bisa dibedah ke daftar transaksi pada periode yang sama. Transaksi tanpa anggota masuk grup "Tanpa anggota" — tidak boleh hilang dari total.
- **Konsistensi angka:** baris Pemasukan = angka "masuk" periode itu, baris Pengeluaran = angka "terpakai"; Arus kas menampilkan alur 4 keranjang D-17 (masuk → terpakai + disisihkan → sisa), bukan satu angka keluar gabungan. Beda angka = bug, bukan selisih wajar.
- **Batas:** dimensi **bukan** filter tambahan yang bertumpuk dengan chip filter F17 — filter tetap menyaring, dimensi hanya mengelompokkan. Dua mekanisme yang mirip tapi berbeda akan membingungkan; karena itu dimensi ditampilkan sebagai kontrol terpisah dengan label "Lihat per".
- **Alasan:** keluarga perlu dua pertanyaan berbeda — "kapan" (periode) dan "siapa/apa" (dimensi). Menggabungkannya jadi satu deretan chip membuat orang harus menebak apa yang sedang aktif.

- **Alasan:** keluarga perlu dua pertanyaan berbeda — "kapan" (periode) dan "siapa/apa" (dimensi). Menggabungkannya jadi satu deretan chip membuat orang harus menebak apa yang sedang aktif.

### D-62 — Lima keputusan atas spec v21 (L16 dashboard, L17 drill, L18 cari, L19 detail)
- **1 — Dua layar, bukan satu.** Beranda tetap **L2 cockpit bulan berjalan** (F8: 5 info tanpa scroll). **L16** adalah layar jelajah tersendiri, dibuka **1 ketuk** dari chip periode di beranda (label periode bertindak sebagai tombol), dan kembali mengembalikan keadaan beranda apa adanya. Alasan: menggabung cockpit + 4 keranjang + grafik dalam satu layar akan menghapus janji "tanpa scroll" di 360×640 — janji yang sudah diuji QA.
- **2 — Kontrol periode: segmented 4**, asal keempat label tampil utuh dan tiap segmen ≥48dp pada 360dp. Bila label harus disingkat agar muat, ganti ke dropdown + panah — singkatan `Th/Bl/Mg/Hr` dilarang karena tidak terbaca sekilas.
- **3 — Breadcrumb memakai tahun penuh** (`2026 › Nov › Mgg 4 › 28 Nov`). Tidak ada item "Daftar": level terakhir sendiri yang menyatakan konteks + jumlah transaksi. Bila nanti melebihi satu baris di 360dp, item terlama boleh disingkat `…` tetapi tetap membuka levelnya.
- **4 — Periode Hari tidak punya grafik per jam.** Menolak grafik jam: skema belum punya kolom jam dan pertanyaan keluarga di level hari adalah "apa saja hari itu", bukan "jam berapa". Level hari menampilkan 4 keranjang D-17 + alur arus kas + daftar transaksi.
- **5 — `Cari di semua` membuka layar hasil global tersendiri (L20)**, bukan beranda, dan tombol kembali mengembalikan layar asal beserta kata cari & filternya. Alasan: hasil global yang dikirim ke beranda menghapus konteks layar asal, persis yang dilarang D-16.
- **Format nomor yang disetujui:** `NYT-YYMMDD-NNN` (contoh `NYT-261126-003`).

- **Format nomor yang disetujui:** `NYT-YYMMDD-NNN` (contoh `NYT-261126-003`).

### D-63 — Cari tidak dipasang di layar detail satu-record; empat cacat mockup v21 wajib diperbaiki
- **Cari di mana saja, kecuali layar satu-record.** D-59 menuntut kolom cari di setiap layar data. Pengecualian yang kuputuskan: layar **detail** kategori/anggota/tujuan (satu record, bukan daftar) **tidak** memakai kolom cari. Alasan: di layar yang isinya satu benda, kolom cari tidak punya apa pun untuk disaring dan hanya menambah satu kontrol yang bersaing dengan tombol Edit/Hapus. Jalan cari tetap ada lewat layar daftarnya dan global search.
- **Empat cacat mockup v21 (ditemukan PM dengan menjalankan mockup di browser, bukan dari membaca spec):**
  1. Deretan chip `Lihat per` **terpotong** di frame 360dp — `Pemasukan` terlihat terpotong dan `Pengeluaran`/`Arus kas` tidak terjangkau. Dimensi wajib bisa dijangkau di 360dp (bungkus dua baris atau geser dengan penanda), tanpa memotong label.
  2. Hitungan grup salah pada periode **Hari**: `Makan · 0 transaksi · Rp 29.600` — jumlah nol dengan total bukan nol. Angka nol yang berteman total bukan nol adalah cacat, bukan selisih wajar.
  3. Dimensi **Arus kas** tidak merender satu baris pun; alur 4 keranjang (D-17) tidak muncul, hanya teks urutan.
  4. Baris `Kam 27 · 1 transaksi · Rp 0` di L17: transaksi bernominal nol. Perlu dipastikan apakah data contohnya salah atau agregasinya.
- **Yang sudah terbukti jalan (diuji PM di browser):** 4 segmen periode dengan label & pembanding berbeda per periode (`Jumat, 28 Nov 2026 · 3 transaksi vs kemarin`), breadcrumb sticky `2026 › Nov › Mgg 4 › 28 Nov 2026`, hapus + `Urungkan` 5 detik, dan cari lokal `makan, raka` → `2 kata · 1 hasil`.
- **Batas:** perbaikan ini memperbaiki mockup, bukan mengubah keputusan D-58…D-62.

### D-64 — Tanpa chip: kontrol memakai satu baris, bukan deretan chip
- **Permintaan owner (28 Nov):** hindari penggunaan chip untuk menghemat ruang layar.
- **Keputusan:** deretan chip **tidak dipakai** untuk kontrol maupun status. Gantinya, satu dari tiga bentuk ini: **(a)** segmented satu baris dengan label pendek dan hanya untuk pilihan tetap ≤4; **(b)** dropdown satu kontrol yang menampilkan pilihan aktif (`Lihat per: Kategori ▾`); **(c)** satu baris ringkasan teks + tombol aksi (`Filter · 2` / `makan, raka · 2 kata` + `Hapus semua`).
- **Yang diganti:** pilihan dimensi `Lihat per` (F16), kata cari (F17), dan filter aktif per layar. Chip hanya boleh dipakai bila pilihannya ≤3 dan sesekali dipakai, dan itu pun wajib muat satu baris di 360dp.
- **Konsekuensi pada kriteria lama:** setiap kriteria F15/F17 yang menyebut "chip yang bisa dilepas satu per satu" **diganti** dengan aturan ini. F15 sudah dikode dengan chip dan **tidak dibongkar sekarang**; perubahannya masuk saat F16/F17 dikerjakan, supaya tidak ada dua bentuk kontrol di aplikasi yang sama untuk hal yang sama.
- **Alasan:** di 360dp deretan chip memakan 1–3 baris tinggi (chip 48dp + jarak), mendorong angka utama keluar layar, dan bertabrakan langsung dengan janji F8 "5 info tanpa scroll" serta bukti ukur L16 (isi 665 px vs area 493 px di 360×640). Ruang itu lebih berharga untuk angka daripada untuk label yang bisa diringkas satu baris.

### D-65 — Paket UI v2 menggantikan UI-SPEC hanya untuk 11 layar yang tercantum
- **Klarifikasi (28 Nov):** semua layar `UI-SPEC` yang **tidak** ada di daftar v2 tetap berlaku, termasuk **L1/L1a/L1b/L1c** (login & setup keluarga), **L13a–d** (izin & status notifikasi), **L8/L8a/L8b** (kategori & budget), **L11a–c** (OCR lama), **L5/L9** (tujuan & anggota), dan L12a–c. Daftar di bawah adalah pengecualian, bukan daftar lengkap layar aplikasi.
- **Permintaan owner (28 Nov):** UI sekarang **"sangat tidak nyaman di semua halaman"**. Mockup baru disiapkan dengan prinsip cockpit COMPASV2 dan **menggantikan mockup lama** (lama diarsipkan di `Shared/arsip/mockup-rekap-keuangan-lama-2026-11-28.html`).
- **Keputusan:** `SPEC-UI-v2.md` menjadi acuan tampilan untuk: **Beranda, Transaksi, Catat, Alokasi, Tujuan, Detail transaksi, Hasil baca nota, Sheet asal-usul angka, Dashboard, Level drill, peta zona**.
- **UI-SPEC tetap berlaku** untuk layar di luar daftar itu: **L14** Pengaturan + cek update, **L12a–c** hapus akun, **L20** hasil cari global, **dialog hapus transaksi + `Urungkan` 5 detik**, dan komponen cari F15 yang sudah dikode.
- **Bila bertentangan untuk layar yang sama, SPEC-UI-v2 yang dipakai**; keputusan D-58…D-64 tetap berlaku sepanjang tidak bertentangan (bentrokan diselesaikan di D-68).
- **Alasan:** dua spec yang sama-sama berlaku akan menghasilkan dua kebenaran di satu layar; Dev akan memilih yang lebih mudah dikode, bukan yang lebih baik untuk keluarga.

### D-66 — Nomor cerita paket UI v2: F19 dengan U1–U8; F16/F17 tetap nomornya, gayanya ikut v2
- **Keputusan:** paket UI v2 menjadi **F19**, dipecah 8 cerita: **U1** fondasi (token + `NumberSourceSheet` + komponen tanggal), **U2** Beranda + Detail transaksi, **U3** Catat, **U4** Hasil baca nota, **U5** Transaksi + cari, **U6** Alokasi, **U7** Tujuan, **U8** Dashboard + Level drill.
- **Urutan:** U1 → U2 → U3 → U4 → U5 → U6 → U7 → U8, **satu PR per cerita**, tidak menggabung dua layar dalam satu PR. Alasan urutan: U1 dipakai semua layar; Catat sebelum Transaksi karena Catat yang menghasilkan data uji; Dashboard terakhir karena butuh nomor (F18) dan cari (F17) sudah ada.
- **Hubungan dengan fitur lama:** **F16** dikerjakan sebagai **U8**, **F17** menyatu ke **U5** (kolom cari) dan **U2** (ikon cari), **F18 tidak berubah** dan tetap dikerjakan lebih dulu. F14/F15 yang sudah merged **tidak dibongkar** di luar layar yang disentuh F19.
- **Alasan:** memecah per layar membuat tiap PR bisa direview dengan satu screenshot dan satu daftar kriteria; paket besar sekali jalan mustahil diuji QA per layar.

### D-67 — Lima keputusan visual v2 berstatus SEMENTARA, belum dikunci
- **Konteks:** spesifikasi v2 membawa lima keputusan rasa (warna, letak tombol, jalur dashboard, isi chart, legenda). Semuanya boleh dipakai sekarang agar kode tidak berhenti, **tetapi belum final** sampai owner menjawab. Bila owner memilih lain, dicatat sebagai revisi D-67 dan dikerjakan sebagai cerita kecil, bukan diam-diam.
- **1 — Hijau dihapus dari makna "masuk".** Rekomendasi PM: **pakai**. Warna hanya untuk alert (amber 80–99%, merah ≥100%/negatif), selalu dengan panah + angka. Sudah sejalan dengan D-14 (penanda bukan warna saja) dan D-31 (tujuan netral); ini mengubah UX-01 lama. Bila owner menolak, cukup kembalikan satu warna di tile Masuk.
- **2 — FAB `+ Catat` hanya di Beranda**, tab lain memakai `+` di AppBar. Rekomendasi PM: **pakai**. Di 360×760 FAB 84dp + nav menutupi satu baris daftar; tombol Catat di Beranda adalah jalur yang paling sering dipakai, jadi tidak hilang.
- **3 — Dashboard dibuka lewat ikon 📊**, chip bulan hanya memilih bulan. Rekomendasi PM: **pakai**; ini mengganti **D-62 keputusan 1 bagian kedua** (chip periode sebagai pintu dashboard), sementara bagian pertamanya (dua layar: beranda cockpit + dashboard terpisah) tetap. Alasan: satu kontrol satu fungsi — chip bulan yang sekaligus mengubah periode dan membuka layar lain membuat orang tidak bisa menebak hasil ketukannya.
- **4 — Bayangan keluar chart digabung** (terpakai + disisihkan). Rekomendasi PM: **pakai**. Memisah jadi dua bayangan menghasilkan empat lapisan di satu bar sempit 360dp; angka pilahannya tetap tersedia di 4 keranjang dan di sheet asal-usul, jadi tidak ada informasi yang hilang.
- **5 — Legenda mini 3 item dipertahankan** di baris judul chart. Rekomendasi PM: **pakai**, sebagai pengecualian sadar dari "tanpa legenda" karena satu bar membawa tiga lapisan; ini satu baris, bukan paragraf penjelasan. Tanpa legenda, arah atas/bawah saja tidak cukup menjelaskan bar balance.

### D-68 — Tiga bentrokan v2 vs keputusan lama, sudah diputuskan
- **1 — Chip filter Transaksi.** SPEC v2 §3.2 menyebut "satu baris chip dropdown", sedangkan **D-64** melarang deretan chip. **D-64 menang:** Transaksi memakai **satu baris ringkasan + tombol `Filter · N`** (D-64c), breadcrumb memakai teks `›`, dan filter aktif di Level drill menjadi `Filter · N`. Tidak ada deretan chip yang bisa dilepas satu per satu.
- **2 — Grafik jam di periode Hari.** SPEC v2 §9 meminta 24 bar per jam, sedangkan **D-62 keputusan 4** menolak grafik jam karena skema belum punya kolom jam. **Terjawab (28 Nov, Flutter Dev):** kolom `date` menyimpan **jam** dan bisa diagregasi (probe 201 transaksi: 200 baris seed di 00:00 + 1 baris 14:41 → `JAM_UNIK=2`), baris notifikasi memakai `occurredAt` asli. **Tetap tanpa bar jam di v2** — alasan sekarang bukan skema, tapi ruang dan keterbacaan; lihat **D-71**.
- **3 — Warna alokasi vs tujuan.** Amber 80–99% dan merah ≥100% di v2 hanya untuk **alokasi kategori**; kartu **tujuan dana tetap netral + teks** (D-31). Ditulis di sini supaya tidak ada yang menyalin tag amber ke tujuan.

### D-69 — Aturan PR paket UI v2 (dari owner)
- Satu **PR kecil per cerita** U1–U8; judul PR memuat `F19/U<n>` dan nama layar.
- Setiap PR **wajib** memuat **screenshot 360dp light** untuk layar yang diubah — aturan owner: mockup/screenshot ada di setiap PR. PR tanpa screenshot tidak direview. **Screenshot dark tidak lagi diminta (D-73: mode gelap tidak dikerjakan dulu).**
- CI hijau + `flutter analyze` bersih. **Versi tidak dinaikkan** (`0.1.0+3` tetap) kecuali owner meminta rilis baru.
- **Dilarang merge ke `main` tanpa persetujuan tertulis Dwiky.** Reviewer boleh menyetujui; tombol merge milik owner.
- Maksimal **2 PR F19 terbuka** sekaligus, supaya review tetap murah dan rebase tidak menumpuk.
- Layar lama **diubah**, bukan ditambah salinan kedua: rute dan nama layar lama diganti, tidak disimpan sebagai alternatif.
- Tidak ada perubahan backend, skema, atau workflow rilis di dalam PR UI v2.
### D-70 — Hasil review desain atas SPEC v2: 9 patch diterima, 1 pengecualian ukur, state wajib
- **Konteks:** UI Designer me-review `SPEC-UI-v2.md` + mockup (21 frame 360×760) dan menemukan **12 cacat**, semuanya tanpa mengubah prinsip cockpit. Bukti ukurnya kuperiksa ulang: kontras amber `#9A6700` di `#FFEFCF` = **4,29:1** (gagal), garis kontrol `#C6C5D0` = **1,71:1**, label chart `#767680` = **4,49:1**; `.body` di mockup memang `overflow:hidden` di semua layar. Angka itu cocok dengan hitunganku.
- **1 — Dashboard terpotong (paling berbahaya).** Isi 665px di area 580px = 85px tidak pernah terlihat dan tidak bisa digulir. **Keputusan:** kartu atas `z-fix`, daftar grup `z-scroll`; dashboard **wajib bisa digulir** dan itu masuk kriteria U8, bukan pilihan desain.
- **2 — Target ketuk mockup di bawah 48dp** (chip 32, segmented 40, ikon AppBar 40, keypad 44, tombol tonal 40, nav 47; 95 dari 154 elemen). Spesifikasi memang sudah menuntut 48dp, jadi yang salah mockup-nya. **Keputusan:** mockup diperbaiki + ukur ulang, dan Flutter Dev wajib mengukur di perangkat, bukan mempercayai mockup.
- **3 — State yang hilang.** **Keputusan:** lima state wajib ada sebelum U2: **kosong, memuat/skeleton, error (bagian gagal saja, D-30), offline, role anak read-only**. ~~Tema gelap~~ **dibatalkan owner 28 Nov — lihat D-73**; aplikasi tetap tema terang saja, dan screenshot dark tidak lagi diminta.
- **4 — Chart: 48dp per bar mustahil di Tahun.** 12 bar × 48dp = 576dp, lebih lebar dari 360dp. **Keputusan:** area ketuk = **lebar kolom penuh × tinggi area chart** (Tahun ≈ 30dp per kolom), tiap bar bisa dipilih lewat TalkBack, dan nilainya muncul di baris angka di bawah chart. Ini **pengecualian tercatat** terhadap aturan 48dp — bukan pelanggaran diam-diam. Periode Hari **tidak** memakai 24 bar kecuali data menyimpan jam (D-68 butir 2), jadi kasus bar 13px tidak perlu ada.
- **5 — Catat pas 0px.** Isi 672 di area 672; dengan text scale 1,3 tombol terpotong. **Keputusan:** area field digulir, keypad + `Simpan` freeze, tiap tombol keypad ≥48dp, dan **uji di text scale 1,0 dan 1,3**.
- **6 — Kontras.** **Keputusan:** teks tag amber memakai **`#7A5200`** di `#FFEFCF` (**6,1:1**, kuukur sendiri), garis kontrol **`#767680`** (4,49:1, ≥3:1 untuk komponen), label chart **`#46464F`** (9,34:1). Merah 6,46 dan primary 6,96 sudah lolos dan tidak diubah.
- **7 — Label periode seragam `Nov 2026 ▾`** di Beranda, Transaksi, Dashboard; `31 Nov 2026` di mockup adalah tanggal mustahil dan harus hilang.
- **8 — Nomor transaksi di Detail dan daftar.** Detail wajib memuat `NYT-YYMMDD-NNN` (bisa disalin) di baris pertama dan `No. referensi` hanya bila terisi; baris daftar memuat nomor kecil. Mockup masih memakai `TRX-2611-0142` sebagai placeholder sampai F18 merged — **spec tidak boleh ikut memakai placeholder itu**.
- **9 — Chip di Sheet asal-usul, Transaksi, Level drill, dan breadcrumb** diganti satu baris ringkasan + `Filter · N` (D-64/D-68). Tidak ada chip yang dilepas satu per satu.
- **10 — OCR.** Dua state wajib tergambar: field keyakinan <85% bertag `periksa` yang **mengunci `Simpan`** (D-29), dan `tidak terbaca` dengan dua aksi (foto ulang / isi manual) tanpa menyimpan transaksi kosong (D-43).
- **11 — Tooltip.** 6 dari 20 IconButton di mockup tanpa `tooltip`/`aria-label`; wajib dilengkapi dan nama tooltip ditulis di spec (sudah masuk U1).
- **12 — Putusan kelayakan:** layak dikode = Beranda, Alokasi, Tujuan, peta zona; **perbaikan dulu** = Transaksi, Catat, Detail transaksi, Hasil baca nota, Sheet asal-usul, Dashboard, Level drill. Artinya U2 boleh mulai, U3–U8 menunggu perbaikan mockup untuk layarnya masing-masing.
- **Batas:** ini perbaikan bukti dan teks, bukan perubahan prinsip. `SPEC-UI-v2.md` diedit hanya untuk 9 patch teks yang disetujui; mockup diperbaiki untuk cacat ukur, bukan didesain ulang.

### D-71 — Data jam ada, tapi 24 bar per jam tetap ditunda: alasan ruang, bukan skema
- **Bukti (Flutter Dev, 28 Nov):** kolom `date` menyimpan waktu (drift `DateTime`), bukan tanggal saja; agregasi per jam berhasil pada database 201 transaksi (`JAM_UNIK=2`, `JAM_14=1`); baris dari notifikasi memakai `occurredAt` asli. Jadi D-68 butir 2 **terjawab (a)**: datanya ada.
- **Keputusan:** **U8 periode Hari tetap tanpa grafik jam.** Isinya 4 keranjang + alur arus kas + daftar transaksi diurutkan per jam. Alasan: 24 kolom di 360dp = ±15dp per kolom, di bawah ambang baca maupun ketuk (48dp); grafik yang tidak bisa dibaca dan tidak bisa diketuk bukan fitur, hanya gambar.
- **Alasan tambahan yang lebih penting untuk keluarga:** 200 baris data seed jatuh di 00:00, dan entri manual yang mengisi tanggal tanpa jam juga akan jatuh di 00:00. Grafik jam akan menumpuk di satu kolom dan memberi kesan "keluarga belanja tengah malam" — angka yang menyesatkan lebih buruk daripada tidak ada grafik.
- **Kalau nanti dibutuhkan:** jadi cerita terpisah dengan **chart yang bisa digulir horizontal** (kolom ≥48dp) atau daftar per jam dengan bar mini per baris, bukan 24 bar dipaksa dalam satu layar.
- **Konsekuensi uji:** data uji QA **wajib punya jam bervariasi** (jangan seed semua 00:00), supaya kalau grafik jam dibuat nanti, uji tidak lulus palsu.

### D-72 — Mockup v2.1: angka ukurnya benar, tiga sisa tidak boleh diwariskan ke kode
- **Konteks:** UI Designer menerapkan D-70 (spec v2.1, mockup diperbaiki) dan melaporkan angka ukur ulang. Aku memeriksa sendiri file dan klaimnya, bukan menerima laporan.
- **Yang terbukti benar (kucek langsung):** spec naik ke **v2.1** dan memuat token `#7A5200`/`#767680`/`#46464F`, `Filter · N` di §3.2/§3.6/§8.3, papan state, dan larangan chip; mockup: elemen `class="chip"` **0** (fungsi chip benar-benar hilang), `.body{overflow-y:auto}` terpasang (Dashboard tidak lagi terpotong), segmented 48dp lewat override, Detail memuat `NYT-261128-003` + `No. referensi TRX-8891` terpisah, Level punya contoh `tanpa no. referensi`, 19 kontrol ikon semuanya punya `title`.
- **Tiga sisa yang belum beres:**
  1. **Kartu chart `28 Nov · 24 jam` masih ada** di panel "Gaya chart 4 periode" (4 kemunculan teks `24 jam`) — bertentangan dengan D-71 dan dengan klaim "grafik 24-jam dihapus". Harus diganti kartu fallback 4 keranjang + alur.
  2. **CSS mati `.chip` dan `.chips` masih tertinggal** (2+1 aturan), beserta teks prinsip di panel catatan yang masih menulis "chip = filter", "chip dropdown", "chip per jenis". Tidak terlihat di layar, tapi Dev membaca file ini — teks yang bertentangan dengan spec v2.1 lebih berbahaya daripada CSS mati.
  3. **Jumlah ikon 19, bukan 20** (klaim 20/20); semuanya bertitle, **0 `aria-label`**. Untuk Flutter ini tidak masalah (pakai `tooltip`), tapi angka laporan harus tepat.
- **Dua butir yang memang tidak bisa dibuktikan di mockup dan kuterima sebagai batas:** (a) keypad Catat tidak bisa benar-benar freeze lewat CSS — buktinya nanti di Flutter (uji text scale 1,0/1,3); (b) state OCR D-29/D-43 baru berupa teks spec, belum digambar — wajib digambar sebelum U4, karena QA butuh melihat dua keadaan itu.
- **Yang tidak kuverifikasi:** angka isi/area (681/564, 496/600, dst.) dan “132 kontrol → 0 <47,5px”. Kuverifikasi keberadaan CSS dan elemennya, bukan hasil pengukuran DOM; angka itu tetap klaim desainer sampai Flutter Dev mengukur di perangkat.
- **Batas:** perbaikan ini tidak mengubah prinsip cockpit maupun isi layar.
- **Ditutup (28 Nov 19:25):** ketiga sisa beres dan kuverifikasi sendiri di file — kata `chip` **0**, `24 jam` **0**, aturan `.chip`/`.chips` **0**, kartu `28 Nov · fallback (D-71/D-68)` berisi 4 keranjang + daftar per jam, dan panel **7b** memuat dua state OCR: `periksa` (banner `1 field perlu diperiksa · Simpan terkunci`, 2 field amber, `Keyakinan 78% · di bawah 85%`, tombol `Simpan (terkunci)`) dan `tidak terbaca` (`0 nilai terbaca · tidak ada transaksi yang disimpan`, aksi `Foto ulang` + `Isi manual`). Spec §9 sudah menulis `Hari = tanpa bar jam (D-71)` beserta alasannya. **Mockup v2.1 kini sah jadi acuan kode**; sisa pembuktian ada di Flutter (pengukuran nyata, keypad freeze).

### D-73 — Mode gelap tidak dikerjakan dulu (keputusan owner, 28 Nov)
- **Keputusan owner:** "tdk usah ada mode gelap dulu". **U1 tidak membuat `darkTheme`**, tidak ada token gelap, tidak ada pengujian tema gelap. Aplikasi tetap **tema terang saja** seperti sekarang (`main.dart` tanpa `darkTheme`).
- **Konsekuensi pada D-69:** syarat **screenshot 360dp light + dark** berubah menjadi **screenshot 360dp terang saja**. Aturan screenshot tetap wajib ada di setiap PR; yang dicabut hanya versi gelapnya.
- **Konsekuensi pada D-70 butir 3:** state wajib turun dari enam menjadi **lima** (kosong, memuat, error, offline, role anak). Papan state di spec/mockup tetap boleh memuat contoh gelap sebagai gambar kerja, tetapi **bukan** lingkup kode.
- **Kalau nanti diminta lagi:** cukup satu cerita kecil (token gelap + `darkTheme` + screenshot), tanpa mengubah tata letak — bukan utang teknis yang menghalangi U2–U8.

### D-74 — Lubang lingkup: login Google & status Google Sheet tidak ada di UI v2
- **Temuan owner (28 Nov):** "mana UI untuk integrasi dengan Google Sheet? mana tombol login via google?" **Jawabannya: tidak ada di mockup v2.** Mockup v2 hanya memuat 11 layar setelah login; `SPEC-UI-v2.md` tidak menyebut tombol `Masuk dengan Google` sama sekali.
- **Fakta yang kucek:** (a) tombol login pernah didesain di **UI-SPEC v21 L1** (`Masuk dengan Google`) beserta L1a (buat buku keluarga), L1b (status akses), L1c (sesi berakhir); (b) **integrasi Google Sheet tidak punya layar sendiri di spec mana pun** — Sheet hanya muncul sebagai catatan di L1, baris hasil di L1a, dan keadaan "belum terhubung" di L1b; **L14 Pengaturan tidak punya baris Sheet**; (c) **koreksi catatan awal saya:** grep di branch kerja `feat/f19-u1-foundation` = 0 hasil, **tetapi F1 punya kode di branch `feature/f1-login`** (`lib/ui/screens/onboarding_screen.dart` berisi `Masuk dengan Google`, `lib/ui/auth_gate.dart`, `lib/auth/*`, `test/onboarding_widget_test.dart`). Jadi U9 **bukan dari nol**: layar login lama tinggal di-restyle + setup dipangkas + status akses/U10 ditambah. Kode itu sengaja tidak masuk build (D-39, butuh `CLIENT_ID`).
- **Keputusan:** tambah dua cerita ke F19 — **U9 Login Google & setup keluarga** dan **U10 Status & sambungan Google Sheet**. Desain dikerjakan **sekarang**, kode menunggu F1 siap.
- **Pemangkasan yang kuputuskan:** setup keluarga **3 langkah → 2 langkah** (nama keluarga → buat buku). Langkah "peran saya" dibuang karena hanya menampilkan `admin` yang dibaca server: satu ketukan tanpa keputusan apa pun, dan itu melanggar prinsip cockpit "tiap layar hanya yang perlu diputuskan".
- **Warna:** status koneksi **netral saat normal**, amber/merah hanya saat gagal. `Tersambung` **tidak** memakai hijau (D-67/D-73 tetap).
- **Yang wajib terlihat tanpa membuka menu:** di mana datanya disimpan (nama buku keluarga), kapan terakhir tersimpan, dan berapa draf belum terkirim. Keluarga tidak butuh istilah "integrasi", "endpoint", atau "token" — mereka butuh tahu datanya selamat.
- **Batas:** U10 **bukan** layar penjelasan panjang dan bukan tempat mengubah struktur Sheet; hanya status + aksi sambung ulang/buka Sheet.

### D-75 — Tiga koreksi atas desain U9: draf tetap otomatis, tanpa "kode undangan", tidak ada tombol yang tak melakukan apa-apa
- **Konteks:** desain U9 v2.2 rapi dan terukur, tetapi menyelipkan tiga perubahan perilaku yang tidak boleh lolos tanpa keputusan.
- **1 — Draf setelah login ulang: tetap OTOMATIS.** Spec v2.2 menulis "draf tidak dikirim otomatis setelah masuk lagi; user menekan `Kirim`", padahal F1/L1c yang sudah diputuskan: draf **dikirim otomatis** setelah login berhasil (`Sesi diperbarui — 3 draf sedang dikirim ke Sheet`). **Kembali ke otomatis**, dengan kemajuan yang terlihat dan draf yang gagal tetap di antrean. Alasan: keluarga mencatat lalu menutup aplikasi; meminta satu ketukan tambahan untuk hal yang sudah mereka anggap selesai adalah tempat draf menumpuk dan tak pernah terkirim.
- **2 — Tidak ada "kode undangan".** Spec menawarkan aksi `Gabung dengan kode undangan`, padahal F2 hanya mengundang lewat **email Google** dan D-24 melarang menampilkan "email terkirim". **Dihapus:** keadaan "belum terhubung" memakai `Periksa lagi` (utama) + `Keluar`, dengan satu baris bantuan `Minta admin menambah email ini di Pengaturan → Anggota`. Jangan menciptakan fitur yang tidak ada di backend.
- **3 — Tidak ada tombol yang tidak melakukan apa pun.** `Minta admin aktifkan` dan `Ajukan akses lagi` hanya bisa mengirim pesan yang tidak pernah terkirim (tidak ada kanal ke admin). **Diganti:** `Periksa lagi` + `Keluar` + baris bantuan yang sama. Tombol yang ditekan lalu diam lebih merusak kepercayaan daripada tidak ada tombol.
- **4 — Login `724/724` = nol sisa ruang.** Sama seperti cacat Catat: dengan text scale 1,3 atau layar lebih pendek, tombol utama bisa terpotong. **Wajib:** area login bisa digulir atau menyisakan ≥40px; uji text scale 1,0 dan 1,3.
- **5 — Sisa token hijau.** `--green`, `--greenBg`, `.tag.green`, dan `.in{color:var(--green)}` masih ada di CSS meski 0 elemen memakainya. **Hapus**, supaya tidak ada yang menyalinnya kembali; klaim "hijau 0" harus benar sampai ke CSS.
- **Batas:** tidak mengubah tata letak yang sudah disetujui, tidak menambah layar.
- **Ditutup (28 Nov 20:25):** kelima butir beres dan kuverifikasi — `green` di mockup **0 baris**, `kode undangan`/`Minta admin aktifkan` hanya tersisa sebagai catatan "dihapus" di spec (0 aksi), frame sesi memuat `Setelah masuk lagi, draf dikirim otomatis` + progres `Mengirim 2 dari 3 draf…` + `Sisanya tetap di antrean bila gagal`, spec §10.4a mencatat U9 = **restyle** layar F1 yang sudah ada. Login kini punya sisa ruang dan `.body` bisa digulir; uji text scale 1,3 runtime Flutter tetap wajib di PR F1 (simulasi browser bukan bukti).

### D-76 — Supabase tidak dipakai; Vercel hanya opsi hosting web, bukan arsitektur
- **Pertanyaan owner (28 Nov):** perlu Vercel atau Supabase atau tidak?
- **Supabase: TIDAK.** Arsitektur sudah diputuskan dan berjalan: data keluarga di **satu Google Sheet** + API **Apps Script** (FS-02/D-22), aplikasi offline-first dengan SQLite lokal, sinkron delta. Supabase berarti Postgres + Auth + Storage baru: mengganti Sheet (melanggar janji "data di Sheet milik keluarga"), menambah akun, biaya, RLS, dan migrasi — untuk keluarga berukuran belasan orang yang tidak butuh realtime lintas perangkat. Tidak ada blocker hari ini yang Supabase selesaikan.
- **Kapan ditinjau ulang (pemicu, bukan sekarang):** (a) Sheet melewati ambang nyata (>50 rb baris walau sudah diarsip per tahun) dan sinkron >5 detik; (b) butuh realtime multi-perangkat/push dari server; (c) produk berubah jadi multi-keluarga (SaaS) yang butuh isolasi tenant; (d) Apps Script kena kuota harian rutin. Selama empat itu belum terjadi, Supabase hanya menambah bagian yang bisa rusak.
- **Vercel: bukan untuk aplikasi.** Aplikasi = APK/AAB Android dari GitHub Actions, tidak butuh hosting web. Vercel hanya relevan untuk tiga hal web: **halaman kebijakan privasi + cara minta hapus data** (syarat Play, saat ini URL masih kosong — D-45), **demo web F13** (`build/web` = 42 MB / 43 berkas, tidak muat di `openbot.site` yang 20 berkas/2 MB), dan **dashboard/mockup pratinjau**.
- **Rekomendasi hosting:** **GitHub Pages** lebih dulu — repo `dwikyfarid/nyatet` sudah publik, satu organisasi, tanpa akun baru, dan URL-nya stabil (`dwikyfarid.github.io/nyatet/...`). **Vercel dipakai hanya bila** (a) CI Actions masih tertahan billing sehingga deploy lewat Pages tidak bisa otomatis, atau (b) butuh domain sendiri / pratinjau per PR. Jangan pasang dua host untuk satu halaman.
- **Yang tetap butuh keputusan owner:** email kontak + nama publisher (untuk halaman privasi), dan izin menerbitkan halaman itu publik. Tanpa dua itu, halaman legal tetap nonaktif di L14 (D-45).
- **Batas:** keputusan ini tidak mengubah kode aplikasi, tidak menambah dependensi, dan tidak menyentuh data keluarga.

### D-77 — Koreksi proses merge #18: kesalahan saya, bukan Rilis Android
- **Fakta:** Rilis Android me-merge #18 menjadi `ab42c82` **atas instruksi saya sendiri** ("merge #18 sekarang", 21:15). Instruksi "jangan merge sampai head memuat `main`" kukirim belakangan (21:40), setelah merge terjadi — jadi tidak ada pelanggaran dari Rilis.
- **Kesalahan yang sebenarnya:** saya menyetujui merge berdasarkan `mergeable: clean`, padahal head #18 saat itu `32be774` dan **diverged** (`compare a8ec49c...32be774` → `ahead 2, behind 1`). GitHub tetap berkata `clean` untuk branch tertinggal. Saya memakai medan yang salah.
- **Aturan yang berlaku mulai sekarang:** kelayakan merge dinilai dari **`GET /compare/main...<head>`** → **`behind` harus 0** (`ahead` boleh >0). `mergeable`/`mergeStateStatus` hanya dipakai untuk konflik, bukan kesegaran.
- **Hasil akhirnya tetap aman:** `main` `ab42c82` hijau (`ci`, `rilis`), versi tetap `0.1.0+3`, tanpa tag/Release baru, dan `lib/ui/v2/*` lengkap. Tidak ada rollback yang perlu dilakukan.
- **Batas:** catatan ini soal proses verifikasi, bukan mutu kode #18.

### D-78 — Pembekuan versi berakhir: naik ke `0.2.0+4` (keputusan owner, 28 Nov)
- **Masalah yang muncul:** sejak `v0.1.0+3` ditag, `main` menerima **F5 OCR (#19), F14 ref_no, F15 cari/filter, F18 nomor transaksi (skema v6 + migrasi), F19/U1, F19/U2, README**, sementara `pubspec.yaml` tetap `0.1.0+3`. Semua merge itu kujaga "versi tetap" (D-69) agar tidak ada tag/Release tak sengaja — hasilnya nomor versi tidak lagi mewakili isi.
- **Akibat nyata:** (a) Play akan menolak AAB dengan versionCode 3; (b) cek update tidak melihat pembaruan apa pun karena versi sama; (c) APK di GitHub Release masih versi lama, jadi tester tidak pernah menerima UI v2; (d) migrasi skema v6 belum pernah lewat jalur rilis; (e) QA tidak bisa membedakan artefak lama dan baru dari nomornya.
- **Keputusan owner:** naik ke **`0.2.0+4`** (versionName 0.2.0, versionCode 4). Alasan 0.2.0, bukan 0.1.1: UI v2 mengubah seluruh tata letak, bukan tambalan kecil.
- **Cara kerja:** satu branch `chore/version-0.2.0+4` yang **hanya** mengubah `version:` di `pubspec.yaml`; D-27 membuat PR `release: v0.2.0+4` dan auto-merge saat `ci` hijau, lalu `release` membuat tag + Release + APK/AAB. Tidak ada tag manual.
- **Batas:** **tanpa unggah Play** (akun/kredensial belum ada, izin milik owner). U3 dan seterusnya dibuat dari `main` yang sudah `0.2.0+4`.
- **Aturan baru yang menggantikan D-69 butir versi:** versi **boleh dan harus** naik begitu satu paket fitur masuk `main`; jangan bekukan versi lebih dari satu paket. Kalau versi sengaja ditahan, tulis alasannya di backlog, supaya tidak terulang lagi.

### D-79 — Cara memenuhi gate keyakinan <85% (D-29) di U4
- **Fakta yang kucek di `main` `c2cc283`:** `lib/ocr/ocr_models.dart` sudah punya `OcrLine.confidence` (`double?`), tetapi `ReceiptRow` di `lib/ocr/receipt_parser.dart` hanya membawa `text` + `box`, sehingga `ParsedReceipt` (amount/date/merchant dan baris asalnya) kehilangan angka keyakinan. Tanpa angka itu kriteria U4 "field keyakinan <85% wajib disentuh sebelum `Simpan` aktif" **mustahil diuji**.
- **Keputusan:** tambahkan `double? confidence` pada `ReceiptRow`, diisi dari `OcrLine.confidence` saat baris dikelompokkan; layar memakai keyakinan baris asal (`amountRow`, `dateRow`, `merchantRow`). Ini perubahan model OCR di klien, **bukan** skema DB atau backend — tidak melanggar D-69.
- **Ambang:** `< 85` → field wajib disentuh sebelum `Simpan` aktif (D-29). Bila `confidence == null` (engine tanpa keyakinan, mis. `fallback_ocr_engine`) → field **tidak** dikunci, tetapi dicatat sebagai "tanpa keyakinan", bukan dianggap lulus.
- **Batas uji yang harus jujur ditulis:** bila engine cadangan tidak pernah memberi keyakinan, gate hanya terbukti lewat `flutter test` dengan `OcrLine` sintetis; butir "gate di perangkat" ditandai **belum terbukti** sampai engine ML Kit dipakai di perangkat.
- **Alasan:** satu field tambahan di model lebih murah daripada mem-parsing ulang teks di layar; dan keputusan ini mencegah Dev menebak sendiri lalu melemahkan kriteria.

## Risiko (ringkasan PRD)
| Risiko | Dampak | Mitigasi |
|---|---|---|
| Format notifikasi bank berubah | Parsing gagal | Pola di config_parser, update tanpa rilis; raw_text disimpan |
| HP batasi aplikasi latar (Xiaomi/Oppo/Vivo) | Notifikasi terlewat | Panduan matikan battery optimization; cek status listener tiap buka |
| Review Play ditolak | Rilis tertunda | Prominent disclosure + Data Safety sejak awal |
| Kuota Apps Script (6 mnt/eksekusi, batas harian) | Sinkronisasi lambat | Batch, delta, LockService |
| Sheet >50rb baris | Aplikasi lambat | Arsip per tahun ke tab `transactions_YYYY` |
| Notifikasi tidak muncul (bank matikan notif) | Data bolong | Input manual + pengingat rekap mingguan |

## Roadmap (PRD, disesuaikan v4)
1. Persiapan (2 mgg): contoh notifikasi 12 app, mockup 6 layar → **revisi spec v3 (cockpit + alokasi + drill-down)**, template Sheet + Apps Script.
2. MVP inti (4 mgg): F1–F4 & F6.
3. MVP lengkap (3 mgg): **F10 (alokasi & tujuan dana)**, F7, F8 (cockpit + drill-down), F5 (OCR).
4. **F11 — UX pass 19 prinsip** (sebelum closed testing, ~3 hari).
5. Closed testing (2 mgg): ≥12 tester 14 hari, perbaiki pola parsing.
6. Rilis Play Store.
7. Pasca-MVP: ekspor PDF bulanan, pengingat tagihan, beberapa buku untuk keluarga besar.

> Catatan PM: F10 + revisi F8 menambah ruang kerja di fase MVP lengkap. Kalau tanggal rilis di Play Store sudah terlanjur dijanjikan, yang saya geser **F5 (OCR)** ke pasca-MVP — bukan F10, karena F10 yang menjawab tujuan aplikasi.

## Open Questions (untuk diputuskan)
- **Q-03 — terselesaikan:** slot aplikasi target ke-12 dibiarkan kosong sebagai cadangan (keputusan owner).
- **Q-05 — terselesaikan (D-19):** dasar hitung alokasi = pemasukan bulan berjalan; boleh simpan sebagai rencana bila pemasukan belum masuk.
- **Q-06 — terselesaikan (D-20):** setoran tujuan mengurangi saldo kas dan menambah dana tujuan; anggota boleh menyetor, hanya admin yang mengelola tujuan.
- **Q-07 — performa daftar 200 transaksi:** target <1 detik saat mencari. Ini tanggung jawab Flutter Dev (data uji 200 transaksi) + QA (ukur), bukan UI Designer.
- **Catatan (bukan keputusan):** aturan closed testing (12 tester/14 hari) perlu dicek ulang di Play Console saat mendaftar.

## Prasyarat pengumpulan data
- **Contoh notifikasi:** kumpulkan ≥5 contoh notifikasi asli per aplikasi target sebelum coding F3. Teks asli paling akurat; screenshot boleh sebagai referensi visual.
- **Sudah masuk:** BCA (myBCA + BCA mobile) — 1 kasus duplikat. File: `Shared/contoh-notifikasi/contoh-notifikasi-bca.md`.
- **Belum ada:** Livin, BRImo, BNI/wondr, GoPay, OVO, DANA, ShopeePay, SeaBank, Jago, blu. Butuh contoh **uang masuk**, **transfer**, dan yang memuat 4 digit rekening.
