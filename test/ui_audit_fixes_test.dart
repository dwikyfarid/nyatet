// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/seed/dev_seeder.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/format.dart';
import 'package:nyatet/ui/onboarding/onboarding_flow.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/draft_queue_screen.dart';
import 'package:nyatet/ui/v2/tokens.dart';

import 'helpers/screen_harness.dart';

/// Regresi audit UI 3 Des 2026: tiap bug yang ditemukan saat mengetuk
/// tombol satu per satu di 360×760.
Future<void> _settle(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<(ProviderContainer, AppDatabase)> _boot(
  WidgetTester t, {
  double scale = 1,
  bool devTools = true,
}) async {
  t.view.physicalSize = const Size(360 * 3, 760 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  final db = AppDatabase.memory();
  addTearDown(db.close);
  await DevSeeder(db).seedTransactions();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        devToolsEnabledProvider.overrideWithValue(devTools),
        // Gerbang tol diuji di record_gate_test.
        onboardingGateEnabledProvider.overrideWithValue(false),
      ],
      child: MaterialApp(
        theme: NyatetTheme.light(),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Scaffold(body: SafeArea(child: HomeShell())),
      ),
    ),
  );
  await _settle(t);
  return (ProviderScope.containerOf(t.element(find.byType(HomeShell))), db);
}

void main() {
  setUpScreenHarness();

  test('tile ringkas: 12,5 jt bukan 13 jt', () {
    expect(formatShortRupiah(12500000), 'Rp 12,5 jt');
    expect(formatShortRupiah(13000000), 'Rp 13 jt');
    expect(formatShortRupiah(3120000), 'Rp 3,1 jt');
  });

  testWidgets('daftar transaksi ikut bulan terpilih', (t) async {
    final (c, db) = await _boot(t);
    final all = await db.select(db.transactions).get();
    final month = c.read(selectedMonthProvider);
    final inMonth = all
        .where((x) => ReportServiceMonth.key(x.date.toLocal()) == month)
        .length;
    final list = await c.read(filteredTransactionsProvider.future);
    expect(list.length, inMonth);
    expect(list.length, lessThan(all.length));
  });

  testWidgets('tile Masuk → Buka di Transaksi membawa filter jenis', (t) async {
    final (c, _) = await _boot(t);
    await t.tap(find.textContaining('Masuk').first);
    await _settle(t);
    await t.tap(find.text('Buka di Transaksi'));
    await _settle(t);
    expect(c.read(homeTabProvider), 1);
    expect(c.read(txTypeFilterProvider), TransactionType.inFlow);
  });

  testWidgets('ringkasan filter kategori menampilkan nama, panel memuat semua',
      (t) async {
    final (c, db) = await _boot(t);
    final cats = await db.select(db.categories).get();
    final last = (cats..sort((a, b) => a.name.compareTo(b.name))).last;
    c.read(homeTabProvider.notifier).state = 1;
    await _settle(t);
    await t.tap(find.textContaining('Filter').first);
    await _settle(t);
    expect(t.takeException(), isNull); // panel tidak overflow
    final chip = find.widgetWithText(ChoiceChip, last.name);
    await t.ensureVisible(chip);
    await t.tap(chip);
    await _settle(t);
    Navigator.of(t.element(chip)).pop();
    await _settle(t);
    final summary = t.widget<Text>(find.byKey(const Key('tx-filter-summary')));
    expect(summary.data, last.name);
  });

  testWidgets('Catat: kategori Masuk tidak muncul saat Keluar', (t) async {
    await _boot(t);
    await t.tap(find.byTooltip('Catat'));
    await _settle(t);
    expect(find.text('Gaji'), findsNothing);
    await t.tap(find.text('▲ Masuk'));
    await _settle(t);
    expect(find.text('Gaji'), findsOneWidget);
  });

  testWidgets('Catat: pilihan dari Lainnya terlihat terpilih', (t) async {
    await _boot(t);
    await t.tap(find.byTooltip('Catat'));
    await _settle(t);
    await t.tap(find.text('Lainnya'));
    await _settle(t);
    // Transport tidak masuk 7 kategori pertama grid.
    const name = 'Transport';
    await t.scrollUntilVisible(find.text(name), 100,
        scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(find.text(name));
    await _settle(t);
    await t.tap(find.text(name));
    await _settle(t);
    expect(
      find.byWidgetPredicate((w) =>
          w is Semantics && w.properties.label == 'Kategori $name, terpilih'),
      findsOneWidget,
    );
  });

  testWidgets('Tab Wishlist tidak punya tombol Setor', (t) async {
    final (c, _) = await _boot(t);
    final goals = await c.read(goalsProvider.future);
    expect(goals.any((g) => g.achieved), isTrue);
    c.read(homeTabProvider.notifier).state = 3;
    await _settle(t);
    expect(find.text('◆ Setor'), findsNothing);
  });

  testWidgets('Alokasi hanya kategori pengeluaran', (t) async {
    await _boot(t);
    await t.tap(find.byKey(const Key('atur-gelas')));
    await _settle(t);
    expect(find.text('Gaji'), findsNothing);
  });

  testWidgets('Beranda tidak overflow pada text scale 1.3', (t) async {
    await _boot(t, scale: 1.3);
    expect(t.takeException(), isNull);
  });

  testWidgets('antrean draf kosong: tombol contoh hanya dengan dev tools',
      (t) async {
    for (final dev in [false, true]) {
      final db = AppDatabase.memory();
      await t.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            databaseProvider.overrideWithValue(db),
            devToolsEnabledProvider.overrideWithValue(dev),
          ],
          child: const MaterialApp(home: DraftQueueScreen()),
        ),
      );
      await _settle(t);
      expect(
        find.textContaining('Muat draf contoh'),
        dev ? findsOneWidget : findsNothing,
      );
      await t.pumpWidget(const SizedBox());
      await db.close();
    }
  });
}

extension ReportServiceMonth on Never {
  static String key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';
}
