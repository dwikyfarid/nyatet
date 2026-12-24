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
import 'package:nyatet/ui/widgets/tetes_controls.dart';
import 'package:nyatet/ui/widgets/transaction_detail.dart';
import 'package:nyatet/ui/screens/dashboard_sections.dart';
import 'package:nyatet/ui/screens/dashboard_screen.dart';
import 'package:nyatet/ui/screens/level_drill_screen.dart';
import 'package:nyatet/ui/v2/keluar_bars.dart';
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

String _text(WidgetTester t, String key) =>
    t.widget<Text>(find.byKey(Key(key))).data!;
String _period(WidgetTester t) => _text(t, 'dash-period');
String _count(WidgetTester t) => _text(t, 'dash-count');
KeluarBars _bars(WidgetTester t) =>
    t.widget<KeluarBars>(find.byType(KeluarBars));
double _keluar(KeluarBars bars) =>
    bars.buckets.fold(0.0, (a, b) => a + b.terpakai);

Finder get _dashScrollable => find.descendant(
      of: find.byKey(const Key('dash-scroll')),
      matching: find.byType(Scrollable),
    );

Future<void> _tapColumn(WidgetTester t, HarnessHandle h, int i) async {
  await t.ensureVisible(find.byKey(Key('chart-col-$i')));
  await settleScreen(t, h);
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

  group('periode murni', () {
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
    expect(_period(t), 'Nov 2026');
    expect(_count(t), endsWith(' transaksi'));

    // Empat angka nominal penuh.
    expect(find.text(formatRupiah(c.masuk)), findsOneWidget);
    expect(find.text(formatRupiah(c.terpakai)), findsOneWidget);
    expect(find.text(formatRupiah(c.disisihkan)), findsOneWidget);
    expect(find.text(formatRupiah(c.sisaKas)), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('dash-compare'))).data,
      startsWith('Dibanding Okt 2026: keluar '),
    );

    // Batang = angka Keluar di atasnya (BACKLOG U8).
    final chart = _bars(t);
    expect(chart.buckets, hasLength(5));
    expect(_keluar(chart), c.terpakai);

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
    final chart = _bars(t);
    expect(chart.buckets[4].isFuture, isTrue);
    expect(chart.buckets[4].terpakai, 123000);
    expect(_keluar(chart), c.terpakai);
    final data = await t.runAsync(() => h.container.read(dashboardDataProvider(
        (view: PeriodView.month, anchor: DateTime(2026, 11, 28))).future));
    expect(_count(t), '${data!.txCount} transaksi');
    expect(data.buckets[4].txCount, 1);
    await _tapColumn(t, h, 4);
    expect(find.text('29–30 Nov'), findsOneWidget);
    expect(find.text('Keluar Rp 123.000, masuk Rp 0'), findsOneWidget);
  });

  testWidgetsScaled('ketuk kolom → baris angka; ketuk ulang → turun level',
      (t, scale) async {
    final h = await pumpScreen(t, const DashboardScreen(), textScale: scale);
    final buckets = await t.runAsync(() => h.container
        .read(periodReportProvider)
        .buckets(_admin.policy, PeriodView.month, kHarnessNow));
    await _tapColumn(t, h, 1);
    expect(_bars(t).selected, 1);
    expect(find.text('8–14 Nov'), findsOneWidget);
    expect(
      find.text('Keluar ${formatRupiah(buckets![1].terpakai)}, '
          'masuk ${formatRupiah(buckets[1].masuk)}'),
      findsOneWidget,
    );

    await _tapColumn(t, h, 1);
    expect(h.container.read(dashboardViewProvider), PeriodView.week);
    expect(_period(t), '9–15 Nov 2026');
    expect(_bars(t).buckets.length, 7);

    // Minggu → Hari (kolom Sen 9 Nov), lalu Tahun via segmented tetap jalan.
    await _tapColumn(t, h, 0);
    await _tapColumn(t, h, 0);
    expect(h.container.read(dashboardViewProvider), PeriodView.day);
    expect(find.byType(KeluarBars), findsNothing, reason: 'Hari tanpa bar');
    await t.tap(find.text('Tahun'));
    await settleScreen(t, h);
    expect(_bars(t).buckets.length, 12);
  });

  testWidgetsScaled('Lihat per: Gelas = Keluar, Masuk = Masuk',
      (t, scale) async {
    final h = await pumpScreen(t, const DashboardScreen(), textScale: scale);
    final c = (await t.runAsync(() => _totals(h, PeriodView.month)))!.current;
    double shown() => t
        .widgetList<TetesBarRow>(find.byType(TetesBarRow, skipOffstage: false))
        .fold(0.0, (a, r) => a + r.amount);

    for (final (tab, title, total) in [
      ('Gelas', 'Keluar per gelas', c.terpakai),
      ('Masuk', 'Masuk dari mana', c.masuk),
      ('Anggota', 'Keluar per anggota', c.terpakai),
    ]) {
      await t.ensureVisible(find.byKey(Key('lihat-per-$tab')));
      await settleScreen(t, h);
      await t.tap(find.byKey(Key('lihat-per-$tab')));
      await settleScreen(t, h);
      expect(find.text(title, skipOffstage: false), findsOneWidget);
      expect(shown(), total);
    }
  });

  testWidgetsScaled('Hari kosong → ajakan melihat seminggu', (t, scale) async {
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
    expect(find.text('Sab, 28 Nov 2026'), findsOneWidget);
    expect(find.textContaining('Rp 0'), findsNothing);
    await t.tap(find.text('Lihat seminggu'));
    await settleScreen(t, h);
    expect(h.container.read(dashboardViewProvider), PeriodView.week);
    expect(_period(t), '23–29 Nov 2026');
  });

  testWidgetsScaled('Beranda → Laporan → baris grup → transaksi → detail',
      (t, scale) async {
    final h = await pumpScreen(t, const HomeShell(), textScale: scale);
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Laporan')));
    await settleScreen(t, h);
    await t.ensureVisible(find.byKey(const Key('laporan-rincian')));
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
    // Kepala halaman ikut tergulung: gulir ke atas dulu.
    await t.scrollUntilVisible(find.byTooltip('Back'), -200,
        scrollable: _dashScrollable);
    await settleScreen(t, h);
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
    expect(summary, matches(RegExp(r'^\d+ transaksi, keluar Rp [\d.]+$')));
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
        endsWith('keluar ${formatRupiah(terpakai)}'));

    // Filter · N membuka satu sheet; reset → tanpa filter.
    await t.tap(find.text('Filter · 1'));
    await settleScreen(t, h);
    await t.tap(find.text('Reset'));
    await settleScreen(t, h);
    await t.tap(find.text('Terapkan'));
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
    expect(_period(t), 'Sab, 28 Nov 2026');
    expect(_count(t), '1 transaksi');
    expect(find.byType(TransactionRow), findsOneWidget);
    expect(find.text('Uji tf28'), findsNothing);
    await t.tap(find.byKey(const Key('dash-tile-Sisa kas')));
    await settleScreen(t, h);
    expect(t.widget<Text>(find.byKey(const Key('level-summary'))).data,
        startsWith('1 transaksi, '));
    await t.pageBack();
    await settleScreen(t, h);

    // 27 Nov: hanya transfer → keadaan kosong, header 0.
    await t.tap(find.byTooltip('Periode sebelumnya'));
    await settleScreen(t, h);
    expect(find.byKey(const Key('dash-day-empty')), findsOneWidget);
    expect(_period(t), 'Jum, 27 Nov 2026');
    expect(_count(t), '0 transaksi');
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
    await t.scrollUntilVisible(find.byType(DashboardChart), -200,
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
    expect(find.text('Bapak, Keluar'), findsOneWidget);
    expect(offset(), closeTo(saved, 0.5));

    // Ganti urutan di layar yang sama: level+filter lain mulai dari atas,
    // kembali ke urutan semula memulihkan gulirnya (daftar dibuat ulang).
    await t.tap(find.byKey(const Key('level-filter')));
    await settleScreen(t, h);
    await t.tap(find.text('Nominal'));
    await t.tap(find.text('Terapkan'));
    await settleScreen(t, h);
    expect(offset(), 0);
    await t.tap(find.byKey(const Key('level-filter')));
    await settleScreen(t, h);
    await t.tap(find.text('Tanggal terbaru'));
    await t.tap(find.text('Terapkan'));
    await settleScreen(t, h);
    expect(offset(), closeTo(saved, 0.5));
  });
}
