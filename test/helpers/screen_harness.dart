// ignore_for_file: deprecated_member_use
/// Harness uji layar Nyatet (dipakai semua task U5–U8).
///
/// Pakai:
/// ```dart
/// void main() {
///   setUpScreenHarness();            // muat font Roboto sekali
///   testWidgetsScaled('Transaksi', (tester, scale) async {
///     final h = await pumpScreen(tester, const TransactionsScreen(),
///         textScale: scale);
///     expect(find.text('Nov 2026 ▾'), findsOneWidget);
///     // h.db = AppDatabase in-memory ter-seed, h.container = ProviderContainer
///   });
/// }
/// ```
/// - Layar 360×760 dp (DPR 3), tema `NyatetTheme.light()`.
/// - Data: 200 transaksi `DevSeeder` dengan jam beku [kHarnessNow]
///   (28 Nov 2026 12:00) sehingga bulan terpilih "2026-11" dan angka
///   deterministik. `seed: false` = hanya kategori bawaan (state kosong).
/// - `seedExtra: (db) async {...}` menambah data khusus tes setelah seed.
/// - Setiap `FlutterError` selama pump (termasuk RenderFlex overflow)
///   menggagalkan tes lewat [HarnessHandle.expectNoErrors] yang dipanggil
///   otomatis oleh [pumpScreen] dan [settleScreen]; panggil [settleScreen]
///   setelah interaksi (tap/scroll) agar error baru ikut tertangkap.
/// - `updateEnabledProvider` = false dan SharedPreferences palsu (kosong);
///   timpa lewat `overrides` bila tes perlu perilaku lain.
/// - `nowProvider` = `() => kHarnessNow` (bisa ditimpa lewat `overrides`).
/// - Jangan memakai `tester.takeException()` untuk menelan error.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/ui/onboarding/onboarding_flow.dart';
import 'package:nyatet/data/seed/dev_seeder.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/v2/tokens.dart';

/// "Sekarang" beku untuk seed dan bulan terpilih.
final DateTime kHarnessNow = DateTime(2026, 11, 28, 12);

/// Bulan terpilih bawaan harness.
const String kHarnessMonth = '2026-11';

/// Skala teks yang wajib lolos tiap layar.
const List<double> kTextScales = [1.0, 1.3];

/// Muat font Roboto bundel dan font app (Ahem membuat lebar teks tak realistis).
void setUpScreenHarness() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final f = File('test/fonts/Roboto-Regular.ttf');
    if (!f.existsSync()) {
      throw StateError('Font uji hilang: test/fonts/Roboto-Regular.ttf '
          '(tanpanya Ahem membuat hasil overflow tidak realistis).');
    }
    for (final (family, files) in [
      ('Roboto', [f.path]),
      ('Fredoka', ['assets/fonts/Fredoka-600.ttf']),
      (
        'Nunito',
        ['assets/fonts/Nunito-700.ttf', 'assets/fonts/Nunito-800.ttf'],
      ),
    ]) {
      final loader = FontLoader(family);
      for (final path in files) {
        loader.addFont(
            Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
      }
      await loader.load();
    }
  });
}

/// Gagal bila ada exception/overflow tertunda (pengganti loop
/// `while (takeException() != null)` yang menelan error).
void expectNoFlutterErrors(WidgetTester t) {
  final errors = <Object>[];
  Object? e;
  while ((e = t.takeException()) != null) {
    errors.add(e!);
  }
  expect(errors, isEmpty, reason: 'FlutterError saat render');
}

/// Pegangan hasil [pumpScreen].
class HarnessHandle {
  HarnessHandle._(this.db, this.container, this._errors);

  /// Database in-memory (ter-seed bila `seed: true`).
  final AppDatabase db;

  /// Container Riverpod milik layar (baca/ubah provider dari tes).
  final ProviderContainer container;
  final List<FlutterErrorDetails> _errors;

  /// Error yang tertangkap sejauh ini.
  List<FlutterErrorDetails> get errors => List.unmodifiable(_errors);

  /// Gagal bila ada FlutterError (overflow, exception build, dst.).
  void expectNoErrors() {
    expect(
      _errors.map((e) => e.exceptionAsString()).toList(),
      isEmpty,
      reason: 'FlutterError saat render layar',
    );
  }
}

