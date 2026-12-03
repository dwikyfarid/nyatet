status: selesai

# REVIEW UI v2 — oleh UI Designer (desainer), 28 Nov 2026

Sumber: `SPEC-UI-v2.md`, `mockup-nyatet-v2.html` (dibuka di browser, 21 frame 360×760), PNG, BACKLOG F19 U1–U8 + D-65…D-69.
Metode: tiap `.phone` diukur (isi vs area `.body`), target ketuk diukur di DOM, kontras dihitung dari token hex. Prinsip cockpit tidak diubah.

## Temuan (12, urut dampak menurun)

1. `Dashboard` · isi 665px di area 580px → **85px terpotong** dan `.body` ber-`overflow:hidden` (tidak bisa digulir); kartu grup di bawah chart tidak pernah terlihat · keluarga tidak bisa membaca baris grup padahal itu pintu ke Level drill · jadikan area daftar `z-scroll` (overflow-y auto) + kartu atas `z-fix`, lalu ukur ulang 360×760 · mengubah prinsip? **tidak**.
2. `Semua layar` · target ketuk di bawah 48dp: chip **32**, segmented **40**, ikon AppBar **40**, keypad **44**, tombol tonal **40**, item nav **47** (95 dari 154 elemen terukur; sisanya bar/hero yang bukan target) · di HP 360dp keluarga salah tekan, khususnya keypad saat mencatat cepat · naikkan chip/seg/ikon/keypad/tonal ke 48 dan nav item ke 56 · mengubah prinsip? **tidak** (justru kriteria U1).
3. `Semua layar` · state **kosong, memuat (skeleton), error, offline, dark mode, role anak** tidak ada: 0 teks kosong, tidak ada skeleton/error/offline di CSS, tidak ada tema gelap, tidak ada tampilan read-only · QA tidak bisa menguji U2–U8 dan D-69 mewajibkan screenshot dark per PR · tambah satu papan state (bukan layar baru per fitur): skeleton setinggi kartu, banner error/offline, daftar kosong berisi periode + aksi, dan switch role anak · mengubah prinsip? **tidak**.
4. `Transaksi` + `Level drill` · masih deretan chip: `Nov 2026 ▾ · Jenis ▾ · Kategori ▾ · Anggota ▾` dan `Anggota: Bapak ✕`, breadcrumb pun `<span class="chip">` · sudah diputuskan **D-68** (D-64 menang) · koreksi teks §3.2 dan §8.3 di bawah + ganti mockup jadi satu baris ringkasan + `Filter · N` · mengubah prinsip? **tidak**.
5. `Detail transaksi` · hanya memuat `▼ Keluar · TRX-2611-0142`; **No. transaksi `NYT-YYMMDD-NNN` tidak ada** dan nomor referensi tidak dipisahkan · transaksi tidak bisa "disebut" ke bank/anak — justru alasan F18 ada · tambah baris `NYT-…` (bisa disalin) di atas `No. referensi` (hanya bila ada) · mengubah prinsip? **tidak**.
6. `Dashboard/chart` · lebar bar 12-periode ≈ **27px**, 24-jam ≈ **13px**; label 9px; ketuk bar jauh <48dp · periode Hari tidak terbaca dan tidak bisa diketuk tepat · pakai fallback **D-68 butir 2** (Hari tanpa grafik jam) dan beri area ketuk ≥48dp per bar (hitbox transparan, bukan lebar bar) · mengubah prinsip? **tidak**.
7. `Sheet asal-usul` · memakai deretan chip `Semua / ▲ 6 / ▼ 131 / ◆ 5` sebagai filter jenis · bertabrakan D-64/D-68 yang melarang chip filter, dan sheet adalah layar yang paling sering dibuka dari angka · ganti jadi satu baris ringkasan `▲ 6 · ▼ 131 · ◆ 5` + tombol `Filter · N` · mengubah prinsip? **tidak**.
8. `Kontras` · amber `#9A6700` di `#FFEFCF` = **4.29:1** (tag 10.5px → gagal 4.5:1); garis kontrol `#C6C5D0` di putih = **1.71:1** (batas kontrol butuh 3:1); label chart `#767680` di putih = **4.49:1** (borderline); merah 6.46, primary 6.96, teks sekunder 9.34 (lolos) · tag anggaran paling butuh keterbacaan justru paling rendah · tag amber naik ke 12sp/600 atau token teks `#7A5200`; border chip/segmented pakai `#767680`; label chart pakai `#46464F` · mengubah prinsip? **tidak**.
9. `Catat` + `OCR` · isi 672/672 dan 660/672 — **nol sampai 12px ruang**; dengan font scale 1.3 atau layar lebih pendek, keypad/simpan terpotong · mencatat di HP kecil gagal total, padahal ini layar paling sering dipakai · beri `z-scroll` pada area field + pastikan keypad `z-fix`; uji 1.0 dan 1.3 text scale · mengubah prinsip? **tidak**.
10. `Hasil baca nota` · belum menggambarkan **D-29 gate** (tidak ada field keyakinan rendah yang wajib disentuh; `Simpan` aktif) dan tidak ada **D-43 gagal total** · user bisa menyimpan bacaan ragu, atau tidak tahu apa yang terjadi saat OCR gagal — dua hal yang sudah diputuskan PM · tambah dua state: field `<85%` bertag `periksa` yang mengunci `Simpan`, dan state "tidak terbaca" yang menawarkan foto ulang/isi manual · mengubah prinsip? **tidak**.
11. `Semua AppBar` · 6 dari 20 IconButton tanpa `tooltip`/`aria-label` di mockup · aturan "tiap ikon punya tooltip" (U1) tidak terbukti, dan ikon tanpa label tidak terbaca TalkBack · lengkapi `tooltip` di mockup + tulis nama tooltip di spec · mengubah prinsip? **tidak**.
12. `Beranda/Transaksi/Dashboard` · label periode tidak konsisten: `1 Nov 2026 ▾`, `6 Nov 2026 ▾`, dan `31 Nov 2026` (tanggal tidak ada) · keluarga melihat tiga format dan satu tanggal mustahil; kepercayaan angka turun · satu format `Nov 2026 ▾` di semua tempat, tanggal contoh valid (`30 Nov`) · mengubah prinsip? **tidak**.

