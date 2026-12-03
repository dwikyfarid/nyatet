Permintaan Dwiky (28 Nov 2026): UI sekarang "sangat tidak nyaman di semua halaman". Mockup baru dibuat Claude dengan prinsip cockpit COMPASV2 dan **menggantikan mockup lama**.

**File (semua di `Shared/Nyatet-Mockup-v2/`):**
- `SPEC-UI-v2.md` — spesifikasi lengkap (prinsip, token, 11 layar, peta zona, dashboard, gaya chart). Ini sumber utama.
- `mockup-nyatet-v2.html` — mockup interaktif (tombol "peta zona").
- PNG: `mockup-semua.png`, `peta-zona.png`, `dashboard-alur.png`, `chart-4-periode.png`, + satu PNG per layar.
- Mockup lama dipindah ke `Shared/arsip/mockup-rekap-keuangan-lama-2026-11-28.html`.

**Isi utama:**
1. Beranda cockpit: Sisa kas jadi satu-satunya hero, 3 tile keranjang, banner draf hanya bila >0, alokasi hanya yang ≥80% di atas.
2. Transaksi: satu baris chip filter, ringkasan hasil, grup per hari dengan header sticky.
3. Catat: keypad sendiri, grid 8 kategori tersering, tombol `📷 Foto nota` selalu terlihat → layar Hasil baca nota (OCR mengisi nominal/tanggal/merchant).
4. Alokasi & Tujuan dirapikan; layar Detail transaksi dengan bar Edit/Hapus freeze di bawah.
5. Setiap angka bisa diketuk → sheet asal-usul angka (rumus + transaksi penyusun).
6. Dashboard dibuka dari ikon 📊 di Beranda; chart baru: 1 bar = bayangan masuk ↑ + bayangan keluar ↓ + bar balance (merah bila <0). Tahun 12 bar, Bulan 4–5, Minggu 7, Hari 24.
7. Peta zona (global / freeze atas-bawah / scroll / deep dive) di SPEC §7.

**Keputusan yang masih menunggu Dwiky** (pakai rekomendasi ini dulu, jangan kunci sampai Dwiky jawab):
- Hijau dihapus dari makna "masuk" (warna hanya untuk alert) — ubah UX-01.
- FAB "Catat" hanya di Beranda; tab lain pakai `+` di AppBar.
- Dashboard dibuka lewat ikon 📊, bukan chip bulan (ubah D-62).
- Bayangan keluar di chart digabung (terpakai + disisihkan) atau dipisah.
- Legenda mini chart dipertahankan.

**Yang diminta dari PM Keuangan:**
1. Catat di BACKLOG sebagai paket UI v2 (decision log baru), tandai `UI-SPEC-Rekap-Keuangan-Keluarga.md` digantikan untuk layar yang ada di SPEC-UI-v2.
2. Teruskan ke UI Designer (review cepat, tanpa mengubah prinsip) dan Flutter Dev (implementasi, urutan di SPEC §4: token + NumberSourceSheet + komponen tanggal → Beranda → Catat+OCR → Transaksi → Alokasi → Tujuan → Dashboard).
3. Satu PR kecil per layar, wajib screenshot 360dp light/dark di PR (aturan Dwiky: mockup/screenshot di setiap PR).
4. Jangan merge ke main tanpa persetujuan Dwiky.

Jawab singkat: apa yang kamu catat, dan dikirim ke agen mana.
