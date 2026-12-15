// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/report_service.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/date_field.dart';
import '../v2/number_source_sheet.dart';
import '../v2/tokens.dart';
import 'budget_screen.dart';
import 'cockpit_screen.dart';

/// Satu baris daftar Alokasi: kategori keluar + alokasi + terpakai.
class AllocationLine {
  const AllocationLine({
    required this.category,
    required this.allocation,
    required this.spent,
  });

  final Category category;

  /// Null = belum ada alokasi bulan ini.
  final double? allocation;
  final double spent;

  double get _alloc => allocation ?? 0;

  /// Rasio terpakai/alokasi tanpa batas atas; -1 bila belum ada alokasi
  /// (supaya jatuh ke bawah daftar).
  double get ratio => _alloc <= 0 ? -1 : spent / _alloc;

  /// Persen dibulatkan ke bawah: 99,6% tidak boleh tampil sebagai 100%.
  int? get percent =>
      _alloc <= 0 ? null : (spent * 100 / _alloc + 1e-9).floor();

  /// Tag hanya muncul di ≥80% (amber 80–99, merah ≥100).
  bool get showTag => (percent ?? 0) >= 80;
  bool get over => (percent ?? 0) >= 100;
}

/// Urut rasio terpakai/alokasi menurun; sama besar → nama A–Z.
List<AllocationLine> sortAllocationLines(Iterable<AllocationLine> lines) {
  return lines.toList()
    ..sort((a, b) {
      final c = b.ratio.compareTo(a.ratio);
      return c != 0 ? c : a.category.name.compareTo(b.category.name);
    });
}

/// L4 — Alokasi dana per kategori (F10, U6). Alokasi = rencana bulan ini yang
/// mengisi kantong kategori. "Belum dialokasikan" mengikuti D-15/D-19.
class AllocationScreen extends ConsumerWidget {
  const AllocationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthKey = ref.watch(selectedMonthProvider);
    final month = DateTime.parse('$monthKey-01');
    final summary = ref.watch(cashSummaryProvider);
    final allocations = ref.watch(allocationRowsProvider);
    final unallocated = ref.watch(unallocatedProvider);
    final categories = ref.watch(categoriesProvider);
    final spend = ref.watch(categorySpendProvider);
    final session = ref.watch(sessionProvider);
    final canManage = ref.watch(canManagePocketsProvider);
    final private = ref.watch(privateWalletProvider);
    final t = NyatetTokens.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Atur gelas'),
        actions: [
          NyatetDateField(
            label: 'Bulan',
            value: month,
            monthOnly: true,
            onPicked: (picked) => ref
                .read(selectedMonthProvider.notifier)
                .state = ReportService.monthKey(picked),
          ),
          if (session.isAdmin && !private)
            IconButton(
              tooltip: 'Kategori',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const BudgetScreen(),
                ),
              ),
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: Column(
        children: [
          // Kartu atas tetap (freeze); hanya daftar yang menggulir.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: summary.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Ringkasan gagal: $e'),
              data: (s) => allocations.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Alokasi gagal: $e'),
                data: (rows) => _TopCard(
                  summary: s,
                  allocationTotal: rows.fold<double>(
                    0,
                    (sum, b) => sum + b.allocatedAmount,
                  ),
                  unallocated: unallocated.maybeWhen(
                    data: (v) => v,
                    orElse: () => null,
                  ),
                  month: month,
                  editable: canManage,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                if (canManage && !private) const _IncomeAverageCard(),
                if (!canManage)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Hanya admin yang bisa mengubah alokasi',
                      style: TextStyle(fontSize: 12, color: t.label),
                    ),
                  ),
                categories.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Kategori gagal dimuat: $e'),
                  data: (cats) => allocations.when(
                    loading: () => const SizedBox.shrink(),
                    error: (e, _) => Text('Alokasi gagal: $e'),
                    data: (rows) {
                      final spentOf = spend.maybeWhen(
                        data: (m) => m,
                        orElse: () => const <String, double>{},
                      );
                      // D-34: hanya kategori keluar.
                      final lines = sortAllocationLines([
                        for (final c in cats
                            .where((c) => c.type == TransactionType.outFlow))
                          AllocationLine(
                            category: c,
                            allocation: rows
                                .where((b) => b.categoryId == c.id)
                                .map((b) => b.allocatedAmount)
                                .firstOrNull,
                            spent: spentOf[c.id] ?? 0,
                          ),
                      ]);
                      if (lines.isEmpty) {
                        return const Text('Belum ada kategori pengeluaran');
                      }
                      return Card(
                        margin: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < lines.length; i++) ...[
                              if (i > 0) Divider(height: 1, color: t.divider),
                              _AllocationRow(
                                line: lines[i],
                                editable: canManage,
                                allocationTotal: rows.fold<double>(
                                  0,
                                  (sum, b) => sum + b.allocatedAmount,
                                ),
                                masuk: summary.maybeWhen(
                                  data: (s) => s.masuk,
                                  orElse: () => 0.0,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Saran "Rata-rata pemasukan Rp X · Pakai": median 3 bulan penuh terakhir,
/// disimpan sebagai perkiraan pemasukan. Tersembunyi bila belum ada bulan
/// penuh atau perkiraan sudah sama.
class _IncomeAverageCard extends ConsumerWidget {
  const _IncomeAverageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final average = ref.watch(incomeAverageProvider).value;
    final estimate = ref.watch(incomeEstimateProvider).value;
    if (average == null || average <= 0 || estimate == average) {
      return const SizedBox.shrink();
    }
    final t = NyatetTokens.of(context);
    return Card(
      key: const Key('alokasi-saran-pemasukan'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Rata-rata pemasukan ${formatRupiah(average)}',
                style: TextStyle(color: t.label),
              ),
            ),
            TextButton(
              key: const Key('alokasi-saran-pakai'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await ref
                    .read(familySettingsProvider)
                    .save(incomeEstimate: average);
                ref.invalidate(incomeEstimateProvider);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      'Perkiraan pemasukan ${formatRupiah(average)} disimpan',
                    ),
                  ),
                );
              },
              child: const Text('Pakai'),
            ),
          ],
        ),
      ),
    );
  }
}

