// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/report_service.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/date_field.dart';
import '../v2/state_views.dart';
import '../v2/tokens.dart';
import '../widgets/pocket_glass.dart';
import 'cockpit_screen.dart' show openTransactionsWithFilter;
import 'dashboard_screen.dart';

/// Satu bulan untuk gelas "berapa persen pemasukan yang keluar".
class LaporanMonth {
  const LaporanMonth(this.month, this.summary);

  final DateTime month;
  final CashSummary summary;

  /// Keluar ÷ masuk; null bila tidak ada pemasukan.
  double? get ratio =>
      summary.masuk <= 0 ? null : summary.terpakai / summary.masuk;
}

/// Data layar Laporan untuk bulan terpilih.
class LaporanData {
  const LaporanData({
    required this.summary,
    required this.masukCount,
    required this.keluarCount,
    required this.months,
    required this.perGelas,
  });

  final CashSummary summary;
  final int masukCount;
  final int keluarCount;

  /// 4 bulan, terlama dulu; terakhir = bulan terpilih.
  final List<LaporanMonth> months;

  /// Keluar per kategori (gelas), urut terbesar.
  final List<GroupTotal> perGelas;
}

final laporanDataProvider = FutureProvider<LaporanData>((ref) async {
  // Ikut segar saat transaksi berubah (provider ini di luar moneyProviders).
  ref.watch(cashSummaryProvider);
  final service = ref.watch(reportServiceProvider);
  final policy = ref.watch(accessPolicyProvider);
  final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');
  final summary = await service.summary(policy, month);
  final masuk = await service.listBasket(policy, month, Basket.masuk);
  final keluar = await service.listBasket(policy, month, Basket.terpakai);
  final months = [
    for (var i = 3; i >= 0; i--) DateTime(month.year, month.month - i),
  ];
  return LaporanData(
    summary: summary,
    masukCount: masuk.length,
    keluarCount: keluar.length,
    months: [
      for (final m in months)
        LaporanMonth(
          m,
          m == month ? summary : await service.summary(policy, m),
        ),
    ],
    perGelas: await service.groupByCategory(keluar),
  );
});

/// Laporan tema air (mockup 11 Des 2026): 3 angka bulan ini, 4 gelas
/// "persen pemasukan yang keluar", batang "Keluar per gelas". Rincian
/// per periode (chart, drill) tetap di layar Dashboard lewat tautan.
class LaporanScreen extends ConsumerWidget {
  const LaporanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');
    final data = ref.watch(laporanDataProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan'),
        actions: [
          Flexible(
            child: NyatetDateField(
              label: 'Bulan',
              value: month,
              monthOnly: true,
              dense: true,
              onPicked: (picked) => ref
                  .read(selectedMonthProvider.notifier)
                  .state = ReportService.monthKey(picked),
            ),
          ),
          IconButton(
            key: const Key('laporan-rincian'),
            tooltip: 'Rincian per periode',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DashboardScreen()),
            ),
            icon: const Icon(Icons.insights_outlined),
          ),
        ],
      ),
      body: data.when(
        loading: () => const NyatetSkeletonCard(height: 240),
        error: (e, _) => NyatetErrorSection(
          message: 'Laporan gagal dimuat',
          onRetry: () => ref.invalidate(laporanDataProvider),
        ),
        data: (d) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(laporanDataProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _StatTiles(data: d),
              const SizedBox(height: 12),
              _MonthGlasses(months: d.months),
              const SizedBox(height: 12),
              _PerGelas(rows: d.perGelas, total: d.summary.terpakai),
            ],
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    return Container(
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.radius),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1)),
        ],
      ),
      child: child,
    );
  }
}

class _StatTiles extends ConsumerWidget {
  const _StatTiles({required this.data});

