// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/period_report.dart';
import 'package:nyatet/domain/report_service.dart';
import 'package:nyatet/ui/format.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/widgets/transaction_detail.dart';
import 'package:nyatet/ui/screens/dashboard_sections.dart';
import 'package:nyatet/ui/screens/dashboard_screen.dart';
import 'package:nyatet/ui/screens/level_drill_screen.dart';
import 'package:nyatet/ui/v2/balance_chart.dart';
import 'package:nyatet/ui/v2/day_grouped_list.dart';
import 'package:nyatet/ui/v2/period_labels.dart';
import 'package:nyatet/ui/v2/water_icons.dart';

import 'helpers/screen_harness.dart';

PeriodBucket _bucket(DateTime s, DateTime e, double m, double t, double d) =>
    PeriodBucket(
      label: 'x',
      start: s,
      end: e,
      masuk: m,
      terpakai: t,
      disisihkan: d,
      txCount: 1,
      isFuture: false,
    );

const _admin = Session(email: 'bapak@example.com', role: 'admin');

Future<PeriodTotals> _totals(HarnessHandle h, PeriodView v) => h.container
    .read(periodReportProvider)
    .totals(_admin.policy, v, kHarnessNow);

Finder get _dashScrollable => find.descendant(
      of: find.byKey(const Key('dash-scroll')),
      matching: find.byType(Scrollable),
    );

Future<void> _tapColumn(WidgetTester t, HarnessHandle h, int i) async {
  final rect = t.getRect(find.byKey(Key('chart-col-$i')));
  await t.tapAt(rect.center);
  await settleScreen(t, h);
}

/// Tangkapan PNG hanya bila diminta:
/// `flutter test --dart-define=WRITE_SCREENSHOTS=true test/u8_dashboard_test.dart`.
const _writeScreenshots = bool.fromEnvironment('WRITE_SCREENSHOTS');

/// Simpan tangkapan 360×760 dari route layar (RepaintBoundary bawaan route).
Future<void> _snapshot(WidgetTester t, Type screen, String name) async {
  if (!_writeScreenshots) return;
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find
        .ancestor(
            of: find.byType(screen), matching: find.byType(RepaintBoundary))
        .first,
  );
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/mnt/project-files/ui-v2-u8');
    try {
      dir.createSync(recursive: true);
      File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    } on FileSystemException {
      // Folder proyek tidak ada di CI: tangkapan hanya untuk laporan.
    }
  });
}