String _prevMonthKey(DateTime month) =>
    ReportService.monthKey(DateTime(month.year, month.month - 1));

class _TopCard extends ConsumerWidget {
  const _TopCard({
    required this.summary,
    required this.allocationTotal,
    required this.unallocated,
    required this.month,
    required this.editable,
  });

  final CashSummary summary;
  final double allocationTotal;
  final double? unallocated;
  final DateTime month;
  final bool editable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = NyatetTokens.of(context);
    final masuk = summary.masuk;
    final tujuan = summary.disisihkan;
    final belum = unallocated ?? (masuk - allocationTotal - tujuan);
    final lewat = belum < 0;
    final prev = DateTime(month.year, month.month - 1);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masuk ${formatRupiah(masuk)}',
              key: const Key('alokasi-masuk'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Semantics(
              label: 'Alokasi ${formatRupiah(allocationTotal)}, '
                  'tujuan ${formatRupiah(tujuan)}, '
                  'belum dialokasikan ${formatRupiah(belum)}',
              child: ExcludeSemantics(
                child: _StackedBar(
                  alokasi: allocationTotal,
                  tujuan: tujuan,
                  masuk: masuk,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _LegendItem(
                  swatch: _Swatch.solid(t.primary),
                  text: 'Alokasi ${formatShortRupiah(allocationTotal)}',
                ),
                _LegendItem(
                  swatch: _Swatch.solid(t.primary.withOpacity(0.5)),
                  text: 'Tujuan ${formatShortRupiah(tujuan)}',
                ),
                _LegendItem(
                  swatch: _Swatch.outline(lewat ? t.redText : t.controlLine),
                  text: lewat
                      ? '▲ Lewat ${formatShortRupiah(-belum)}'
                      : 'Belum ${formatShortRupiah(belum)}',
                  color: lewat ? t.redText : null,
                  bold: lewat,
                  key: const Key('alokasi-unallocated'),
                ),
              ],
            ),
            if (masuk <= 0 && allocationTotal > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Rencana',
                  key: const Key('alokasi-rencana'),
                  style: TextStyle(fontSize: 12, color: t.label),
                ),
              ),
            if (editable) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  key: const Key('alokasi-salin'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => _copyFromPrevious(context, ref, month),
                  child: Text(
                    'Salin dari ${NyatetDateField.monthLabel(prev)}',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _copyFromPrevious(
  BuildContext context,
  WidgetRef ref,
  DateTime month,
) async {
  final repo = ref.read(allocationRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  final fromKey = _prevMonthKey(month);
  final toKey = ReportService.monthKey(month);
  final prevLabel =
      NyatetDateField.monthLabel(DateTime(month.year, month.month - 1));
  final source = await repo.allocationsFor(fromKey);
  if (source.isEmpty) {
    messenger.showSnackBar(
      SnackBar(content: Text('Tidak ada alokasi di $prevLabel')),
    );
    return;
  }
  final current = await repo.allocationsFor(toKey);
  if (current.isNotEmpty) {
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Timpa alokasi ${NyatetDateField.monthLabel(month)}?'),
        content: Text(
          'Bulan ini sudah punya alokasi. Kategori yang ada di $prevLabel '
          'akan diganti nilainya.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Timpa'),
          ),
        ],
      ),
    );
    if (ok != true) return;
  }
  try {
    final r = await repo.copyAllocations(
      policy: ref.read(accessPolicyProvider),
      fromMonthKey: fromKey,
      toMonthKey: toKey,
    );
    ref.refreshMoneyProviders();
    final buf = StringBuffer('${r.copied} alokasi disalin dari $prevLabel');
    messenger.showSnackBar(SnackBar(content: Text(buf.toString())));
  } on AllocationRuleViolation catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('Tidak disalin — ${e.message}')),
    );
  }
}

