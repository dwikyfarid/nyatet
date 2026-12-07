# Desain: kantong, setup tujuan & alokasi, dan satu halaman catat

Tanggal: 7 Des 2026 · Diputuskan oleh Dwiky di thread brainstorming "Wajibkan tujuan & alokasi sebelum transaksi".

## Maksud
User baru harus langsung paham **apa fungsi Nyatet** dan apakah app ini menjawab kebutuhannya, sejak kesan pertama. Caranya: sebelum bisa mencatat transaksi, user menentukan tujuan dan alokasi dulu. Setelah itu, uang keluarga terlihat sebagai **kantong-kantong** yang bertambah dan berkurang mengikuti transaksi, jadi fitur "Setor" tidak diperlukan lagi.

## Keputusan Dwiky (7 Des 2026)
1. User harus menentukan tujuan + alokasi sebelum bisa membuat transaksi baru (alasan: kesan pertama).
2. Semua transaksi masuk dan keluar lewat **satu halaman** (Catat).
3. **Setor dihapus.** Diganti kantong kecil: tiap transaksi menambah atau memotong kantongnya.
4. Tiga layer: **(1) total kas → (2) kantong → (3) transaksi masuk & keluar.**
5. Uang masuk ditaruh dulu di **"Belum dibagi"** (ungroup), yang harus segera dibagi ke kantong supaya balance.
6. "Belum dibagi" yang masih berisi **cukup diingatkan**, tidak memblokir catat.
7. **1 kategori pengeluaran = 1 kantong.**
8. Sisa kantong **terbawa ke bulan berikutnya**.
9. Saldo kantong **dihitung dari riwayat** (pendekatan 1).

Usulan Claude yang belum dibantah Dwiky (anggap berlaku, boleh dikoreksi):
- Kunci tujuan+alokasi hanya **sekali saat setup awal**, sebagai langkah di gerbang onboarding yang sama (bukan gerbang kedua). Anggota yang gabung tidak menjalani langkah ini.
- Layar bagi **terisi otomatis sesuai alokasi** dari setup; user tinggal ubah lalu simpan.
- Kantong kategori **boleh minus** (tampil merah). Kantong tujuan **tidak boleh minus**, dan mengambil dari kantong tujuan hanya admin (meneruskan D-20/D-23).
- **Budget digabung ke kantong**: peringatan amber/merah dihitung dari sisa kantong, tipe `budget` (batas keras) dihapus.
- Transfer antar rekening sendiri tidak mengubah kantong.

## Mengubah keputusan lama
- D-15 (alokasi ≠ budget ≠ tujuan): alokasi, budget, dan tujuan kini satu konsep, yaitu kantong.
- D-17 (4 keranjang Masuk/Terpakai/Disisihkan/Sisa kas): "Disisihkan" hilang; diganti total kas + kantong + Belum dibagi.
- D-20/D-23 (anak boleh setor): setor hilang; membagi hanya admin.
- D-03 (anggota hanya lihat miliknya): kini bisa dilonggarkan admin untuk saldo kantong.
- `goal_deposit` / `goal_withdrawal` tidak dipakai lagi untuk transaksi baru.

## Pendekatan yang ditimbang
1. **Saldo dihitung dari riwayat (dipilih).** Pembagian uang dicatat sebagai baris "bagi". Saldo kantong = Σ bagi masuk − Σ bagi keluar − Σ pengeluaran kantong itu. Selalu cocok dengan riwayat, aman untuk sinkron banyak HP (tidak ada angka yang ditimpa), dan sisa otomatis terbawa ke bulan berikutnya.
2. **Saldo tersimpan** sebagai kolom yang diubah tiap transaksi. Cepat dibaca, tapi bisa meleset saat dua HP mencatat bersamaan (last-write-wins).
3. **Tabel alokasi bulanan berantai** (tabel `budgets` yang sekarang). Perubahan paling sedikit, tapi carry-over harus dihitung berantai antarbulan dan rawan salah.

## Model
**Kantong** ada dua jenis:
- Kantong kategori: satu per kategori `out` yang aktif.
- Kantong tujuan: satu per tujuan aktif (target, tenggat, alokasi bulanan tetap seperti sekarang).
- Ditambah satu kantong khusus **Belum dibagi**.

**Alokasi** = jumlah rencana per kantong per bulan, diatur saat setup dan bisa diubah. Dipakai sebagai isian awal layar bagi. Nilainya tidak berubah antarbulan kecuali diubah user.

