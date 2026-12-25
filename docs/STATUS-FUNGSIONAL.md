# Status fungsional ↔ uji

Peta fitur Nyatet ke kode dan tes yang membuktikannya. Status diambil dari isi `lib/` dan `test/` (per versi `0.2.0+4`), **bukan** dari klaim backlog. Cara menjalankan tes: [`UJI.md`](UJI.md). Sumber definisi fitur: [`produk/BACKLOG-Rekap-Keuangan-Keluarga.md`](produk/BACKLOG-Rekap-Keuangan-Keluarga.md).

Status: **selesai** (kode + tes otomatis), **sebagian** (ada yang belum/tak terbukti), **ditunda** (sengaja, ada keputusan), **belum** (tidak ada kode).
Kolom "Uji" memakai nama berkas di `test/` kecuali disebut lain; `—` = tidak ada tes otomatis.

## Fondasi

| ID | Fitur | Status | Kode utama | Uji |
|---|---|---|---|---|
| FS-01 | DB lokal offline-first + antrean sinkron | sebagian: mesin sinkron + antrean ada, tetapi transport yang terpasang hanya `NoopSyncTransport` (backend belum terhubung, D-39) | `lib/data/database/app_database.dart`, `lib/data/sync/sync_engine.dart`, `sync_transport.dart`, `sync_scheduler.dart` | `sync_engine_test`, `sync_contract_test`, `transaction_repository_test`, `migration_test` |
| FS-02 | Backend Apps Script + role di server | ditunda (D-39, D-55): bukan bagian repo ini | — (kontrak di `lib/data/sync/sync_transport.dart`) | `sync_contract_test` (hanya sisi klien) |

## Fitur produk (F1–F19)

| ID | Fitur | Status | Kode utama | Uji |
|---|---|---|---|---|
| F1 | Login Google & setup keluarga | ditunda (D-39): tidak ada kode login di `main`; kode lama hanya di branch `feature/f1-login` | — | — |
| F2 | Undang anggota | ditunda (D-39, D-24) | — | — |
| F3 | Tangkap notifikasi bank/e-wallet | sebagian: myBCA, Livin' by Mandiri, GoPay. Teks nyata yang teruji: myBCA masuk/keluar, Livin' masuk/keluar, GoPay menerima/isi saldo; GoPay keluar masih perkiraan. Layanan Android belum diuji di HP | `android/.../NotificationCaptureService.kt`, `lib/domain/notification_parser.dart`, `lib/data/notification/*` | `notification_parser_test`, `notification_capture_test`, `notification_reader_test` |
| F4 | Antrean konfirmasi draf | selesai | `lib/data/repository/draft_repository.dart`, `lib/ui/screens/draft_queue_screen.dart` | `draft_repository_test`, `draft_queue_widget_test` |
| F5 | Foto nota (OCR) | sebagian: pipeline + parser + fallback teruji dengan engine palsu; OCR asli di perangkat tidak teruji otomatis | `lib/ocr/*`, `lib/ui/screens/receipt_scan_screen.dart`, `lib/ui/widgets/receipt_thumbnail.dart` | `receipt_parser_test`, `receipt_ocr_test`, `u4_ocr_test` (hanya tombol & thumbnail) |
| F6 | Input manual & CRUD + hak akses | selesai | `lib/domain/transaction_service.dart`, `lib/domain/access_policy.dart`, `lib/data/repository/transaction_repository.dart` | `transaction_service_test`, `access_policy_test`, `transaction_repository_test` |
| F7 | Kategori & budget bulanan | selesai | `lib/domain/budget_repository.dart`, `lib/ui/screens/budget_screen.dart` | `budget_test`, `allocation_spend_test` |
| F8 | Dashboard cockpit bulanan | selesai | `lib/ui/screens/cockpit_screen.dart`, `lib/domain/report_service.dart` | `home_and_detail_test`, `fab_cockpit_test`, `refresh_money_test`, `report_allocation_test` |
| F9 | Kepatuhan Play & privasi | sebagian: tautan legal nonaktif sampai URL terbit (D-45); halaman privasi belum terbit | `lib/config/app_links.dart`, `lib/ui/legal_links.dart` | `legal_links_test`, `settings_widget_test` |
| F10 | Alokasi dana & tujuan dana | selesai | `lib/domain/allocation_repository.dart`, `lib/domain/goal_math.dart`, `lib/ui/screens/allocation_screen.dart`, `goals_screen.dart` | `report_allocation_test`, `allocation_copy_test`, `goal_math_test` |
| F11 | UX pass (UX-01…19) | sebagian: sebagian prinsip terukur otomatis (overflow, skala teks 1.0/1.3, target ketuk); ukuran di perangkat tidak | seluruh `lib/ui/` | `screens_smoke_test`, `ui_audit_fixes_test`, `u1_foundation_test`, `screen_harness_test` |
| F12 | Hapus akun & data | ditunda (D-39): hanya tautan "hapus data" di Pengaturan; tidak ada akun untuk dihapus | `lib/ui/screens/settings_screen.dart`, `lib/config/app_links.dart` | `settings_widget_test` (hanya tautan) |
| F13 | Demo web | belum: tidak ada target web (D-41, terpisah dari produk) | — | — |
| F14 | Nomor referensi bank | selesai | `lib/data/database/app_database.dart` (kolom `ref_no`), `lib/data/repository/transaction_repository.dart` | `transaction_repository_test`, `migration_test`, `search_filters_test` |
| F15 | Pencarian global, filter, urutan | selesai | `lib/domain/search_service.dart`, `lib/domain/transaction_filters.dart`, `lib/ui/screens/global_search_screen.dart` | `search_filters_test`, `f15_filter_widget_test` |
| F16 | Dashboard tahun → bulan → minggu → hari + drill | selesai (lihat U8) | `lib/domain/period_report.dart`, `lib/ui/screens/dashboard_screen.dart`, `level_drill_screen.dart` | `period_report_test`, `u8_dashboard_test` |
| F17 | Kolom cari + banyak kata (koma, AND) | selesai | `lib/domain/search_service.dart`, `lib/ui/screens/transactions_screen.dart` | `search_filters_test`, `u5_transaksi_test`, `f15_filter_widget_test` |
| F18 | Nomor transaksi `NYT-YYMMDD-NNN` | selesai | `lib/domain/txn_number.dart` | `txn_number_test`, `migration_test` |
| F19 | Paket UI v2 | sebagian: U1–U8 selesai, U9/U10 ditunda; mode gelap tidak dikerjakan (D-73) | `lib/ui/v2/*` | lihat tabel U |