/// Bar bertumpuk: alokasi (primary), tujuan (primary 50%), sisanya kosong.
class _StackedBar extends StatelessWidget {
  const _StackedBar({
    required this.alokasi,
    required this.tujuan,
    required this.masuk,
  });

  final double alokasi;
  final double tujuan;
  final double masuk;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final whole = [masuk, alokasi + tujuan].reduce((a, b) => a > b ? a : b);
    int flex(double v) => whole <= 0 ? 0 : (v / whole * 1000).round();
    final a = flex(alokasi < 0 ? 0 : alokasi);
    final g = flex(tujuan < 0 ? 0 : tujuan);
    final rest = (1000 - a - g).clamp(0, 1000);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 12,
        child: Row(
          key: const Key('alokasi-bar'),
          children: [
            if (a > 0)
              Expanded(
                flex: a,
                child: ColoredBox(
                  key: const Key('bar-alokasi'),
                  color: t.primary,
                ),
              ),
            if (g > 0)
              Expanded(
                flex: g,
                child: ColoredBox(
                  key: const Key('bar-tujuan'),
                  color: t.primary.withOpacity(0.5),
                ),
              ),
            if (rest > 0)
              Expanded(
                flex: rest,
                child: ColoredBox(
                  key: const Key('bar-belum'),
                  color: t.divider,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch.solid(this.color) : outline = false;
  const _Swatch.outline(this.color) : outline = true;

  final Color color;
  final bool outline;

  @override
  Widget build(BuildContext context) => Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: outline ? null : color,
          border: outline ? Border.all(color: color, width: 1.5) : null,
        ),
      );
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.swatch,
    required this.text,
    this.color,
    this.bold = false,
    super.key,
  });

  final Widget swatch;
  final String text;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        swatch,
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            color: color,
            fontWeight: bold ? FontWeight.w600 : null,
          ),
        ),
      ],
    );
  }
}

class _AllocationRow extends ConsumerWidget {
  const _AllocationRow({
    required this.line,
    required this.editable,
    required this.allocationTotal,
    required this.masuk,
  });

