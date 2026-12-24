// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/report_service.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/date_field.dart';
import '../v2/number_source_sheet.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../widgets/kamus_button.dart';
import '../widgets/pocket_glass.dart' show glassAmount;
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/timba_source.dart';
import '../widgets/vessel.dart';
import 'cockpit_screen.dart' show openTransactionsWithFilter;
import 'dashboard_screen.dart';

/// Satu bulan untuk gelas "uang masuk yang keluar".
class LaporanMonth {
  const LaporanMonth(this.month, this.summary, this.keluar);

  final DateTime month;
  final CashSummary summary;

  /// Transaksi keluar bulan itu.
  final List<Transaction> keluar;

  /// Keluar ÷ masuk; null bila tidak ada pemasukan.
  double? get ratio =>
      summary.masuk <= 0 ? null : summary.terpakai / summary.masuk;

  String get percent => switch (ratio) {
        final r? => '${(r * 100).round()}%',
        null => '–',
      };
}

/// Data layar Laporan untuk bulan terpilih.
class LaporanData {
  const LaporanData({
    required this.months,
    required this.perGelas,
    required this.timba,
  });

  /// 4 bulan, terlama dulu; terakhir = bulan terpilih.
  final List<LaporanMonth> months;

  /// Keluar per kategori (gelas), urut terbesar.
  final List<GroupTotal> perGelas;

  /// Timba lewat gelas bulan ini.
  final List<PocketMove> timba;

  LaporanMonth get current => months.last;
  CashSummary get summary => current.summary;

  /// Setoran lama + timba lewat gelas.
  double get ditimba => summary.disisihkan + ReportService.timbaTotal(timba);
}

final laporanDataProvider = FutureProvider<LaporanData>((ref) async {
  // Ikut segar saat transaksi berubah (provider ini di luar moneyProviders).
  ref.watch(cashSummaryProvider);
  final service = ref.watch(reportServiceProvider);
  final policy = ref.watch(accessPolicyProvider);
  final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');
  final months = [
    for (var i = 3; i >= 0; i--)
      await () async {
        final m = DateTime(month.year, month.month - i);
        return LaporanMonth(
          m,
          await service.summary(policy, m),
          await service.listBasket(policy, m, Basket.terpakai),
        );
      }(),
  ];
  return LaporanData(
    months: months,
    perGelas: await service.groupByCategory(months.last.keluar),
    timba: await service.timbaMoves(
        policy, month, DateTime(month.year, month.month + 1)),
  );
});