  final LaporanData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = NyatetTokens.of(context);
    Widget tile(String label, double amount, String sub, VoidCallback onTap,
            Key key) =>
        Expanded(
          child: InkWell(
            key: key,
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 11.5, color: t.label)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    glassAmount(amount),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Text(sub, style: TextStyle(fontSize: 10.5, color: t.label)),
              ],
            ),
          ),
        );
    return _Panel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tile(
            'Masuk',
            data.summary.masuk,
            '${data.masukCount} transaksi',
            () => openTransactionsWithFilter(ref, type: TransactionType.inFlow),
            const Key('laporan-masuk'),
          ),
          const SizedBox(width: 8),
          tile(
            'Keluar',
            data.summary.terpakai,
            '${data.keluarCount} transaksi',
            () =>
                openTransactionsWithFilter(ref, type: TransactionType.outFlow),
            const Key('laporan-keluar'),
          ),
          const SizedBox(width: 8),
          tile(
            'Ditimba',
            data.summary.disisihkan,
            'ke wishlist',
            () => openTransactionsWithFilter(
              ref,
              type: TransactionType.goalDeposit,
            ),
            const Key('laporan-ditimba'),
          ),
        ],
      ),
    );
  }
}

class _MonthGlasses extends ConsumerWidget {
  const _MonthGlasses({required this.months});

  final List<LaporanMonth> months;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = NyatetTokens.of(context);
    final current = months.last.month;
    final now = ref.watch(nowProvider)();
    final running = current.year == now.year && current.month == now.month;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Berapa persen pemasukan yang keluar',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ),
              Text('4 bulan', style: TextStyle(fontSize: 11, color: t.label)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, m) in months.indexed)
                Expanded(
                  child: _MonthGlass(
                    month: m,
                    inProgress: running && i == months.length - 1,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Air = uang keluar dibanding uang masuk.'
            '${running ? ' ${NyatetDateField.monthLabel(current).split(' ').first} masih berjalan.' : ''}',
            style: TextStyle(fontSize: 11, color: t.label),
          ),
        ],
      ),
    );
  }
}

class _MonthGlass extends StatelessWidget {
  const _MonthGlass({required this.month, required this.inProgress});

  final LaporanMonth month;
  final bool inProgress;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final ratio = month.ratio;
    final pct = ratio == null ? '–' : '${(ratio * 100).round()}%';
    final over = ratio != null && ratio > 1;
    final name = NyatetDateField.monthLabel(month.month).split(' ').first;
    final short = name.length > 3 ? name.substring(0, 3) : name;
    return Semantics(
      label: '$name: keluar ${formatRupiah(month.summary.terpakai)} dari masuk '
          '${formatRupiah(month.summary.masuk)}, $pct',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            pct,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: over ? t.redText : null,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 48,
            height: 76,
            child: CustomPaint(
              painter: GlassPainter(
                level: (ratio ?? 0).clamp(0.0, 1.0).toDouble(),
                // Bulan berjalan: sisa gelas diarsir (belum selesai).
                out: inProgress ? 1 : 0,
                edge: over ? t.redText : t.primary,
                water: t.waterMid,
                hatch: t.divider,
                hatchLine: Colors.transparent,
                wave: false,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(short, style: TextStyle(fontSize: 11.5, color: t.label)),
        ],
      ),
    );
  }
}

class _PerGelas extends ConsumerWidget {
  const _PerGelas({required this.rows, required this.total});

  final List<GroupTotal> rows;
  final double total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = NyatetTokens.of(context);
    final max = rows.isEmpty ? 0.0 : rows.first.total;
    return _Panel(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Keluar per gelas',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ),
                Text(formatRupiah(total),
                    style: TextStyle(fontSize: 11, color: t.label)),
              ],
            ),
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Belum ada uang keluar bulan ini',
                  style: TextStyle(color: t.label)),
            )
          else
            for (final r in rows)
              InkWell(
                onTap: () => openTransactionsWithFilter(
                  ref,
                  type: TransactionType.outFlow,
                  categoryId: r.id.isEmpty ? null : r.id,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 84,
                        child: Text(
                          r.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: max <= 0 ? 0 : r.total / max,
                            minHeight: 12,
                            backgroundColor: const Color(0xFFF2F3FA),
                            color: t.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 56,
                        child: Text(
                          glassAmount(r.total),
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