**Baris "bagi"**: memindahkan nominal dari satu kantong ke kantong lain (termasuk dari/ke Belum dibagi). Ini bukan pemasukan atau pengeluaran: tidak mengubah total kas dan tidak dihitung di laporan masuk/keluar.

**Rumus**
- Total kas = Σ masuk − Σ keluar (semua waktu, tanpa transfer dan tanpa bagi).
- Belum dibagi = Σ masuk − Σ bagi dari Belum dibagi + Σ bagi ke Belum dibagi.
- Saldo kantong = Σ bagi ke kantong − Σ bagi dari kantong − Σ keluar yang memakai kantong itu.
- Invarian: Total kas = Belum dibagi + Σ saldo semua kantong. Wajib ada tes untuk ini.

**Transaksi**
- Masuk: tetap memilih kategori `in` (Gaji, dll.) untuk laporan; uangnya masuk ke Belum dibagi.
- Keluar: memilih kategori `out` = kantongnya. Keluar dari kantong tujuan (misalnya bayar liburan) memilih tujuan sebagai kantong; hanya admin, dan ditolak bila melebihi saldo kantong tujuan.
- Transfer antar rekening: tidak menyentuh kantong.
- Draf dari notifikasi dan OCR: alurnya sama, kantong = kategori yang dipilih saat konfirmasi.