/// Pasang [screen] di 360×760 dengan tema v2, DB in-memory ter-seed, lalu
/// pump sampai tenang dan pastikan tanpa error.
Future<HarnessHandle> pumpScreen(
  WidgetTester t,
  Widget screen, {
  double textScale = 1.0,
  Size size = const Size(360, 760),
  List<Override> overrides = const [],
  bool seed = true,
  Session? session,
  Map<String, Object> prefs = const {},
  bool wrapInScaffold = false,
  bool onboardingGate = false,
  bool neonBackend = false,
  Future<void> Function(AppDatabase db)? seedExtra,
}) async {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);

  SharedPreferences.setMockInitialValues(Map.of(prefs));
  final errors = <FlutterErrorDetails>[];

  final db = AppDatabase.memory();
  addTearDown(db.close);
  await t.runAsync(() async {
    if (seed) {
      await DevSeeder(db, clock: () => kHarnessNow).seedTransactions();
    } else {
      await db.seedDefaultCategories();
    }
    // Data tambahan khusus tes (mis. draf notifikasi).
    if (seedExtra != null) await seedExtra(db);
  });

  final key = UniqueKey();
  final original = FlutterError.onError;
  FlutterError.onError = errors.add;
  await t.pumpWidget(
    ProviderScope(
      key: key,
      overrides: [
        databaseProvider.overrideWithValue(db),
        selectedMonthProvider.overrideWith((ref) => kHarnessMonth),
        // Tanpa cek pembaruan (jaringan/plugin); seperti flavor Play.
        updateEnabledProvider.overrideWithValue(false),
        nowProvider.overrideWithValue(() => kHarnessNow),
        // Gerbang tol mati kecuali `onboardingGate: true` (tes gerbang).
        onboardingGateEnabledProvider.overrideWithValue(onboardingGate),
        // Tanpa jaringan: langkah Masuk/Keluarga dari flag lokal.
        neonBackendEnabledProvider.overrideWithValue(neonBackend),
        if (session != null) sessionProvider.overrideWith((ref) => session),
        ...overrides,
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: NyatetTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: wrapInScaffold ? Scaffold(body: screen) : screen,
      ),
    ),
  );
  FlutterError.onError = original;
  final handle = HarnessHandle._(
    db,
    ProviderScope.containerOf(t.element(find.byType(MaterialApp))),
    errors,
  );
  await settleScreen(t, handle);
  return handle;
}

/// Pump bingkai demi bingkai (animasi/stream tak membuat `pumpAndSettle`
/// menggantung) lalu pastikan tanpa error.
Future<void> settleScreen(WidgetTester t, HarnessHandle h) async {
  // flutter_test mewajibkan FlutterError.onError dikembalikan sebelum tes
  // selesai: penampung hanya dipasang selama pump, lalu dilepas. Error di
  // luar pump tetap menggagalkan tes lewat handler bawaan binding.
  final previous = FlutterError.onError;
  FlutterError.onError = h._errors.add;
  try {
    for (var i = 0; i < 15; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 100));
    }
  } finally {
    FlutterError.onError = previous;
  }
  h.expectNoErrors();
}

/// Jalankan [body] di tiap skala teks [scales] (default 1.0 dan 1.3) sebagai
/// dua tes terpisah bernama "$name @ skala X".
void testWidgetsScaled(
  String name,
  Future<void> Function(WidgetTester tester, double scale) body, {
  List<double> scales = kTextScales,
  String? skip,
}) {
  for (final s in scales) {
    testWidgets('$name @ skala $s', (t) => body(t, s),
        skip: skip != null ? true : null);
    // Alasan skip dicetak supaya tak hilang diam-diam.
    if (skip != null) debugPrint('SKIP $name @ skala $s: $skip');
  }
}

/// Tekan tombol angka di layar Catat.
Future<void> tapDigits(WidgetTester t, List<String> keys) async {
  for (final k in keys) {
    await t.tap(find.byKey(Key('angka-$k')));
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// Tahan "Tahan untuk simpan" di layar Catat sampai tersimpan.
Future<void> holdToSave(WidgetTester t) async {
  final press =
      await t.startGesture(t.getCenter(find.byKey(const Key('catat-simpan'))));
  // Bingkai pertama memulai animasi, bingkai berikutnya melewatinya.
  await t.pump();
  await t.pump(const Duration(milliseconds: 120));
  await t.pump(const Duration(milliseconds: 600));
  await press.up();
  await t.pump();
}