## Paket UI v2 (U1–U10)

| ID | Layar/komponen | Status | Kode utama | Uji |
|---|---|---|---|---|
| U1 | Token v2, `NumberSourceSheet`, tanggal, papan state | selesai | `lib/ui/v2/tokens.dart`, `number_source_sheet.dart`, `date_field.dart`, `state_views.dart` | `u1_foundation_test`, `u1_golden_test`* |
| U2 | Beranda cockpit + detail transaksi | selesai | `lib/ui/screens/cockpit_screen.dart`, `lib/ui/widgets/transaction_detail.dart` | `home_and_detail_test`, `u2_golden_test`*, `screens_smoke_test` |
| U3 | Catat (keypad) | selesai; "keyboard sistem tidak muncul" hanya bisa dibuktikan di perangkat (resep M4) | `lib/ui/screens/quick_add_screen.dart` | `u3_catat_test` (keypad ≥48dp, skala 1.0/1.3; tes golden `U3 catat 360dp light` → `u3_catat_light.png`, `skip: Platform.isLinux`) |
| U4 | Hasil baca nota | sebagian: layar `ReceiptScanScreen` (gerbang keyakinan <85%, state gagal total) **tidak punya tes widget**; hanya parser, service, tombol, thumbnail | `lib/ui/screens/receipt_scan_screen.dart`, `lib/ocr/receipt_parser.dart` | `u4_ocr_test`, `receipt_ocr_test`, `receipt_parser_test` |
| U5 | Transaksi (v2 + cari) | selesai | `lib/ui/screens/transactions_screen.dart`, `lib/ui/v2/day_grouped_list.dart` | `u5_transaksi_test`, `f15_filter_widget_test` |
| U6 | Alokasi | selesai | `lib/ui/screens/allocation_screen.dart` | `u6_alokasi_test`, `allocation_copy_test` |
| U7 | Tujuan | selesai | `lib/ui/screens/goals_screen.dart`, `lib/domain/goal_math.dart` | `u7_tujuan_test`, `goal_math_test` |
| U8 | Dashboard + level drill | selesai | `lib/ui/screens/dashboard_screen.dart`, `level_drill_screen.dart`, `lib/ui/v2/balance_chart*.dart` | `u8_dashboard_test`, `period_report_test` |
| U9 | Login Google & setup keluarga | ditunda (D-39, D-74, D-75): menunggu backend + `CLIENT_ID` | — | — |
| U10 | Status & sambungan Google Sheet | ditunda (D-39, D-74): menunggu backend | — | — |