## Muat di 360×760 (isi vs area `.body`)
| Layar | Isi | Area | Sisa/lebih |
|---|---|---|---|
| Beranda | 496 | 600 | muat, sisa 104 |
| Transaksi | 508 | 600 | muat, sisa 92 |
| Catat | 672 | 672 | **pas, sisa 0** (risiko font scale) |
| Alokasi | 433 | 600 | muat, sisa 167 |
| Tujuan | 466 | 600 | muat, sisa 134 |
| Detail transaksi | 493 | 599 | muat, sisa 106 |
| Hasil baca nota | 660 | 672 | muat, sisa **12** |
| Dashboard | 665 | 580 | **lebih 85 → terpotong, tanpa scroll** |
| Level drill | 333 | 554 | muat, sisa 221 (mockup hanya 2 grup hari — bukan daftar penuh) |

Tidak ada layar yang bisa digulir di mockup (`overflow:hidden` di semua `.body`); jadi "muat" di atas berarti *kebetulan isinya pendek*, bukan terbukti tahan data panjang.

## Putusan per layar
| Layar | Putusan | Alasan satu baris |
|---|---|---|
| Beranda | **layak dikode** | satu hero + 3 tile + 2 kartu; hanya target chip/ikon & label bulan yang perlu diperbaiki |
| Transaksi | **perbaikan dulu** | filter masih 4 chip (D-68) dan baris hasil belum memuat nomor transaksi |
| Catat | **perbaikan dulu** | keypad 44dp, segmented 40dp, dan isi pas 0px — gagal di font scale |
| Alokasi | **layak dikode** | struktur kartu + daftar rasio sudah cockpit; cukup target ikon/chip |
| Tujuan | **layak dikode** | netral, angka kekurangan + perlu/bln jelas; uji gating `◆ Setor` per role |
| Detail transaksi | **perbaikan dulu** | No. transaksi `NYT-…` belum ada — melanggar F18/U2 |
| Hasil baca nota | **perbaikan dulu** | D-29 gate & D-43 gagal total belum tergambar |
| Sheet asal-usul | **perbaikan dulu** | chip filter jenis (D-64) dan target baris |
| Dashboard | **perbaikan dulu** | 85px terpotong tanpa scroll + chart 13–27px |
| Level drill | **perbaikan dulu** | chip filter + breadcrumb chip (D-68) |
| Peta zona | **layak dikode** | dokumen kerja, bukan layar aplikasi |

## Patch teks spec (tempel, jangan tulis ulang)
1. **§3.2** ganti: `Satu baris chip dropdown: Bulan, Jenis, Kategori, Anggota (Sumber masuk ke Jenis ▾ sebagai bagian kedua). Chip aktif = primaryContainer. Hapus panel filter terpisah.`
   → `Satu baris ringkasan filter: teks "Nov 2026 · Keluar · Makan & dapur · Semua anggota" + tombol "Filter · N" (membuka satu panel). Tidak ada deretan chip dan tidak ada chip yang dilepas satu per satu (D-64/D-68).`
2. **§8.3** ganti: `breadcrumb chip ... chip filter aktif (bisa dilepas) + urut`
   → `breadcrumb teks dengan pemisah › (bukan chip); filter aktif diringkas menjadi "Filter · N" + satu kontrol urut.`
