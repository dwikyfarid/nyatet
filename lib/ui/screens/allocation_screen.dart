// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/report_service.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/date_field.dart';
import '../v2/number_source_sheet.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../v2/tokens.dart';
import '../widgets/kamus_button.dart';
import '../widgets/amount_dialog.dart';
import '../widgets/glass_picker.dart';
import '../widgets/quick_record.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';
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

/// L4 — Atur gelas (F10): jatah tiap gelas bulan ini. "Belum dijatah"
/// mengikuti D-15/D-19. Perubahan dikumpulkan dulu, lalu disimpan sekaligus.
class AllocationScreen extends ConsumerStatefulWidget {
  const AllocationScreen({super.key});

  @override
  ConsumerState<AllocationScreen> createState() => _AllocationScreenState();
}

class _AllocationScreenState extends ConsumerState<AllocationScreen> {
  /// Jatah yang diubah tetapi belum disimpan, per kategori.
  final Map<String, double> _draft = {};
  bool _saving = false;

  /// Menyimpan semua perubahan; false = ada yang ditolak.
  Future<bool> _save(BuildContext context, Map<String, double> saved) async {
    final recorder = QuickRecorder.of(context);
    final repo = ref.read(allocationRepositoryProvider);
    final policy = ref.read(accessPolicyProvider);
    final month = ref.read(selectedMonthProvider);
    setState(() => _saving = true);
    double change(String id) => _draft[id]! - (saved[id] ?? 0);
    // Yang turun dulu, supaya yang naik kebagian tempat.
    final order = _draft.keys.toList()
      ..sort((a, b) => change(a).compareTo(change(b)));
    String? refused;
    var planned = false;
    try {
      for (final id in order) {
        final result = await repo.setAllocation(
          policy: policy,
          monthKey: month,
          categoryId: id,
          amount: _draft[id]!,
        );
        planned = planned || result.planned;
        _draft.remove(id);
      }
    } on AllocationRuleViolation catch (e) {
      refused = e.message;
    } finally {
      ref.refreshMoneyProviders();
      if (mounted) setState(() => _saving = false);
    }
    if (refused == null) {
      recorder.hint(planned
          ? 'Disimpan sebagai rencana, uangnya belum masuk'
          : 'Jatah gelas disimpan');
    } else {
      recorder.warn('Belum disimpan: $refused');
    }
    return refused == null;
  }

