// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/period_report.dart';
import '../../domain/report_service.dart';
import '../providers.dart';
import '../v2/period_labels.dart';
import '../v2/state_views.dart';
import '../v2/tokens.dart';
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

/// L16 — Dashboard (SPEC v2 §8.2): segmented periode, 4 keranjang, chart
/// balance, `Lihat per`. Layar push tanpa bottom nav.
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
      MaterialPageRoute<void>(builder: (_) => LevelDrillScreen(args: args)),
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
    final title = periodTitle(view, _anchor);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rincian per periode'),
        actions: [
          IconButton(
            tooltip: 'Cari',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                  builder: (_) => const GlobalSearchScreen()),
            ),
            icon: const Icon(Icons.search),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<PeriodView>(
                key: const Key('dash-segmented'),
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  side: BorderSide(color: NyatetTokens.of(context).controlLine),
                ),
                segments: const [
                  ButtonSegment(value: PeriodView.year, label: Text('Tahun')),
                  ButtonSegment(value: PeriodView.month, label: Text('Bulan')),
                  ButtonSegment(value: PeriodView.week, label: Text('Minggu')),
                  ButtonSegment(value: PeriodView.day, label: Text('Hari')),
                ],
                selected: {view},
                onSelectionChanged: (s) => _go(s.first, _anchor),
              ),
            ),
          ),
          Row(
            children: [
              IconButton(
                tooltip: 'Periode sebelumnya',
                onPressed: () => _go(view, shiftPeriod(view, _anchor, -1)),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  count == null ? title : '$title · $count transaksi',
                  key: const Key('dash-period'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Periode berikutnya',
                onPressed: () => _go(view, shiftPeriod(view, _anchor, 1)),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Expanded(
            child: data.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: NyatetSkeletonCard(height: 220),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(16),
                child: NyatetErrorSection(
                  message: 'Dashboard gagal dimuat',
                  onRetry: () => ref.invalidate(dashboardDataProvider),
                ),
              ),
              data: (d) => _body(context, view, d),
            ),
          ),
        ],
      ),
    );
  }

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

    if (view == PeriodView.day && d.txCount == 0) {
      return NyatetEmptyState(
        key: const Key('dash-day-empty'),
        title: 'Tidak ada transaksi pada ${periodTitle(view, _anchor)}',
        actionLabel: 'Pindah periode',
        action: () => _go(PeriodView.week, _anchor),
      );
    }

    final selected =
        _selected ?? defaultBucketIndex(d.buckets, ref.read(nowProvider)());
    return ListView(
      key: const Key('dash-scroll'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        DashboardBasketCard(
          totals: d.totals,
          view: view,
          onTile: (title, basket) => _openLevel(args(title, basket: basket)),
        ),
        const SizedBox(height: 8),
        if (view == PeriodView.day)
          DashboardDayCard(
            rows: d.dayRows,
            onAll: () => _openLevel(args(periodTitle(view, _anchor))),
          )
        else
          DashboardChartCard(
            view: view,
            buckets: d.buckets,
            selected: selected,
            periodKey: (view, _anchor),
            onColumn: (i) => _onColumn(view, d.buckets, i),
          ),
        const SizedBox(height: 8),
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
