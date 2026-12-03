# Panduan uji

Flutter **3.50.1** (stable), JDK 21 (lihat README). CI menjalankan `flutter analyze` lalu `flutter test` di Linux. Peta fitur ↔ tes: [`STATUS-FUNGSIONAL.md`](STATUS-FUNGSIONAL.md).

## Perintah

| Tujuan | Perintah |
|---|---|
| Dependensi | `flutter pub get` |
| Analisis statis | `flutter analyze` |
| Semua tes | `flutter test` |
| Satu berkas | `flutter test test/u8_dashboard_test.dart` |
| Satu tes (nama) | `flutter test test/u8_dashboard_test.dart --plain-name 'Lihat per'` |
| Acak urutan | `flutter test --test-randomize-ordering-seed random` |
| Integration test (emulator/perangkat) | `flutter test integration_test/update_verify_test.dart -d <id-perangkat>` |
| Simpan tangkapan layar | `flutter test --dart-define=WRITE_SCREENSHOTS=true test/u8_dashboard_test.dart` |

Daftar perangkat: `flutter devices`. Analyze dan test harus bersih sebelum commit.

## Harness layar

`test/helpers/screen_harness.dart` dipakai tes layar (U5–U8, `screens_smoke_test`). Layar 360x760 dp (DPR 3), tema `NyatetTheme.light()`, 200 transaksi `DevSeeder` dengan jam beku 28 Nov 2026 12:00 (bulan terpilih `2026-11`), update dimatikan, SharedPreferences kosong.

```dart
void main() {
  setUpScreenHarness();                       // muat font Roboto sekali
  testWidgetsScaled('Transaksi', (tester, scale) async {   // skala teks 1.0 dan 1.3
    final h = await pumpScreen(tester, const TransactionsScreen(),
        textScale: scale);
    expect(find.text('Nov 2026 ▾'), findsOneWidget);
    await tester.tap(find.text('Filter'));
    await settleScreen(tester, h);            // tangkap error setelah interaksi
    // h.db = AppDatabase in-memory ter-seed, h.container = ProviderContainer
  });
}
```

Opsi: `seed: false` (hanya kategori bawaan, untuk state kosong), `seedExtra: (db) async {...}`, `overrides: [...]` (mis. `nowProvider`, role).

## Aturan: overflow = gagal

- Setiap `FlutterError` selama pump, termasuk `RenderFlex overflowed`, menggagalkan tes. `pumpScreen` dan `settleScreen` memeriksanya otomatis.
- Setelah tap/scroll **selalu** panggil `settleScreen`, agar error baru ikut tertangkap.
- **Jangan** memakai `tester.takeException()` untuk menelan error, dan jangan menaikkan ukuran layar/mengecilkan font demi meloloskan tes. Perbaiki layout-nya.
- Layar baru wajib punya tes pada skala 1.0 dan 1.3 (`testWidgetsScaled`) dan keadaan kosong.

## Golden

`u1_golden_test.dart`, `u2_golden_test.dart`, dan tes golden `U3 catat 360dp light` di `u3_catat_test.dart` memakai `skip: Platform.isLinux`: render teks di Linux berbeda dari platform tempat golden dibuat (macOS), sehingga CI Linux melewatinya. Konsekuensinya CI **tidak** menjaga golden. Jalankan di macOS/Windows sebelum mengubah tampilan U1/U2/U3; memperbarui gambar di `test/goldens/` dengan `flutter test --update-goldens <berkas>` hanya bila perubahan tampilan memang disengaja.

## Integration test

`integration_test/update_verify_test.dart` memverifikasi sertifikat APK lewat kode native, jadi butuh emulator/perangkat. Sebelum menjalankan, dorong `foreign.apk` (APK Nyatet yang ditandatangani ulang dengan kunci lain) ke direktori cache aplikasi lewat `adb`; tes gagal dengan pesan jelas bila berkas itu tidak ada.

## Tangkapan layar

`--dart-define=WRITE_SCREENSHOTS=true` (opt-in, default mati) membuat `u8_dashboard_test.dart` menyimpan PNG 360x760 tiap layar ke folder tetap `/mnt/project-files/ui-v2-u8` (diabaikan bila folder tidak bisa dibuat, mis. di CI). Tanpa flag tes tidak menulis berkas. Gambar hanya untuk tinjauan manual, bukan diuji.

## Yang tidak bisa diuji otomatis

Notifikasi (F3), kamera dan OCR asli (F5), keyboard sistem, penandatanganan rilis, dan pemasangan update: resep manual ada di bagian akhir [`STATUS-FUNGSIONAL.md`](STATUS-FUNGSIONAL.md).