  Future<void> _leave(BuildContext context, Map<String, double> saved) async {
    final navigator = Navigator.of(context);
    final keep = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Simpan perubahan?', style: TetesStyle.title(21)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Buang'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (keep == null || !context.mounted) return;
    if (keep) {
      if (!await _save(context, saved)) return;
    } else {
      setState(_draft.clear);
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final monthKey = ref.watch(selectedMonthProvider);
    final month = DateTime.parse('$monthKey-01');
    final summary = ref.watch(cashSummaryProvider);
    final allocations = ref.watch(allocationRowsProvider);
    final categories = ref.watch(categoriesProvider);
    final spend = ref.watch(categorySpendProvider).value ?? const {};
    final canManage = ref.watch(canManagePocketsProvider);
    final private = ref.watch(privateWalletProvider);
    final manage = ref.watch(sessionProvider).isAdmin && !private;

    final saved = {
      for (final b in allocations.value ?? const <Budget>[])
        b.categoryId: b.allocatedAmount,
    };
    final lines = sortAllocationLines([
      // D-34: hanya kategori keluar.
      for (final c in categories.value ?? const <Category>[])
        if (c.type == TransactionType.outFlow)
          AllocationLine(
            category: c,
            allocation: saved[c.id],
            spent: spend[c.id] ?? 0,
          ),
    ]);
    double limitOf(String id) => _draft[id] ?? saved[id] ?? 0;
    final total = {...saved, ..._draft}.values.fold(0.0, (a, b) => a + b);
    final failed =
        summary.hasError || allocations.hasError || categories.hasError;
    final ready = summary.hasValue && allocations.hasValue;

    return TetesPage(
      bottom: !canManage || lines.isEmpty
          ? null
          : Builder(
              builder: (context) => SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton(
                    key: const Key('alokasi-simpan'),
                    style: tetesPill(TetesStyle.gold, TetesStyle.ink),
                    onPressed: _draft.isEmpty || _saving
                        ? null
                        : () => _save(context, saved),
                    child: const Text('Simpan'),
                  ),
                ),
              ),
            ),
      body: Builder(
        builder: (context) => PopScope(
          canPop: _draft.isEmpty,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) _leave(context, saved);
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              SkyHeader(
                title: SkyHeader.heading('Atur gelas'),
                mascot: false,
                actions: [
                  NyatetDateField(
                    label: 'Bulan',
                    value: month,
                    monthOnly: true,
                    onPicked: (picked) {
                      setState(_draft.clear);
                      ref.read(selectedMonthProvider.notifier).state =
                          ReportService.monthKey(picked);
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(NyatetDateField.monthLabel(month),
                              style: TetesStyle.title(16, color: Colors.white)),
                          const Icon(Icons.arrow_drop_down_rounded,
                              color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                  if (manage)
                    IconButton(
                      tooltip: 'Kelola gelas',
                      color: Colors.white,
                      onPressed: () => Navigator.of(context).push(
                          tetesRoute<void>(context, const BudgetScreen())),
                      icon: const Icon(Icons.grid_view_rounded),
                    ),
                  const KamusButton(),
                ],
                child: !ready
                    ? const SizedBox(height: 96)
                    : _Unassigned(
                        masuk: summary.value!.masuk,
                        wishlist: summary.value!.disisihkan,
                        total: total,
                        month: month,
                        parts: [
                          for (final l in lines)
                            (l.category.name, limitOf(l.category.id)),
                        ],
                      ),
              ),
              if (failed)
                NyatetErrorSection(
                  message: 'Jatah gagal dimuat',
                  onRetry: () => ref
                    ..invalidate(categoriesProvider)
                    ..refreshMoneyProviders(),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (canManage)
                      FilledButton(
                        key: const Key('alokasi-salin'),
                        style:
                            tetesPill(kTetesSoft, SkyColors.of(context).deep),
                        onPressed: () async {
                          if (await _copyFromPrevious(context, ref, month) &&
                              mounted) {
                            setState(_draft.clear);
                          }
                        },
                        child: Text('Salin dari '
                            '${NyatetDateField.monthLabel(_previous(month))}'),
                      )
                    else
                      Text(
                        'Hanya admin yang bisa mengubah jatah',
                        style: TetesStyle.body(15, color: TetesStyle.grey),
                      ),
                    if (canManage && !private) const _IncomeAverageCard(),
                    const SizedBox(height: 8),
                    if (categories.hasValue && lines.isEmpty)
                      Text('Belum ada gelas',
                          style: TetesStyle.body(15, color: TetesStyle.grey)),
                    for (final l in lines)
                      _GlassRow(
                        line: AllocationLine(
                          category: l.category,
                          allocation: _draft[l.category.id] ?? l.allocation,
                          spent: l.spent,
                        ),
                        onChanged: !canManage || _saving
                            ? null
                            : (v) => setState(() {
                                  final id = l.category.id;
                                  v == (saved[id] ?? 0)
                                      ? _draft.remove(id)
                                      : _draft[id] = v;
                                }),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Belum dijatah" dan batang isi per gelas. Ketuk = hitungannya.
class _Unassigned extends ConsumerWidget {
  const _Unassigned({
    required this.masuk,
    required this.wishlist,
    required this.total,
    required this.month,
    required this.parts,
  });

  final double masuk;
  final double wishlist;
  final double total;
  final DateTime month;
  final List<(String, double)> parts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final looks = ref.watch(glassLooksProvider);
    final left = masuk - total - wishlist;
    final over = left < 0;
    final whole = math.max(masuk, total + wishlist);
    final label = over ? 'Lewat dari uang masuk' : 'Belum dijatah';
    int flex(double v) =>
        whole <= 0 ? 0 : (math.max(0.0, v) / whole * 1000).round();
    final period = NyatetDateField.monthLabel(month);
    // Gelas nonaktif tidak tampil di daftar, tetapi jatahnya ikut dihitung.
    final hidden = total - parts.fold(0.0, (a, p) => a + p.$2);

    void open() => showNumberSourceSheet(
          context,
          NumberSourceData(
            title: label,
            periodLabel: period,
            value: left.abs(),
            formulaLines: [
              ('Masuk', masuk),
              for (final (name, v) in parts)
                if (v > 0) (name, -v),
              if (hidden > 0) ('Gelas nonaktif', -hidden),
              if (wishlist != 0) ('Wishlist', -wishlist),
            ],
            count: parts.where((p) => p.$2 > 0).length,
            unit: 'gelas dijatah',
            rangeLabel: period,
            topRows: const [],
          ),
        );

    return Semantics(
      button: true,
      label: '$label ${formatRupiah(left.abs())}, dijatah '
          '${formatRupiah(total)} dari uang masuk ${formatRupiah(masuk)}',
      excludeSemantics: true,
      onTap: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (over) ...[
                    const Icon(Icons.warning_rounded,
                        size: 20, color: TetesStyle.cream),
                    const SizedBox(width: 4),
                  ],
                  Text(label,
                      key: const Key('alokasi-label'),
                      style: TetesStyle.body(16, color: Colors.white)),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatRupiah(left.abs()),
                  key: const Key('alokasi-unallocated'),
                  style: TetesStyle.title(34,
                      color: over ? TetesStyle.cream : Colors.white),
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  key: const Key('alokasi-bar'),
                  height: 20,
                  color: Colors.white,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (name, v) in parts)
                        if (flex(v) > 0)
                          Expanded(
                            flex: flex(v),
                            child: Container(
                              key: Key('bar-$name'),
                              margin: const EdgeInsets.only(right: 2),
                              color: looks.glass(name).fill,
                            ),
                          ),
                      if (flex(wishlist) > 0)
                        Expanded(
                          flex: flex(wishlist),
                          child: Container(
                            key: const Key('bar-wishlist'),
                            margin: const EdgeInsets.only(right: 2),
                            color: TetesStyle.gold,
                          ),
                        ),
                      if (!over && flex(left) > 0)
                        Expanded(
                          key: const Key('bar-belum'),
                          flex: flex(left),
                          child: const SizedBox(),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                masuk <= 0
                    ? 'Rencana ${formatRupiah(total)}, uang belum masuk'
                    : 'Dijatah ${formatRupiah(total)} '
                        'dari ${formatRupiah(masuk)}',
                key: const Key('alokasi-dijatah'),
                style: TetesStyle.body(14, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Saran memakai rata-rata pemasukan: median 3 bulan penuh terakhir, disimpan
/// sebagai perkiraan. Tersembunyi bila belum ada bulan penuh atau sudah sama.
class _IncomeAverageCard extends ConsumerWidget {
  const _IncomeAverageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final average = ref.watch(incomeAverageProvider).value;
    final estimate = ref.watch(incomeEstimateProvider).value;
    if (average == null || average <= 0 || estimate == average) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const Key('alokasi-saran-pemasukan'),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
      decoration: BoxDecoration(
        color: TetesStyle.cream,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text('Rata-rata pemasukan ${formatRupiah(average)}',
                style: TetesStyle.body(15)),
          ),
          TextButton(
            key: const Key('alokasi-saran-pakai'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () async {
              final recorder = QuickRecorder.of(context);
              await ref
                  .read(familySettingsProvider)
                  .save(incomeEstimate: average);
              ref.invalidate(incomeEstimateProvider);
              recorder.hint(
                  'Perkiraan pemasukan ${formatRupiah(average)} disimpan');
            },
            child: Text('Pakai',
                style: TetesStyle.title(16, color: TetesStyle.ink)),
          ),
        ],
      ),
    );
  }
}

DateTime _previous(DateTime month) => DateTime(month.year, month.month - 1);

/// true = jatah bulan lalu tersalin.
Future<bool> _copyFromPrevious(
  BuildContext context,
  WidgetRef ref,
  DateTime month,
) async {
  final repo = ref.read(allocationRepositoryProvider);
  final recorder = QuickRecorder.of(context);
  final fromKey = ReportService.monthKey(_previous(month));
  final toKey = ReportService.monthKey(month);
  final from = NyatetDateField.monthLabel(_previous(month));
  final source = await repo.allocationsFor(fromKey);
  if (source.isEmpty) {
    recorder.warn('Belum ada jatah di $from');
    return false;
  }
  final current = await repo.allocationsFor(toKey);
  if (current.isNotEmpty) {
    if (!context.mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Timpa jatah ${NyatetDateField.monthLabel(month)}?',
            style: TetesStyle.title(21)),
        content: Text('Gelas yang punya jatah di $from akan diganti.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Timpa'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
  }
  try {
    final result = await repo.copyAllocations(
      policy: ref.read(accessPolicyProvider),
      fromMonthKey: fromKey,
      toMonthKey: toKey,
    );
    ref.refreshMoneyProviders();
    recorder.hint('${result.copied} gelas disalin dari $from');
    return true;
  } on AllocationRuleViolation catch (e) {
    recorder.warn('Belum disalin: ${e.message}');
    return false;
  }
}

/// Satu gelas: airnya = sisa jatah. Ketuk nama = asal terpakainya.
class _GlassRow extends ConsumerWidget {
  const _GlassRow({required this.line, required this.onChanged});

  final AllocationLine line;

  /// null = hanya melihat.
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = NyatetTokens.of(context);
    final category = line.category;
    final limit = line.allocation ?? 0;
    final look = ref.watch(glassLooksProvider).glass(category.name);
    final left = limit - line.spent;
    final level = limit <= 0 ? 0.0 : (left / limit).clamp(0.0, 1.0);
    final color = line.over
        ? t.redText
        : line.showTag
            ? t.amberText
            : TetesStyle.grey;
    final info = [
      'Terpakai ${limitAmount(line.spent)}',
      if (line.over && left < 0) 'lewat ${limitAmount(-left)}',
    ].join(', ');
    final change = onChanged;

    final about = InkWell(
      key: Key('alokasi-row-${category.id}'),
      onTap: () => _showSource(context, ref),
      borderRadius: BorderRadius.circular(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            ExcludeSemantics(
              child: VesselIcon.look(
                look,
                size: 42,
                level: level,
                face: line.showTag
                    ? VesselFace.cemas
                    : limit <= 0
                        ? VesselFace.tidur
                        : VesselFace.biasa,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(category.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TetesStyle.body(16, heavy: true)),
                  Text(
                    info,
                    key: Key('alokasi-terpakai-${category.id}'),
                    style: TetesStyle.body(14, color: color),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final amount = change == null
        ? Text(line.allocation == null ? 'Belum ada' : limitAmount(limit),
            style: TetesStyle.title(18))
        : AmountStepper(
            name: category.name,
            text: limitAmount(limit),
            color: look.soft,
            onMinus: limit <= 0
                ? null
                : () => change(AmountStepper.next(limit, up: false)),
            onPlus: () => change(AmountStepper.next(limit, up: true)),
            onType: () async {
              final v = await askAmount(context,
                  title: 'Jatah ${category.name}', initial: limit);
              if (v != null) change(v);
            },
          );
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.15;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: TetesStyle.line, width: 2)),
      ),
      child: large && change != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [about, amount],
            )
          : Row(
              children: [
                Expanded(child: about),
                const SizedBox(width: 6),
                amount,
              ],
            ),
    );
  }

  Future<void> _showSource(BuildContext context, WidgetRef ref) async {
    final month = DateTime.parse('${ref.read(selectedMonthProvider)}-01');
    final name = line.category.name;
    final rows = await ref.read(reportServiceProvider).listBasket(
          ref.read(accessPolicyProvider),
          month,
          Basket.terpakai,
          categoryId: line.category.id,
        );
    if (!context.mounted) return;
    final end = DateTime(month.year, month.month + 1, 0);
    final period = NyatetDateField.monthLabel(month);
    await showNumberSourceSheet(
      context,
      NumberSourceData(
        title: 'Terpakai $name',
        periodLabel: period,
        value: line.spent,
        formulaLines: [
          ('Jumlah yang keluar dari $name', line.spent),
          if (line.allocation case final limit?) ('Jatah', limit),
        ],
        count: rows.length,
        rangeLabel: '1–${end.day} $period',
        topRows: [
          for (final t in rows.take(5))
            (t.merchant ?? t.note ?? name, t.amount),
        ],
        onOpenTransactions: () => openTransactionsWithFilter(
          ref,
          type: TransactionType.outFlow,
          categoryId: line.category.id,
        ),
      ),
    );
  }
}