3. **§9 tabel Hari** ganti: `Hari | 24 (jam 00–23) | tiap 3 jam`
   → `Hari | tanpa bar jam kecuali data menyimpan jam (D-68 butir 2); fallback: 4 keranjang + alur arus kas + daftar transaksi. Bila jam tersedia: 24 bar dengan hitbox ketuk ≥48dp.`
4. **§3.6** ganti: `chip per jenis`
   → `satu baris ringkasan jenis ("▲ 6 · ▼ 131 · ◆ 5") + tombol "Filter · N" (D-64).`
5. **§2 token** tambah setelah baris amber/red: `Teks tag amber memakai 12sp/600 atau token #7A5200 agar ≥4.5:1 di #FFEFCF; garis kontrol memakai #767680 (bukan #C6C5D0) agar ≥3:1.`
6. **§3.3 keypad** ganti: `Keypad angka sendiri (1–9, 0, 00, 000, ⌫, koma)`
   → `Keypad angka sendiri (1–9, 0, 00, 000, ⌫, koma), tiap tombol ≥48dp; area field dapat digulir, keypad tetap freeze.`
7. **§6.2** tambah setelah kalimat field tak terbaca: `Field dengan keyakinan <85% wajib disentuh sebelum "Simpan" aktif (D-29). Bila OCR gagal total, tampil state "tidak terbaca" dengan dua aksi: foto ulang atau isi manual — transaksi kosong tidak disimpan (D-43).`
8. **§3.1** tambah: `Label periode seragam "Nov 2026 ▾" di Beranda, Transaksi, dan Dashboard (bukan "1 Nov 2026"/"6 Nov 2026").`
9. **§3.1 / U2** tambah: `Bar aksi Detail memuat nomor transaksi "NYT-YYMMDD-NNN" (bisa disalin) di baris pertama dan "No. referensi" hanya bila terisi (F18).`


---

## Koreksi & status perbaikan (v2.1, D-70)

**Koreksi temuan 12 — DITARIK.** Angka `1`, `6`, `31` di depan "Nov 2026" bukan tanggal, melainkan **lingkaran penanda perubahan** (`.mk`) milik mockup. Jadi tidak ada "31 Nov 2026" yang mustahil dan tidak ada tiga format tanggal. Temuan 12 dinyatakan **tidak berlaku**; tidak ada pengganti karena pemeriksaan ulang tidak menemukan cacat tanggal.

**Status tiap temuan setelah v2.1:**
| # | Temuan | Status |
|---|---|---|
| 1 | Dashboard terpotong | **diperbaiki** — `.body` `overflow-y:auto`; Dashboard 681px isi di 564px area → menggulir, tidak terpotong |
| 2 | Target ketuk <48dp | **diperbaiki** — chip dihapus; segmented/ikon/tonal/keypad 48, nav 56; ukur ulang 132 kontrol → **0 <47.5px** |
| 3 | State & dark hilang | **diperbaiki** — papan state (kosong/skeleton/error/offline/role anak) + tema gelap di mockup; §1 spec ditambah tabel papan state |
| 4 | Chip filter | **diperbaiki** — Transaksi, Level, breadcrumb, Sheet → ringkasan + `Filter · N`; `.chip` di mockup = **0** |
| 5 | Detail tanpa nomor | **diperbaiki** — `No. transaksi NYT-261128-003` (+ salin) lalu `No. referensi TRX-8891`; Level punya satu baris `… · tanpa no. referensi` |
| 6 | Chart 13–27px | **diperbaiki sebagian** — grafik 24-jam dihapus (fallback D-68), hitbox kolom penuh 18 kolom dipasang; **lebar kolom Tahun tetap ≈30dp** (pengecualian dicatat di §9 + D-70 butir 4) |
| 7 | Chip di Sheet | **diperbaiki** — ringkasan `▲ 6 · ▼ 131 · ◆ 5` + `Filter · 3` |
| 8 | Kontras | **diperbaiki** — teks tag amber `#7A5200` (6,1:1), garis kontrol `#767680` (4,49:1), label chart `#46464F` (9,34:1) |
| 9 | Catat/OCR mepet | **sebagian** — `.body` dapat digulir; keypad tetap di akhir aliran (bukan freeze), jadi Catat masih 672/672 |
| 10 | OCR D-29/D-43 | **teks spec diperbaiki**; state di mockup belum digambar (hanya field kategori amber) |
| 11 | Tooltip | **diperbaiki** — 20/20 IconButton punya `title`/`aria-label` |
| 12 | Tanggal | **ditarik** (lihat koreksi di atas) |

