# App vs mockup UI v2 — 3 Des 2026 (main + PR #23)

| Layar | Sesuai mockup | Masih beda |
|---|---|---|
| Beranda | hero Sisa kas, 3 tile, chip bulan, ⚙, FAB, banner draf hanya bila ada | kolom cari besar (mockup: ikon ⌕); ikon 📊 Dashboard; ⓘ di Sisa kas; tile tanpa latar kotak; banner beda teks & posisi (di bawah, mockup di atas alokasi); baris alokasi tanpa tag amber/merah & angka `2,08 / 2 jt`; kartu "Aset keluarga" (mockup: "Tujuan", `62% · kurang 3,8 jt`, `✓ tercapai`) |
| Transaksi | + di AppBar, tanpa FAB | chip Bulan/Jenis/Kategori/Anggota (app: TextField + tombol Filter + chip aktif); ringkasan `▲ · ▼`; grup per hari + total harian; ikon kategori; sub `Kategori · Anggota · jam`; nominal `▼ 87.000` (app pakai email & tanggal penuh) |
| Catat | segmented, Foto nota, keypad sendiri, catatan | ✕ dan ⋯ di AppBar; nominal di tengah + label; sisa alokasi kategori (merah ▼); ikon di grid + urut tersering; tanggal **dengan jam** + pilih anggota; Simpan tinggi 2 baris di kanan keypad (app: tombol lebar di bawah) |
| Hasil baca nota | AppBar ← ⟳, foto + kotak, 4 field, amber "belum dipilih", item terbaca, Simpan | — praktis sama |
| Detail transaksi | nomor, nota, Edit/Hapus | app berupa bottom sheet, bukan layar penuh; kartu ringkas `▼ Keluar · nomor` + nominal besar; baris Kategori/Tanggal/Anggota/Sumber/Catatan; jejak "Dibuat … diubah"; Hapus merah; ikon bagikan |
| Alokasi | ✎ Kategori & budget | chip bulan (app teks statis); bar bertumpuk Alokasi/Tujuan/Belum + Salin dari bulan lalu; baris `terpakai / alokasi`, tag %, `Sisa`/`Lewat`, urut rasio |
| Tujuan | + buat tujuan | kartu Terkumpul; tenggat per tujuan; `Kurang · perlu /bln`; tombol `◆ Setor` lebar; `✓ tercapai` di kanan; app punya chip filter + dropdown urut (mockup tidak) |
| Dashboard + Level drill | — | belum ada sama sekali |

Ringkas: OCR sudah sesuai. Beranda & Catat sebagian. Transaksi, Detail, Alokasi, Tujuan, Dashboard masih tampilan lama — memang jatah U5–U8 yang belum dikerjakan.