## Alur layar
- **Setup awal (langkah gerbang onboarding).** Setelah keluarga dibuat, admin mengisi perkiraan pemasukan + uang sekarang, membuat ≥1 tujuan, dan mengisi alokasi ≥1 kantong. Status selesai dihitung dari data (ada ≥1 tujuan aktif dan ≥1 alokasi > 0), bukan bendera. Anggota melewati langkah ini. Gerbang = tahap 0 dari thread login (PR #29) (`OnboardingStep`, `ensureReadyToRecord`, plan `docs/superpowers/plans/2026-12-05-login-gabung-izin.md` di branch `claude/project-thread-3q42a9`). Posisi langkah: setelah Keluarga, sebelum Izin notifikasi (usulan; disepakati dengan thread login).
- **Beranda = layer 1 + 2.** Atas: Total kas. Di bawahnya baris Belum dibagi (merah bila > 0, ketuk → layar Bagi), lalu daftar kantong dengan saldo (merah bila minus, amber bila sisa ≤ 20% alokasi bulan ini). Ketuk kantong → layer 3.
- **Layer 3 = daftar transaksi kantong itu** (masuk/keluar dan bagi), memakai daftar transaksi yang sudah ada dengan filter kantong.
- **Layar Bagi.** Terbuka otomatis setelah menyimpan pemasukan, dan dari baris Belum dibagi. Isian awal = alokasi tiap kantong, dipotong bila uangnya tidak cukup. Bisa juga memindah antar-kantong (menutup kantong minus).
- **Catat** = satu halaman untuk Masuk / Keluar / Transfer. Tidak ada pilihan Setor.
- **Tujuan**: tetap menampilkan target, tenggat, progres (progres = saldo kantong tujuan). Tombol Setor dihapus.
- **Alokasi**: menjadi layar ubah alokasi per kantong (dipakai sebagai isian layar Bagi).
- **Kategori & budget**: tipe batas `budget` dihapus; peringatan pindah ke saldo kantong.
15. **Riwayat edit di detail transaksi.** Setiap edit menampilkan kapan, oleh siapa, dan apa yang berubah; nilai lama dicoret, nilai baru di sebelahnya (contoh: `~~Rp 50.000~~ Rp 45.000`). Sumber data: tabel `audit_logs` yang sudah ada (`ts`, `memberEmail`, `beforeJson`/`afterJson`), hanya field yang berubah yang ditampilkan, urutan terbaru di atas. Hapus juga tampil di riwayat beserta alasannya. Anggota melihat riwayat transaksi yang boleh dia lihat saja.

## Keputusan Claude (detail, boleh dikoreksi)
- **Data lama:** kantong mulai dihitung dari tanggal fitur aktif (cutover). Transaksi sebelum cutover tetap ada di riwayat dan laporan, tapi tidak masuk rumus kantong; Saldo pembuka = Total kas pada cutover, masuk ke Belum dibagi.
- **Keluarga lama** yang belum punya tujuan + alokasi ikut menjalani langkah setup sekali setelah update (konsisten dengan tujuan kesan pertama).
- **Urutan kerja:** gerbang tahap 0 dari thread login dibangun dulu; langkah setup ini menumpang di sana.
- **Kategori dinonaktifkan / tujuan selesai atau dihapus:** sisa saldonya otomatis dikembalikan ke Belum dibagi lewat baris bagi, supaya invarian tetap benar.
- **Isian layar Bagi** = alokasi bulan ini dikurangi yang sudah dibagi ke kantong itu bulan ini (gaji kedua tidak mengisi dobel). Amber diukur terhadap alokasi bulan ini.
- **Edit/hapus setelah dibagi** (pemasukan diturunkan, pengeluaran dipindah ke kantong tujuan, edit offline di dua HP): tidak diblokir. Saldo yang jadi minus (termasuk Belum dibagi atau kantong tujuan) tampil merah dengan ajakan menyeimbangkan. Aturan "kantong tujuan tidak boleh minus" hanya dicek saat mencatat pengeluaran baru.

## Keputusan Dwiky lanjutan (7 Des 2026)
10. **Hanya admin yang membagi** uang ke kantong. Pemasukan anggota tetap masuk Belum dibagi sampai admin membagi; layar Bagi tidak terbuka otomatis untuk anggota (anggota melihat "menunggu dibagi admin").
11. **Anggota melihat saldo kantong lewat setelan global** yang dinyalakan/dimatikan admin. Saat menyala: anggota melihat Total kas + saldo kantong, bukan rincian transaksi orang lain. Default mati (usulan Claude, sesuai D-03). Memperluas sakelar admin yang sudah ada "Tampilkan Alokasi untuk anak" (keputusan 3 Des), bukan sakelar baru.
12. **Setup hari pertama:** admin mengetik **perkiraan pemasukan per bulan** dan **uang yang ada sekarang** (masuk ke Belum dibagi sebagai saldo pembuka). Perkiraan pemasukan dipakai sebagai patokan isi alokasi.
13. **Rata-rata pemasukan dihitung app** dari transaksi: median pemasukan per bulan dari 3 bulan penuh terakhir (hitungan sederhana di HP, bukan ML, karena data per keluarga sedikit dan angkanya harus bisa dijelaskan saat diketuk). Muncul sebagai saran setelah ≥1 bulan penuh riwayat; admin bisa terima, ubah, atau abaikan.
14. **Alasan hapus transaksi.** Setiap hapus (soft delete) memilih satu alasan, disimpan di transaksi dan audit_log, lalu dihitung per alasan untuk bahan perbaikan:
    | Alasan | Bahan perbaikan |
    |---|---|
    | Dobel (2 app 1 bank, notif + manual, OCR + notif) | deteksi duplikat |
    | Salah baca notifikasi (nominal/arah salah, bukan transaksi: promo, info saldo, OTP) | parser / filter app |
    | Transfer ke rekening sendiri tercatat keluar + masuk | deteksi transfer |
    | Batal / gagal / refund | penanganan pembatalan |
    | Bukan uang keluarga (kantor, titipan, reimburse) | — |
    | Salah input manual / uji coba | UX Catat |
    | Lainnya (teks bebas wajib) | ditinjau manual |
    Builder memutuskan tampilan rekapnya (minimal: hitungan per alasan per sumber notif/ocr/manual, terlihat oleh admin, ikut sinkron agar bisa dianalisis di server).

## Non-goal
Kantong berisi beberapa kategori; pembagian otomatis tanpa konfirmasi; memblokir catat karena Belum dibagi; kantong per anggota.

## Diserahkan ke builder
- Bentuk penyimpanan baris bagi (tipe baru di `transactions` dengan kolom asal/tujuan kantong, atau tabel sendiri) — asalkan ikut sinkron dan audit_log seperti transaksi.
- Migrasi data lama: `goal_deposit` → bagi Belum dibagi→tujuan; `goal_withdrawal` → bagi tujuan→Belum dibagi; alokasi bulanan terakhir → alokasi kantong; baris `budget` dihapus.
- Skema server (backend dipindah ke Neon Postgres, 7 Des) untuk baris bagi, alasan hapus, dan setelan keluarga, berkoordinasi dengan thread "Pindahkan backend Nyatet ke Neon".
- Pembaruan laporan/dashboard yang memakai 4 keranjang D-17.