\* Golden dilewati di Linux/CI (`skip: Platform.isLinux`); hanya berjalan di macOS/Windows. Lihat [`UJI.md`](UJI.md).

## Distribusi & rilis (REL-01…05)

| ID | Fitur | Status | Kode utama | Uji |
|---|---|---|---|---|
| REL-01 | Repo publik + CI (analyze + test) | selesai | `.github/workflows/ci.yml` | CI itu sendiri |
| REL-02 | Otomasi rilis (versi → PR → tag → Release) | selesai (hanya terbukti lewat jalannya workflow) | `.github/workflows/release-pr.yml`, `release.yml`, `docs/RILIS.md` | — (resep M5) |
| REL-03 | Cek update + verifikasi APK (sideload) | selesai; verifikasi sertifikat native butuh perangkat | `lib/update/*`, `lib/ui/widgets/update_dialog.dart`, `android/.../MainActivity.kt` | `update_test`, `settings_widget_test`, `integration_test/update_verify_test.dart` (emulator, resep M3) |
| REL-04 | Build play tanpa cek update | selesai | `lib/main_play.dart`, `lib/main_sideload.dart`, `lib/main.dart` | `entrypoint_test`, `legal_links_test` (P2), `settings_widget_test` |
| REL-05 | Kunci tanda tangan rilis stabil | sebagian: build rilis gagal tanpa `key.properties` (kode Gradle); stabilitas sertifikat antar-rilis tidak teruji otomatis | `android/app/build.gradle.kts` | — (resep M5) |
| — | Alat uji tak ikut build rilis (D-47) | selesai | `lib/config/dev_tools.dart` | `dev_tools_gate_test` |

## Fitur tanpa tes otomatis

F1, F2, F3, F12 (hanya tautan), F13, U9, U10, REL-02, REL-05, dan sebagian F5/U4 (layar hasil nota dan OCR asli). F1/F2/F12/U9/U10 ditunda (D-39); F3 dan F13 belum ada kode.

## Resep uji manual (perangkat nyata)

| # | Yang diuji | Langkah | Lulus bila |
|---|---|---|---|
| M1 | F3 notifikasi bank | Pasang APK `play` (APK `sideload` tidak memuat pembaca notifikasi karena diblokir Play Protect). Android 13+ (APK luar Play): Info aplikasi → ⋮ → Izinkan setelan terbatas. Lalu Beranda → "Catat otomatis mati · Aktifkan" dan nyalakan Nyatet. Tutup app, lakukan satu transaksi di myBCA/Livin'/GoPay, buka lagi. | Draf muncul di Beranda dengan nominal, arah, tempat, waktu; teks notifikasi tidak tersimpan; promo/OTP tidak menjadi draf; cabut izin → tak ada draf baru. |
| M2 | F5/U4 kamera & OCR | Build `sideload` debug di HP. Catat → Foto nota → Kamera (lalu Galeri) → foto struk jelas, lalu foto buram/gelap. | Nominal diambil dari baris TOTAL (bukan TUNAI/KEMBALI); field keyakinan <85% amber dan harus disentuh sebelum Simpan aktif; foto buram → "tidak terbaca" + foto ulang/isi manual, tanpa transaksi kosong; thumbnail tampil di detail. Ulangi di HP 32-bit bila ada (fallback ML Kit). |
| M3 | REL-03 pasang update | `adb push foreign.apk` ke cache aplikasi, lalu `flutter test integration_test/update_verify_test.dart -d <emulator>` (lihat `UJI.md`). Lalu rilis uji: pasang versi lama, tunggu rilis baru. | APK bersertifikat lain ditolak; APK sah memunculkan dialog pasang, terpasang di atas versi lama tanpa uninstall, data tetap. |
| M4 | U3 keyboard sistem | Buka Catat di HP. Ketuk nominal. | Keyboard sistem tidak muncul; keypad sendiri + Simpan tetap terlihat di skala teks 1.3. |
| M5 | REL-02/05 rilis bertanda tangan | Naikkan `version:` di `pubspec.yaml` di branch non-main; tunggu PR rilis; merge. Unduh APK dari Release, `apksigner verify --print-certs`. | Tag `vX.Y.Z+build` dan Release terbuat; SHA-256 APK sama dengan catatan; sidik sertifikat sama dengan rilis sebelumnya; tanpa `key.properties` build rilis lokal gagal. |
