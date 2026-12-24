// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/period_report.dart';
import '../../domain/report_service.dart';
import '../providers.dart';
import '../v2/day_grouped_list.dart';
import '../v2/period_labels.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/timba_source.dart';
import 'global_search_screen.dart';
import 'dashboard_sections.dart';
import 'level_drill_screen.dart';

/// Indeks bucket bawaan: periode berjalan, atau bucket lampau terakhir.
int? defaultBucketIndex(List<PeriodBucket> buckets, DateTime now) {
  if (buckets.isEmpty) return null;
  for (var i = 0; i < buckets.length; i++) {
    final b = buckets[i];
    if (!now.isBefore(b.start) && now.isBefore(b.end)) return i;
  }
  final past = buckets.lastIndexWhere((b) => !b.isFuture);
  return past < 0 ? null : past;
}

/// L16 — Rincian per periode gaya Tetes: pilihan periode di kepala, empat
/// angka, batang uang keluar, lalu daftar per anggota atau gelas.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  late DateTime _anchor;
  int? _selected;

  @override
  void initState() {
    super.initState();
    final now = ref.read(nowProvider)();
    final month = DateTime.parse('${ref.read(selectedMonthProvider)}-01');
    _anchor = month.year == now.year && month.month == now.month
        ? DateTime(now.year, now.month, now.day)
        : month;
  }

  void _go(PeriodView view, DateTime anchor) {
    ref.read(dashboardViewProvider.notifier).state = view;
    setState(() {
      _anchor = PeriodReport.range(PeriodView.day, anchor).start;
      _selected = null;
    });
  }

  void _openLevel(LevelDrillArgs args) {
    Navigator.of(context).push(
      tetesRoute<void>(context, LevelDrillScreen(args: args)),
    );
  }

  void _onColumn(PeriodView view, List<PeriodBucket> buckets, int i) {
    final current =
        _selected ?? defaultBucketIndex(buckets, ref.read(nowProvider)());
    if (current == i) {
      final next = drillDown(view, buckets[i]);
      if (next != null) _go(next.view, next.anchor);
    } else {
      setState(() => _selected = i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(dashboardViewProvider);
    final key = (view: view, anchor: _anchor);
    final data = ref.watch(dashboardDataProvider(key));
    final count = data.maybeWhen(data: (d) => d.txCount, orElse: () => null);
    return TetesPage(
      body: Builder(
        builder: (context) => ListView(
          key: const Key('dash-scroll'),
          padding: EdgeInsets.zero,
          children: [
            _header(context, view, count),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: data.when(
                loading: () => const NyatetSkeletonCard(height: 220),
                error: (e, _) => NyatetErrorSection(
                  message: 'Rincian gagal dimuat',
                  onRetry: () => ref.invalidate(dashboardDataProvider),
                ),
                data: (d) => _body(context, view, d),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, PeriodView view, int? count) =>
      SkyHeader(
        mascot: false,
        title: SkyHeader.heading('Rincian'),
        actions: [
          IconButton(
            tooltip: 'Cari',
            color: Colors.white,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                  builder: (_) => const GlobalSearchScreen()),
            ),
            icon: const Icon(Icons.search_rounded),
          ),
        ],
        child: Column(
          children: [
            TetesSegments<PeriodView>(
              key: const Key('dash-segmented'),
              onSky: true,
              items: const [
                (PeriodView.year, 'Tahun'),
                (PeriodView.month, 'Bulan'),
                (PeriodView.week, 'Minggu'),
                (PeriodView.day, 'Hari'),
              ],
              value: view,
              onChanged: (v) => _go(v, _anchor),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  tooltip: 'Periode sebelumnya',
                  color: Colors.white,
                  onPressed: () => _go(view, shiftPeriod(view, _anchor, -1)),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        periodTitle(view, _anchor),
                        key: const Key('dash-period'),
                        textAlign: TextAlign.center,
                        style: TetesStyle.title(22, color: Colors.white),
                      ),
                      Text(
                        count == null ? '' : '$count transaksi',
                        key: const Key('dash-count'),
                        style: TetesStyle.body(14, color: TetesStyle.onSky),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Periode berikutnya',
                  color: Colors.white,
                  onPressed: () => _go(view, shiftPeriod(view, _anchor, 1)),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _body(BuildContext context, PeriodView view, DashboardData d) {
    LevelDrillArgs args(String title,
            {Basket? basket, String? categoryId, String? memberEmail}) =>
        LevelDrillArgs(
          view: view,
          anchor: _anchor,
          title: title,
          basket: basket,
          categoryId: categoryId,
          memberEmail: memberEmail,
        );
    final title = periodTitle(view, _anchor);

    if (view == PeriodView.day && d.txCount == 0 && d.timba.isEmpty) {
      return Padding(
        key: const Key('dash-day-empty'),
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            Text(
              'Tidak ada transaksi',
              textAlign: TextAlign.center,
              style: TetesStyle.title(24),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => _go(PeriodView.week, _anchor),
              child: const Text('Lihat seminggu'),
            ),
          ],
        ),
      );
    }

    final selected =
        _selected ?? defaultBucketIndex(d.buckets, ref.read(nowProvider)());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardStats(
          data: d,
          view: view,
          onTile: (title, basket) => _openLevel(args(title, basket: basket)),
          onTimba: () => showTimbaSource(
            context,
            ref,
            period: title,
            range: title,
            moves: d.timba,
            legacy: d.totals.current.disisihkan,
          ),
        ),
        const SizedBox(height: 24),
        if (view == PeriodView.day)
          DayTransactions(rows: d.dayRows)
        else
          DashboardChart(
            view: view,
            buckets: d.buckets,
            selected: selected,
            onColumn: (i) => _onColumn(view, d.buckets, i),
          ),
        const SizedBox(height: 24),
        DashboardGroupSection(
          view: view,
          anchor: _anchor,
          onGroup: _openLevel,
          argsFor: args,
        ),
      ],
    );
  }
}

/// Daftar transaksi satu hari, urut jam.
class DayTransactions extends ConsumerWidget {
  const DayTransactions({super.key, required this.rows});

  final List<Transaction> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = {
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        c.id: c,
    };
    final names = ref.watch(memberNamesProvider).value ?? const {};
    return Column(
      children: [
        for (final t in rows)
          TransactionRow(
            txn: t,
            category: categories[t.categoryId],
            memberName: memberLabel(names, t.memberEmail),
          ),
      ],
    );
  }
}
