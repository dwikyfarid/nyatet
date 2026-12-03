// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/period_report.dart';
import '../../domain/report_service.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/balance_chart.dart';
import '../v2/category_icon.dart';
import '../v2/day_grouped_list.dart';
import '../v2/period_labels.dart';
import '../v2/state_views.dart';
import '../v2/tokens.dart';
import 'global_search_screen.dart';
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
        title: const Text('Dashboard'),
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
        _BasketCard(
          totals: d.totals,
          view: view,
          onTile: (title, basket) => _openLevel(args(title, basket: basket)),
        ),
        const SizedBox(height: 8),
        if (view == PeriodView.day)
          _DayCard(
            rows: d.dayRows,
            onAll: () => _openLevel(args(periodTitle(view, _anchor))),
          )
        else
          _ChartCard(
            view: view,
            buckets: d.buckets,
            selected: selected,
            periodKey: (view, _anchor),
            onColumn: (i) => _onColumn(view, d.buckets, i),
          ),
        const SizedBox(height: 8),
        _GroupSection(
          view: view,
          anchor: _anchor,
          onGroup: _openLevel,
          argsFor: args,
        ),
      ],
    );
  }
}

/// Kartu 4 keranjang 2×2 nominal penuh + baris pembanding eksplisit.
class _BasketCard extends StatelessWidget {
  const _BasketCard({
    required this.totals,
    required this.view,
    required this.onTile,
  });

  final PeriodTotals totals;
  final PeriodView view;
  final void Function(String title, Basket? basket) onTile;