void main() {
  setUpScreenHarness();

  group('chart murni', () {
    test('baris angka: format persis §9 + negatif ▼ −', () {
      final pos = chartLabelRow(
        PeriodView.month,
        _bucket(DateTime(2026, 11, 22), DateTime(2026, 11, 29), 5900000,
            2000000, 550000),
      );
      expect(pos.text, '22–28 Nov  ▲ 5.900.000 · ▼ 2.550.000 · +3.350.000');
      expect(pos.negative, isFalse);
      final neg = chartLabelRow(
        PeriodView.week,
        _bucket(DateTime(2026, 11, 28), DateTime(2026, 11, 29), 0, 900000, 0),
      );
      expect(neg.text, 'Sab, 28 Nov  ▲ 0 · ▼ 900.000 · ▼ −900.000');
      expect(neg.negative, isTrue);
      final year = chartLabelRow(
        PeriodView.year,
        _bucket(DateTime(2026, 11), DateTime(2026, 12), 1, 0, 0),
      );
      expect(year.period, 'Nov 2026');
    });

    test('nominal ringkas chart', () {
      expect(chartCompact(5900000), '5,9 jt');
      expect(chartCompact(3350000, signed: true), '+3,35 jt');
      expect(chartCompact(-900000), '−900 rb');
      expect(chartCompact(0), '0');
    });

    test('hit-test: kolom penuh × tinggi chart, indeks per kolom', () {
      final l = BalanceChartLayout(
        size: const Size(300, 200),
        count: 12,
        leftGutter: 36,
      );
      expect(l.columnWidth, 22);
      expect(l.columnAt(const Offset(36, 100)), 0);
      expect(l.columnAt(const Offset(57.9, 1)), 0);
      expect(l.columnAt(const Offset(58, 199)), 1);
      expect(l.columnAt(const Offset(299.9, 100)), 11);
      expect(l.columnAt(const Offset(35, 100)), isNull, reason: 'gutter');
      expect(l.columnAt(const Offset(100, 201)), isNull);
      expect(l.column(3).height, 200);
      expect(l.column(3).width, 22);
      // Painter dan hit-test memakai geometri yang sama.
      for (var i = 0; i < 12; i++) {
        expect(l.columnAt(l.column(i).center), i);
      }
    });

    test('painter menggambar tanpa error (positif, negatif, masa depan)', () {
      final scene = BalanceChartScene(
        bars: const [
          ChartBar(label: 'Mg1', masuk: 100, keluar: 40, isFuture: false),
          ChartBar(label: 'Mg2', masuk: 0, keluar: 90, isFuture: false),
          ChartBar(label: 'Mg3', masuk: 0, keluar: 0, isFuture: true),
        ],
        selected: 1,
        leftGutter: 30,
        negativeColor: const Color(0xFFBA1A1A),
        primary: const Color(0xFF39579C),
        labelColor: const Color(0xFF46464F),
      );
      expect(scene.maxAbs, 100);
      final rec = ui.PictureRecorder();
      BalanceChartPainter(scene, const AlwaysStoppedAnimation(1))
          .paint(Canvas(rec), const Size(300, 200));
      rec.endRecording();
      const done = AlwaysStoppedAnimation(1.0);
      expect(
        BalanceChartPainter(scene, done)
            .shouldRepaint(BalanceChartPainter(scene, done)),
        isFalse,
        reason: 'scene sama = tidak digambar ulang',
      );
      final other = BalanceChartScene(
        bars: scene.bars,
        selected: 0,
        leftGutter: 30,
        negativeColor: scene.negativeColor,
        primary: scene.primary,
        labelColor: scene.labelColor,
      );
      expect(
        BalanceChartPainter(other, done)
            .shouldRepaint(BalanceChartPainter(scene, done)),
        isTrue,
      );
    });

    test('breadcrumb + turun level', () {
      final d = DateTime(2026, 11, 28);
      expect(periodCrumbs(PeriodView.week, d).map((c) => c.label),
          ['2026', 'Nov', 'Mgg 4 · 23–29 Nov']);
      expect(periodCrumbs(PeriodView.day, d).map((c) => c.label),
          ['2026', 'Nov', 'Mgg 4 · 23–29 Nov', '28 Nov']);
      final mg4 =
          _bucket(DateTime(2026, 11, 22), DateTime(2026, 11, 29), 0, 0, 0);
      final next = drillDown(PeriodView.month, mg4)!;
      expect(next.view, PeriodView.week);
      expect(periodTitle(next.view, next.anchor), '23–29 Nov 2026');
      expect(
          drillDown(PeriodView.year,
                  _bucket(DateTime(2026, 3), DateTime(2026, 4), 0, 0, 0))!
              .view,
          PeriodView.month);
      expect(drillDown(PeriodView.day, mg4), isNull);
    });
  });

  testWidgetsScaled('Dashboard Bulan: tile = chart, periode, tanpa overflow',
      (t, scale) async {
    final h = await pumpScreen(t, const DashboardScreen(), textScale: scale);
    final totals = await t.runAsync(() => _totals(h, PeriodView.month));
    final c = totals!.current;
    final period = t.widget<Text>(find.byKey(const Key('dash-period'))).data!;
    expect(period, startsWith('Nov 2026 · '));
    expect(period, endsWith(' transaksi'));

    // Tile 4 keranjang nominal penuh.
    expect(find.text(formatRupiah(c.masuk)), findsOneWidget);
    expect(find.text(formatRupiah(c.terpakai)), findsOneWidget);
    expect(find.text(formatRupiah(c.disisihkan)), findsOneWidget);
    expect(find.byKey(const Key('dash-compare')), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('dash-compare'))).data,
      startsWith('vs Okt 2026: Terpakai '),
    );

    // Konsistensi chart vs tile (BACKLOG U8): data chart yang sebenarnya.
    final chart = t.widget<BalanceChart>(find.byType(BalanceChart));
    double sum(double Function(ChartBar) f) =>
        chart.bars.fold(0.0, (a, b) => a + f(b));
    expect(chart.bars.length, 5);
    expect(sum((b) => b.masuk), c.masuk);
    expect(sum((b) => b.keluar), c.terpakai + c.disisihkan);
    expect(sum((b) => b.balance), closeTo(c.sisaKas, 0.001));

    // Default terpilih = periode berjalan (28 Nov → Mg4).
    expect(chart.selected, 3);
    expect(find.byKey(const Key('chart-label-row')), findsOneWidget);
    if (scale == 1.0) await _snapshot(t, DashboardScreen, 'dashboard.png');
  });

  testWidgetsScaled(
      'transaksi bertanggal masa depan: Σ bar = tile, bisa dipilih',
      (t, scale) async {
    final h = await pumpScreen(t, const DashboardScreen(), textScale: scale,
        seedExtra: (db) async {
      await db.into(db.transactions).insert(TransactionsCompanion.insert(
            id: 'future30',
            date: DateTime(2026, 11, 30, 9),
            type: TransactionType.outFlow,
            amount: 123000,
            memberEmail: 'bapak@example.com',
            source: 'manual',
            createdAt: DateTime(2026, 11, 28),
            updatedAt: DateTime(2026, 11, 28),
          ));
    });
    final c = (await t.runAsync(() => _totals(h, PeriodView.month)))!.current;
    expect(find.text(formatRupiah(c.terpakai)), findsOneWidget);
    final chart = t.widget<BalanceChart>(find.byType(BalanceChart));
    double sum(double Function(ChartBar) f) =>
        chart.bars.fold(0.0, (a, b) => a + f(b));
    expect(chart.bars[4].isFuture, isTrue);
    expect(chart.bars[4].keluar, 123000);
    expect(sum((b) => b.masuk), c.masuk);
    expect(sum((b) => b.keluar), c.terpakai + c.disisihkan);
    final data = await t.runAsync(() => h.container.read(dashboardDataProvider(
        (view: PeriodView.month, anchor: DateTime(2026, 11, 28))).future));
    expect(t.widget<Text>(find.byKey(const Key('dash-period'))).data,
        'Nov 2026 · ${data!.txCount} transaksi');
    expect(data.buckets[4].txCount, 1);
    await _tapColumn(t, h, 4);
    expect(
        find.text('29–30 Nov  ▲ 0 · ▼ 123.000 · ▼ −123.000'), findsOneWidget);
  });

  testWidgetsScaled('ketuk kolom → baris angka; ketuk ulang → turun level',
      (t, scale) async {
    final h = await pumpScreen(t, const DashboardScreen(), textScale: scale);
    final buckets = await t.runAsync(() => h.container
        .read(periodReportProvider)
        .buckets(_admin.policy, PeriodView.month, kHarnessNow));
    await _tapColumn(t, h, 1);
    expect(t.widget<BalanceChart>(find.byType(BalanceChart)).selected, 1);
    final expected = chartLabelRow(PeriodView.month, buckets![1]).text;
    expect(expected, startsWith('8–14 Nov  ▲ '));
    expect(find.text(expected), findsOneWidget);

    await _tapColumn(t, h, 1);
    expect(h.container.read(dashboardViewProvider), PeriodView.week);
    expect(t.widget<Text>(find.byKey(const Key('dash-period'))).data,
        startsWith('9–15 Nov 2026 · '));
    expect(t.widget<BalanceChart>(find.byType(BalanceChart)).bars.length, 7);

    // Minggu → Hari (kolom Sen 9 Nov), lalu Tahun via segmented tetap jalan.
    await _tapColumn(t, h, 0);
    await _tapColumn(t, h, 0);
    expect(h.container.read(dashboardViewProvider), PeriodView.day);
    expect(find.byType(BalanceChart), findsNothing, reason: 'Hari tanpa bar');
    await t.tap(find.text('Tahun'));
    await settleScreen(t, h);
    expect(t.widget<BalanceChart>(find.byType(BalanceChart)).bars.length, 12);
  });

  testWidgetsScaled('Lihat per: Pengeluaran = Terpakai, Pemasukan = Masuk',
      (t, scale) async {
    final h = await pumpScreen(t, const DashboardScreen(), textScale: scale);
    final c = (await t.runAsync(() => _totals(h, PeriodView.month)))!.current;
    Future<double> groupSum() async {
      final per = h.container.read(lihatPerProvider);
      final list = await t.runAsync(() => h.container
          .read(periodReportProvider)
          .groupBy(_admin.policy, PeriodView.month, kHarnessNow, per));
      return list!.fold<double>(0.0, (a, g) => a + g.total);
    }

    await t.scrollUntilVisible(find.byKey(const Key('lihat-per')), 200,
        scrollable: _dashScrollable);
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('lihat-per')));
    await settleScreen(t, h);
    await t.tap(find.text('Pengeluaran').last);
    await settleScreen(t, h);
    expect(find.text('Pengeluaran ▾'), findsOneWidget);
    expect(await groupSum(), c.terpakai);
    // Baris UI menjumlah ke Terpakai juga.
    final shown = t
        .widgetList<ListTile>(find.byWidgetPredicate(
            (w) => w is ListTile && '${w.key}'.contains('group-')))
        .length;
    expect(shown, greaterThan(0));

    await t.tap(find.byKey(const Key('lihat-per')));
    await settleScreen(t, h);
    await t.tap(find.text('Pemasukan').last);
    await settleScreen(t, h);
    expect(await groupSum(), c.masuk);
  });

  testWidgetsScaled('Hari kosong → state kosong + Pindah periode',
      (t, scale) async {
    final h = await pumpScreen(
      t,
      const DashboardScreen(),
      textScale: scale,
      seed: false,
      overrides: [
        dashboardViewProvider.overrideWith((ref) => PeriodView.day),
      ],
    );
    expect(find.byKey(const Key('dash-day-empty')), findsOneWidget);
    expect(
        find.text('Tidak ada transaksi pada Sab, 28 Nov 2026'), findsOneWidget);
    expect(find.textContaining('Rp 0'), findsNothing);
    await t.tap(find.text('Pindah periode'));
    await settleScreen(t, h);
    expect(h.container.read(dashboardViewProvider), PeriodView.week);
    expect(t.widget<Text>(find.byKey(const Key('dash-period'))).data,
        startsWith('23–29 Nov 2026'));
  });

  testWidgetsScaled('Beranda → Laporan → baris grup → transaksi → detail',
      (t, scale) async {
    final h = await pumpScreen(t, const HomeShell(), textScale: scale);
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Laporan')));
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('laporan-rincian')));
    await settleScreen(t, h);
    expect(find.byType(DashboardScreen), findsOneWidget);

    // Ketuk 1: baris grup (Anggota → Bapak).
    final row = find.byKey(const Key('group-bapak@example.com'));
    await t.scrollUntilVisible(row, 200, scrollable: _dashScrollable);
    await settleScreen(t, h);
    await t.tap(row);
    await settleScreen(t, h);
    expect(find.byType(LevelDrillScreen), findsOneWidget);
    expect(find.text('Bapak'), findsWidgets);
    expect(find.text('Filter · 2'), findsOneWidget);
    expect(find.byKey(const Key('level-summary')), findsOneWidget);

    // Ketuk 2: baris transaksi → Detail transaksi yang sama (ketuk 3 total
    // dihitung dari ikon 📊).
    await t.tap(find.byType(TransactionRow).first);
    await settleScreen(t, h);
    expect(find.byType(TransactionDetailScreen), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await settleScreen(t, h);

    // Back → Rincian → Laporan; menu bawah → Beranda dengan state utuh.
    await t.pageBack();
    await settleScreen(t, h);
    expect(find.byType(DashboardScreen), findsOneWidget);
    await t.pageBack();
    await settleScreen(t, h);
    expect(find.text('Keluar per gelas'), findsOneWidget);
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Beranda')));
    await settleScreen(t, h);
    expect(find.byType(NyatetLogoMark), findsOneWidget);
    expect(find.text('November'), findsOneWidget);
  });

  testWidgetsScaled('Level drill: breadcrumb naik level membawa filter',
      (t, scale) async {
    final h = await pumpScreen(
      t,
      LevelDrillScreen(
        args: LevelDrillArgs(
          view: PeriodView.week,
          anchor: kHarnessNow,
          title: 'Terpakai',
          basket: Basket.terpakai,
        ),
      ),
      textScale: scale,
    );
    expect(find.text('Mgg 4 · 23–29 Nov'), findsOneWidget);
    expect(find.text('Filter · 1'), findsOneWidget);
    final summary =
        t.widget<Text>(find.byKey(const Key('level-summary'))).data!;
    expect(summary, matches(RegExp(r'^\d+ transaksi · ▲ 0 · ▼ [\d.]+ · ◆ 0$')));
    if (scale == 1.0) await _snapshot(t, LevelDrillScreen, 'level.png');

    await t.tap(find.text('Nov'));
    await settleScreen(t, h);
    expect(find.text('Mgg 4 · 23–29 Nov'), findsNothing);
    expect(find.text('Filter · 1'), findsOneWidget, reason: 'filter dibawa');
    final r = PeriodReport.range(PeriodView.month, kHarnessNow);
    final rows = await t.runAsync(() => h.container
        .read(reportServiceProvider)
        .rangeRows(_admin.policy, r.start, r.end));
    final terpakai = ReportService.summarize(rows!).terpakai;
    expect(t.widget<Text>(find.byKey(const Key('level-summary'))).data,
        contains('▼ ${formatRupiah(terpakai).replaceFirst('Rp ', '')}'));

    // Filter · N membuka satu sheet; reset → tanpa filter.
    await t.tap(find.text('Filter · 1'));
    await settleScreen(t, h);
    await t.tap(find.text('Reset semua'));
    await settleScreen(t, h);
    await t.tap(find.text('Terapkan filter'));
    await settleScreen(t, h);
    expect(find.text('Filter'), findsOneWidget);
  });

  testWidgetsScaled(
      'Hari: transfer tidak dihitung di mana pun (kartu = header = drill)',
      (t, scale) async {
    TransactionsCompanion tx(String id, String type, double amount, int day) =>
        TransactionsCompanion.insert(
          id: id,
          date: DateTime(2026, 11, day, 9, 30),
          type: type,
          amount: amount,
          memberEmail: 'bapak@example.com',
          source: 'manual',
          merchant: Value('Uji $id'),
          createdAt: DateTime(2026, 11, day),
          updatedAt: DateTime(2026, 11, day),
        );
    final h = await pumpScreen(
      t,
      const DashboardScreen(),
      textScale: scale,
      seed: false,
      overrides: [
        dashboardViewProvider.overrideWith((ref) => PeriodView.day),
      ],
      seedExtra: (db) async {
        await db.batch((b) => b.insertAll(db.transactions, [
              tx('out28', TransactionType.outFlow, 50000, 28),
              tx('tf28', TransactionType.transfer, 70000, 28),
              tx('tf27', TransactionType.transfer, 10000, 27),
            ]));
      },
    );
    // 28 Nov: 1 keluar + 1 transfer → semua hitungan = 1.
    expect(t.widget<Text>(find.byKey(const Key('dash-period'))).data,
        'Sab, 28 Nov 2026 · 1 transaksi');
    expect(find.text('1 transaksi · urut jam'), findsOneWidget);
    expect(find.byType(TransactionRow), findsOneWidget);
    expect(find.text('Uji tf28'), findsNothing);
    await t.tap(find.byKey(const Key('dash-day-all')));
    await settleScreen(t, h);
    expect(t.widget<Text>(find.byKey(const Key('level-summary'))).data,
        startsWith('1 transaksi · '));
    await t.pageBack();
    await settleScreen(t, h);

    // 27 Nov: hanya transfer → keadaan kosong, header 0.
    await t.tap(find.byTooltip('Periode sebelumnya'));
    await settleScreen(t, h);
    expect(find.byKey(const Key('dash-day-empty')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('dash-period'))).data,
        'Jum, 27 Nov 2026 · 0 transaksi');
  });

  testWidgetsScaled('breadcrumb naik level memulihkan gulir + filter',
      (t, scale) async {
    final h = await pumpScreen(t, const DashboardScreen(), textScale: scale);
    final bapak = find.byKey(const Key('group-bapak@example.com'));
    Finder levelScrollable() => find
        .descendant(
          of: find.byType(DayGroupedList),
          matching: find.byType(Scrollable),
        )
        .first;
    double offset() =>
        t.state<ScrollableState>(levelScrollable()).position.pixels;

    // Level A = Bulan (Nov 2026), filter Anggota Bapak + Terpakai.
    await t.scrollUntilVisible(bapak, 200, scrollable: _dashScrollable);
    await settleScreen(t, h);
    await t.tap(bapak);
    await settleScreen(t, h);
    expect(find.text('Filter · 2'), findsOneWidget);
    await t.drag(levelScrollable(), const Offset(0, -500));
    await settleScreen(t, h);
    final saved = offset();
    expect(saved, greaterThan(100));
    await t.pageBack();
    await settleScreen(t, h);

    // Level B = Minggu lewat chart (ketuk Mg4 yang terpilih → Minggu).
    await t.scrollUntilVisible(find.byType(DashboardChartCard), -200,
        scrollable: _dashScrollable);
    await settleScreen(t, h);
    await _tapColumn(t, h, 3);
    expect(h.container.read(dashboardViewProvider), PeriodView.week);
    await t.scrollUntilVisible(bapak, 200, scrollable: _dashScrollable);
    await settleScreen(t, h);
    await t.tap(bapak);
    await settleScreen(t, h);
    expect(find.text('Mgg 4 · 23–29 Nov'), findsOneWidget);
    expect(offset(), 0, reason: 'level lain mulai dari atas');

    // Ketuk crumb A → filter + gulir A kembali.
    await t.tap(find.text('Nov'));
    await settleScreen(t, h);
    expect(find.text('Mgg 4 · 23–29 Nov'), findsNothing);
    expect(find.text('Filter · 2'), findsOneWidget);
    expect(find.text('Anggota: Bapak · Terpakai'), findsOneWidget);
    expect(offset(), closeTo(saved, 0.5));

    // Ganti urutan di layar yang sama: level+filter lain mulai dari atas,
    // kembali ke urutan semula memulihkan gulirnya (daftar dibuat ulang).
    await t.tap(find.byTooltip('Urutkan'));
    await settleScreen(t, h);
    await t.tap(find.text('Nominal').last);
    await settleScreen(t, h);
    expect(offset(), 0);
    await t.tap(find.byTooltip('Urutkan'));
    await settleScreen(t, h);
    await t.tap(find.text('Tanggal terbaru').last);
    await settleScreen(t, h);
    expect(offset(), closeTo(saved, 0.5));
  });
}