**Sisa yang belum bisa dipenuhi di mockup:** (a) keypad Catat belum benar-benar freeze — butuh struktur dua area (field scroll + keypad tetap), bukan sekadar CSS; (b) state OCR D-29 (field `<85%` mengunci `Simpan`) dan D-43 (gagal total) belum digambar sebagai layar; teksnya sudah ada di spec §6.2.


### D-72 (tiga sisa ditutup)
| Butir | Hasil |
|---|---|
| 1. Kartu `28 Nov · 24 jam` | **dihapus**, diganti kartu `28 Nov · fallback (D-71/D-68)`: 4 keranjang + 1 baris alur + teks daftar per transaksi. `24 jam` di panel chart = **0** (seluruh file = 0) |
| 2. CSS + kalimat chip | `.chip{}`, `.chip.on{}`, `.chips{}` dihapus; kata `chip` di file = **0**; 4 kalimat prinsip + 1 kalimat chart diperbaiki ke `Filter · N` / ringkasan jenis / `Hari tanpa bar jam` |
| 3. State OCR | panel **7b** ditambah, 2 keadaan: **(a) `periksa` (D-29)** — 2 field + tag `periksa`, keyakinan 78%, `Simpan (terkunci)`; **(b) `tidak terbaca` (D-43)** — foto buram, 0 nilai terbaca, aksi `Foto ulang` + `Isi manual` |
| Koreksi angka | IconButton diukur **26** setelah panel 7b (23 sebelum), semua bertitle; angka 20/20 di laporan sebelumnya salah hitung, bukan 19 vs 20 yang perlu diperdebatkan |


### D-73 (mode gelap ditunda)
- Spec §1: baris **Tema gelap** ditandai *ditunda — bukan lingkup kode (D-73)*, tidak dihapus; judul tabel jadi **lima keadaan wajib**, tema gelap di luar hitungan.
- Spec §8.4: `screenshot 360dp light/dark` → **`screenshot 360dp terang`** (+ catatan mode gelap ditunda).
- Mockup: panel 12b tetap ada, caption + label di dalam ponsel: `Tema gelap — contoh kerja, tidak dikode (D-73)`.
- Sisa penyiratan mode gelap di spec: **tidak ada** (`grep -i 'gelap|dark' SPEC-UI-v2.md` → 3 baris, semuanya menyebut D-73).


### D-74 (U9 + U10 ditambahkan)
- Spec → **v2.2**: §10 U9 (login, setup **2 langkah**, status akses 3 keadaan, sesi berakhir, lima state), §11 U10 (baris Sheet di Pengaturan, 4 status, 3 aksi, banner Beranda), plus 5 baris baru di §7.2. Perilaku diambil dari UI-SPEC L1/L1a/L1b/L1c, gaya v2.
- Mockup: **9 frame** baru — 13 login, 13b login 5 state, 13c setup langkah 1, 13d setup langkah 2 (idempoten), 13e status akses, 13f sesi berakhir, 14 Pengaturan/baris Sheet, 14b 4 status koneksi, 14c banner Beranda gagal sinkron.
- Ukur 360×760 (isi/area): 724/724 · 416/672 · 656/672 · 656/672 · 438/672 · 656/672 · 361/672 · 316/672 · 309/600. Target ketuk: 172 kontrol, **0 <47.5px**; 0 chip, 0 hijau, 0 IconButton tanpa tooltip (34 ikon).


### D-75 (lima koreksi U9/U10)
1. Draf otomatis: spec §10.4 + frame 13f (`Setelah masuk lagi, draf dikirim otomatis`, kartu progres `Sesi diperbarui · 2/3` / `Mengirim 2 dari 3 draf…` / `Sisanya tetap di antrean bila gagal`). Tombol `Kirim` per draf tidak ada.
2. `Gabung dengan kode undangan` dihapus → `Periksa lagi` + `Keluar`. Tidak ada kode undangan di mockup/spec.
3. `Minta admin aktifkan` dan `Ajukan akses lagi` dihapus → `Periksa lagi` + `Keluar`, dengan satu baris bantuan `Minta admin menambah email ini di Pengaturan → Anggota` (sekali per layar).
4. Login: sisa ruang bawah **64px** (≥40), `.body` `overflow-y:auto`; simulasi text scale 1,3 → tombol tetap 48×316, tidak terpotong. Uji runtime Flutter tetap wajib.
5. Token hijau dibersihkan: `--green`, `--greenBg`, `.tag.green`, `.in{color:var(--green)}` dihapus; aturan CSS berisi "green" = **0**.
- Catatan: F1 sudah ada kode (`feature/f1-login`, onboarding_screen.dart + auth_gate.dart) → spec §10.4a menandai ini **restyle layar yang ada**, bukan layar baru; tidak ada frame duplikat.