/// Laporan gaya Tetes: berapa persen uang masuk yang sudah keluar, tiga
/// angka bulan ini, empat gelas bulan, lalu batang per gelas. Rincian per
/// periode dibuka dari tombol paling bawah.
class LaporanScreen extends ConsumerWidget {
  const LaporanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');
    final data = ref.watch(laporanDataProvider);
    return TetesPage(
      body: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(laporanDataProvider),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              _Header(month: month, data: data.value),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: data.when(
                  loading: () => const NyatetSkeletonCard(height: 240),
                  error: (e, _) => NyatetErrorSection(
                    message: 'Laporan gagal dimuat',
                    onRetry: () => ref.invalidate(laporanDataProvider),
                  ),
                  data: (d) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Stats(data: d),
                      const SizedBox(height: 24),
                      Text('Uang masuk yang keluar',
                          style: TetesStyle.title(20)),
                      const SizedBox(height: 8),
                      _MonthGlasses(months: d.months),
                      const SizedBox(height: 24),
                      Text('Keluar per gelas', style: TetesStyle.title(20)),
                      const SizedBox(height: 4),
                      _PerGelas(rows: d.perGelas),
                      const SizedBox(height: 16),
                      FilledButton(
                        key: const Key('laporan-rincian'),
                        style:
                            tetesPill(kTetesSoft, SkyColors.of(context).deep),
                        onPressed: () => Navigator.of(context)
                            .push(tetesRoute(context, const DashboardScreen())),
                        child: const Text('Rincian per periode'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asal persen satu bulan: masuk, keluar, dan lima pengeluaran terbesar.
void _openMonthSource(BuildContext context, WidgetRef ref, LaporanMonth m) {
  final top = [...m.keluar]..sort((a, b) => b.amount.compareTo(a.amount));
  final label = NyatetDateField.monthLabel(m.month);
  final last = DateTime(m.month.year, m.month.month + 1, 0).day;
  showNumberSourceSheet(
    context,
    NumberSourceData(
      title: 'Keluar ${m.percent} dari uang masuk',
      periodLabel: label,
      value: m.summary.terpakai,
      formulaLines: [
        ('Keluar', m.summary.terpakai),
        ('dibagi Masuk', m.summary.masuk),
      ],
      count: m.keluar.length,
      rangeLabel: '1–$last $label',
      topRows: [
        for (final t in top.take(5))
          (t.merchant ?? t.note ?? labelTipe(t.type), t.amount),
      ],
      onOpenTransactions: () {
        ref.read(selectedMonthProvider.notifier).state =
            ReportService.monthKey(m.month);
        openTransactionsWithFilter(ref, type: TransactionType.outFlow);
      },
    ),
  );
}

class _Header extends ConsumerWidget {
  const _Header({required this.month, required this.data});

  final DateTime month;
  final LaporanData? data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = data?.current;
    final ratio = current?.ratio;
    return SkyHeader(
      title: SkyHeader.heading('Laporan'),
      mood: current == null || current.keluar.isEmpty
          ? TetesMood.tidur
          : ratio != null && ratio > 0.9
              ? TetesMood.cemas
              : TetesMood.senang,
      awake: ref.watch(homeTabProvider) == 2,
      actions: [
        NyatetDateField(
          label: 'Bulan',
          value: month,
          monthOnly: true,
          onPicked: (picked) => ref.read(selectedMonthProvider.notifier).state =
              ReportService.monthKey(picked),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  NyatetDateField.monthLabel(month),
                  style: TetesStyle.title(17, color: Colors.white),
                ),
                const Icon(Icons.arrow_drop_down_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
        const KamusButton(),
      ],
      child: current == null
          ? const SizedBox.shrink()
          : InkWell(
              key: const Key('laporan-persen'),
              onTap: () => _openMonthSource(context, ref, current),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Baru terpakai',
                      style: TetesStyle.body(15, color: Colors.white)),
                  Text(
                    current.percent,
                    style:
                        TetesStyle.title(48, color: Colors.white, height: 1.05),
                  ),
                  Text(
                    ratio == null
                        ? 'belum ada uang masuk'
                        : 'dari uang masuk bulan ini',
                    style: TetesStyle.body(14, color: TetesStyle.onSky),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Stats extends ConsumerWidget {
  const _Stats({required this.data});

  final LaporanData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = NyatetDateField.monthLabel(data.current.month);
    Widget tile(String key, String label, double amount, Color color,
            VoidCallback onTap) =>
        Expanded(
          child: TetesStat(
            key: Key('laporan-$key'),
            label: label,
            amount: glassAmount(amount),
            semanticAmount: formatRupiah(amount),
            color: color,
            onTap: onTap,
          ),
        );
    return Row(
      spacing: 8,
      children: [
        tile(
            'masuk',
            'Masuk',
            data.summary.masuk,
            VesselTone.krem.soft,
            () =>
                openTransactionsWithFilter(ref, type: TransactionType.inFlow)),
        tile(
            'keluar',
            'Keluar',
            data.summary.terpakai,
            VesselTone.biru.soft,
            () =>
                openTransactionsWithFilter(ref, type: TransactionType.outFlow)),
        tile(
          'ditimba',
          'Ditimba',
          data.ditimba,
          VesselTone.hijau.soft,
          () => showTimbaSource(
            context,
            ref,
            period: month,
            range: month,
            moves: data.timba,
            legacy: data.summary.disisihkan,
          ),
        ),
      ],
    );
  }
}

class _MonthGlasses extends ConsumerWidget {
  const _MonthGlasses({required this.months});

  final List<LaporanMonth> months;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
        children: [
          for (final m in months)
            Expanded(
              child: Semantics(
                button: true,
                label: '${NyatetDateField.monthLabel(m.month)}: keluar '
                    '${formatRupiah(m.summary.terpakai)} dari masuk '
                    '${formatRupiah(m.summary.masuk)}, ${m.percent}',
                excludeSemantics: true,
                onTap: () => _openMonthSource(context, ref, m),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _openMonthSource(context, ref, m),
                  child: Column(
                    children: [
                      Text(m.percent, style: TetesStyle.title(18)),
                      const SizedBox(height: 4),
                      VesselIcon(
                        Vessel.gelas,
                        size: 66,
                        tone: VesselTone.biru,
                        level: (m.ratio ?? 0).clamp(0.0, 1.0),
                        face: switch (m.ratio) {
                          null => VesselFace.tidur,
                          > 0.9 => VesselFace.cemas,
                          < 0.5 => VesselFace.senang,
                          _ => VesselFace.biasa,
                        },
                      ),
                      const SizedBox(height: 4),
                      Text(
                        kBulanPendek[m.month.month - 1],
                        style: TetesStyle.body(14, heavy: true),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
}

class _PerGelas extends ConsumerWidget {
  const _PerGelas({required this.rows});

  final List<GroupTotal> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text('Belum ada uang keluar bulan ini',
            style: TetesStyle.body(15, color: TetesStyle.grey)),
      );
    }
    final max = rows.first.total;
    return Column(
      children: [
        for (final r in rows)
          TetesBarRow(
            key: Key('laporan-gelas-${r.id}'),
            label: r.label,
            amount: r.total,
            share: max <= 0 ? 0 : r.total / max,
            vessel: ref.watch(glassLooksProvider).glass(r.label),
            onTap: () => openTransactionsWithFilter(
              ref,
              type: TransactionType.outFlow,
              categoryId: r.id.isEmpty ? null : r.id,
            ),
          ),
      ],
    );
  }
}