  @override
  Widget build(BuildContext context) {
    final c = totals.current;
    final p = totals.previous;
    final t = NyatetTokens.of(context);
    Widget tile(String marker, String label, double v, Basket? b) {
      final negative = v < 0;
      return Expanded(
        child: Semantics(
          button: true,
          label: '$label ${formatRupiah(v)}',
          excludeSemantics: true,
          child: InkWell(
            key: Key('dash-tile-$label'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => onTile(label, b),
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: t.divider.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$marker $label',
                      style: Theme.of(context).textTheme.bodySmall),
                  Text(
                    negative ? '▼ −${formatRupiah(v.abs())}' : formatRupiah(v),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: negative ? t.redText : null,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    String diff(String label, double now, double before) {
      final d = now - before;
      if (d == 0) return '$label = sama';
      return '$label ${d > 0 ? '▲' : '▼'} ${formatRupiah(d.abs())}';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tile('▲', 'Masuk', c.masuk, Basket.masuk),
                  const SizedBox(width: 8),
                  tile('▼', 'Terpakai', c.terpakai, Basket.terpakai),
                ],
              ),
            ),
            const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tile('◆', 'Disisihkan', c.disisihkan, Basket.disisihkan),
                  const SizedBox(width: 8),
                  tile('=', 'Sisa kas', c.sisaKas, null),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'vs ${periodTitle(view, totals.previousStart)}: '
              '${diff('Terpakai', c.terpakai, p.terpakai)} · '
              '${diff('Masuk', c.masuk, p.masuk)}',
              key: const Key('dash-compare'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Chart balance + legenda mini + baris angka kolom terpilih.
class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.view,
    required this.buckets,
    required this.selected,
    required this.periodKey,
    required this.onColumn,
  });

  final PeriodView view;
  final List<PeriodBucket> buckets;
  final int? selected;
  final Object periodKey;
  final ValueChanged<int> onColumn;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final theme = Theme.of(context);
    final heading = switch (view) {
      PeriodView.year => 'Per bulan',
      PeriodView.month => 'Per minggu',
      _ => 'Per hari',
    };
    Widget legend(Color c, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 4),
            Text(label, style: theme.textTheme.bodySmall),
          ],
        );
    final row =
        selected == null ? null : chartLabelRow(view, buckets[selected!]);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(heading,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                // Legenda mini 3 item (D-67 butir 5).
                ExcludeSemantics(
                  child: Wrap(
                    spacing: 10,
                    children: [
                      legend(
                          ChartTokens.inShadow.withValues(alpha: 0.5), 'Masuk'),
                      legend(ChartTokens.outShadow.withValues(alpha: 0.5),
                          'Keluar'),
                      legend(ChartTokens.balance, 'Balance'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            BalanceChart(
              bars: [for (final b in buckets) ChartBar.fromBucket(b, view)],
              selected: selected,
              periodKey: periodKey,
              onColumnTap: onColumn,
            ),
            if (row != null)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: t.divider.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text.rich(
                  key: const Key('chart-label-row'),
                  TextSpan(
                    children: [
                      TextSpan(
                        text: row.period,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                          text: '  ${row.values.substring(
                        0,
                        row.values.length - row.balance.length,
                      )}'),
                      TextSpan(
                        text: row.balance,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: row.negative ? t.redText : null,
                        ),
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tampilan Hari (D-71): tanpa bar, daftar transaksi urut jam.
class _DayCard extends ConsumerWidget {
  const _DayCard({required this.rows, required this.onAll});

  final List<Transaction> rows;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).maybeWhen(
          data: (list) => {for (final c in list) c.id: c},
          orElse: () => const <String, Category>{},
        );
    final names = ref.watch(memberNamesProvider).maybeWhen(
          data: (m) => m,
          orElse: () => const <String, String>{},
        );
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            key: const Key('dash-day-all'),
            title: Text('${rows.length} transaksi · urut jam'),
            trailing: const Icon(Icons.chevron_right),
            onTap: onAll,
          ),
          for (final t in rows)
            TransactionRow(
              txn: t,
              category: categories[t.categoryId],
              memberName: memberLabel(names, t.memberEmail),
            ),
        ],
      ),
    );
  }
}

/// `Lihat per` satu dropdown (D-64) + baris grup → Level drill.
class _GroupSection extends ConsumerWidget {
  const _GroupSection({
    required this.view,
    required this.anchor,
    required this.onGroup,
    required this.argsFor,
  });

  final PeriodView view;
  final DateTime anchor;
  final ValueChanged<LevelDrillArgs> onGroup;
  final LevelDrillArgs Function(String title,
      {Basket? basket, String? categoryId, String? memberEmail}) argsFor;

  static const _labels = {
    LihatPer.anggota: 'Anggota',
    LihatPer.kategori: 'Kategori',
    LihatPer.pemasukan: 'Pemasukan',
    LihatPer.pengeluaran: 'Pengeluaran',
    LihatPer.arusKas: 'Arus kas',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final per = ref.watch(lihatPerProvider);
    final groups = ref
        .watch(dashboardGroupsProvider((view: view, anchor: anchor, per: per)));
    final names = ref.watch(memberNamesProvider).maybeWhen(
          data: (m) => m,
          orElse: () => const <String, String>{},
        );
    final theme = Theme.of(context);
    final t = NyatetTokens.of(context);

    LevelDrillArgs drill(GroupTotal g, String label) => switch (per) {
          LihatPer.anggota =>
            argsFor(label, basket: Basket.terpakai, memberEmail: g.id),
          LihatPer.kategori ||
          LihatPer.pengeluaran =>
            argsFor(label, basket: Basket.terpakai, categoryId: g.id),
          LihatPer.pemasukan =>
            argsFor(label, basket: Basket.masuk, categoryId: g.id),
          LihatPer.arusKas => argsFor(label,
              basket: switch (g.id) {
                'masuk' => Basket.masuk,
                'terpakai' => Basket.terpakai,
                'disisihkan' => Basket.disisihkan,
                _ => null,
              }),
        };

    Widget leading(GroupTotal g, String label) => switch (per) {
          LihatPer.anggota => ExcludeSemantics(
              child: CircleAvatar(
                radius: 16,
                backgroundColor: t.divider,
                child: Text(label.isEmpty ? '?' : label[0].toUpperCase()),
              ),
            ),
          LihatPer.arusKas => SizedBox(
              width: 32,
              child: Center(
                child: Text(switch (g.id) {
                  'masuk' => '▲',
                  'terpakai' => '▼',
                  'disisihkan' => '◆',
                  _ => '=',
                }),
              ),
            ),
          _ => CategoryAvatar(
              name: g.label,
              type: per == LihatPer.pemasukan
                  ? TransactionType.inFlow
                  : TransactionType.outFlow,
            ),
        };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Lihat per',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ),
            PopupMenuButton<LihatPer>(
              key: const Key('lihat-per'),
              tooltip: 'Pilih Lihat per',
              initialValue: per,
              onSelected: (v) => ref.read(lihatPerProvider.notifier).state = v,
              itemBuilder: (_) => [
                for (final e in _labels.entries)
                  PopupMenuItem(value: e.key, child: Text(e.value)),
              ],
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: t.controlLine),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('${_labels[per]} ▾'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        groups.when(
          loading: () => const NyatetSkeletonCard(height: 120),
          error: (e, _) => NyatetErrorSection(
            message: 'Rincian gagal dimuat',
            onRetry: () => ref.invalidate(dashboardGroupsProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Belum ada transaksi di periode ini'),
                ),
              );
            }
            final sum = list.fold(0.0, (a, g) => a + g.total);
            return Card(
              child: Column(
                children: [
                  for (final g in list)
                    Builder(builder: (context) {
                      final label = per == LihatPer.anggota
                          ? memberLabel(names, g.id)
                          : g.label;
                      final pct = per == LihatPer.arusKas || sum == 0
                          ? ''
                          : ' · ${(g.total / sum * 100).round()}%';
                      return ListTile(
                        key: Key('group-${g.id}'),
                        leading: leading(g, label),
                        title: Text(label),
                        subtitle: Text('${g.count} transaksi$pct'),
                        trailing: Text(
                          g.total < 0
                              ? '▼ −${formatRupiah(g.total.abs())}'
                              : formatRupiah(g.total),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: g.total < 0 ? t.redText : null,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        onTap: () => onGroup(drill(g, label)),
                      );
                    }),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