  final AllocationLine line;
  final bool editable;
  final double allocationTotal;
  final double masuk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = NyatetTokens.of(context);
    final alloc = line.allocation ?? 0;
    final pct = line.percent;
    final Color barColor = line.over
        ? t.redText
        : line.showTag
            ? t.amberText
            : t.primary;
    final String sub;
    if (line.allocation == null) {
      sub = 'Belum dialokasikan';
    } else if (line.spent > alloc) {
      sub = 'Lewat ${formatRupiah(line.spent - alloc)}';
    } else {
      sub = 'Sisa ${formatRupiah(alloc - line.spent)}';
    }
    return InkWell(
      key: Key('alokasi-row-${line.category.id}'),
      onTap: () => _showSource(context, ref),
      onLongPress: editable ? () => _edit(context, ref) : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 170),
                        child: Text(
                          line.category.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (line.showTag) ...[
                        const SizedBox(width: 8),
                        Container(
                          key: Key('alokasi-tag-${line.category.id}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: line.over ? t.redBg : t.amberBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '▲ $pct%',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: line.over ? t.redText : t.amberText,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '${_plain(line.spent)} / '
                    '${line.allocation == null ? '–' : _plain(alloc)}',
                    style: TextStyle(fontSize: 14, color: t.label),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: allocationRatio(line.spent, alloc),
                  minHeight: 6,
                  backgroundColor: t.divider,
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sub,
                style: TextStyle(
                  fontSize: 13,
                  color: line.over ? t.redText : t.label,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Nominal ringkas tanpa "Rp": `2.080.000`.
  static String _plain(double v) => formatRupiah(v).replaceFirst('Rp ', '');

  Future<void> _showSource(BuildContext context, WidgetRef ref) async {
    final monthKey = ref.read(selectedMonthProvider);
    final month = DateTime.parse('$monthKey-01');
    final rows = await ref.read(reportServiceProvider).listBasket(
          ref.read(accessPolicyProvider),
          month,
          Basket.terpakai,
          categoryId: line.category.id,
        );
    if (!context.mounted) return;
    final end = DateTime(month.year, month.month + 1, 0);
    final label = NyatetDateField.monthLabel(month);
    await showNumberSourceSheet(
      context,
      NumberSourceData(
        title: 'Terpakai ${line.category.name}',
        periodLabel: label,
        value: line.spent,
        formulaLines: [('terpakai = Σ trx ${line.category.name}', line.spent)],
        count: rows.length,
        rangeLabel: '1 $label – ${end.day} $label',
        topRows: [
          for (final t in rows.take(5))
            (t.merchant ?? t.note ?? 'Transaksi', t.amount),
        ],
        onOpenTransactions: () => openTransactionsWithFilter(
          ref,
          type: TransactionType.outFlow,
          categoryId: line.category.id,
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final category = line.category;
    final current = line.allocation;
    final otherTotal = allocationTotal - (current ?? 0);
    final messenger = ScaffoldMessenger.of(context);
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => _AllocationDialog(
        title: 'Alokasi ${category.name}',
        initial: current == null ? '' : _plain(current),
        otherTotal: otherTotal,
        masuk: masuk,
        current: current ?? 0,
      ),
    );
    if (text == null) return;

    final monthKey = ref.read(selectedMonthProvider);
    try {
      final result = await ref.read(allocationRepositoryProvider).setAllocation(
            policy: ref.read(accessPolicyProvider),
            monthKey: monthKey,
            categoryId: category.id,
            amount: parseRupiah(text),
          );
      ref.refreshMoneyProviders();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            result.planned
                ? 'Alokasi disimpan sebagai rencana — pemasukan belum masuk'
                : 'Alokasi tersimpan',
          ),
        ),
      );
    } on AllocationRuleViolation catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}

/// Dialog atur alokasi: bila total melebihi masuk, peringatan merah muncul
/// dan Simpan dinonaktifkan — kecuali nilai diturunkan, yang selalu boleh
/// (aturan sama dengan repository, D-15).
class _AllocationDialog extends StatefulWidget {
  const _AllocationDialog({
    required this.title,
    required this.initial,
    required this.otherTotal,
    required this.masuk,
    required this.current,
  });

  final String title;
  final String initial;
  final double otherTotal;
  final double masuk;

  /// Alokasi tersimpan kategori ini; nilai lebih kecil selalu bisa disimpan.
  final double current;

  @override
  State<_AllocationDialog> createState() => _AllocationDialogState();
}

class _AllocationDialogState extends State<_AllocationDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final value = parseRupiah(_controller.text);
    final total = widget.otherTotal + value;
    final over = widget.masuk > 0 && total > widget.masuk;
    final lowering = value < widget.current;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            inputFormatters: [RupiahInputFormatter()],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Alokasi per bulan',
              prefixText: 'Rp ',
            ),
          ),
          if (over)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '▲ Total alokasi melebihi masuk '
                '${formatRupiah(total - widget.masuk)}',
                key: const Key('alokasi-dialog-over'),
                style: TextStyle(
                  color: t.redText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: over && !lowering
              ? null
              : () => Navigator.of(context).pop(_controller.text),
          child: const Text('Simpan alokasi'),
        ),
      ],
    );
  }
}
