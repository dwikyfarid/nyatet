// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/period_report.dart';
import '../../domain/report_service.dart';
import '../../domain/transaction_filters.dart';
import '../providers.dart';
import '../v2/balance_chart.dart' show plainNumber;
import '../v2/day_grouped_list.dart';
import '../v2/period_labels.dart';
import '../v2/state_views.dart';

/// Periode + filter Level drill sebagai satu nilai tetap (U8). Dashboard
/// membuatnya dari tile/baris grup; breadcrumb dan `Filter · N` membuat
/// salinan baru, bukan mengubah state global.
@immutable
class LevelDrillArgs {
  const LevelDrillArgs({
    required this.view,
    required this.anchor,
    required this.title,
    this.basket,
    this.categoryId,
    this.memberEmail,
    this.sort = TxSort.dateDesc,
  });

  final PeriodView view;
  final DateTime anchor;

  /// Judul AppBar = grup (`Bapak`, `Terpakai`, `Makan`).
  final String title;

  /// Null = tiga keranjang (Masuk + Terpakai + Disisihkan). Transfer tidak
  /// pernah ikut, sama seperti hitungan Dashboard.
  final Basket? basket;

  /// `''` = grup `Tanpa kategori`.
  final String? categoryId;
  final String? memberEmail;
  final TxSort sort;

  ({DateTime start, DateTime end}) get range =>
      PeriodReport.range(view, anchor);

  int get filterCount =>
      (basket != null ? 1 : 0) +
      (categoryId != null ? 1 : 0) +
      (memberEmail != null ? 1 : 0);

  LevelDrillArgs copyWith({
    PeriodView? view,
    DateTime? anchor,
    Basket? Function()? basket,
    String? Function()? categoryId,
    String? Function()? memberEmail,
    TxSort? sort,
  }) =>
      LevelDrillArgs(
        view: view ?? this.view,
        anchor: anchor ?? this.anchor,
        title: title,
        basket: basket != null ? basket() : this.basket,
        categoryId: categoryId != null ? categoryId() : this.categoryId,
        memberEmail: memberEmail != null ? memberEmail() : this.memberEmail,
        sort: sort ?? this.sort,
      );

  /// Saring + urutkan baris periode menurut filter ini.
  List<Transaction> apply(List<Transaction> rows) {
    final kept = rows.where((t) {
      final b = basketOf(t.type);
      if (b == null) return false;
      if (basket != null && b != basket) return false;
      if (categoryId != null && (t.categoryId ?? '') != categoryId) {
        return false;
      }
      if (memberEmail != null && t.memberEmail != memberEmail) return false;
      return true;
    }).toList();
    return applyTransactionFilters(kept, sort: sort);
  }

  @override
  bool operator ==(Object other) =>
      other is LevelDrillArgs &&
      other.view == view &&
      other.range.start == range.start &&
      other.title == title &&
      other.basket == basket &&
      other.categoryId == categoryId &&
      other.memberEmail == memberEmail &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(
      view, range.start, title, basket, categoryId, memberEmail, sort);
}

/// L17 — Level drill: breadcrumb `2026 › Nov › Mgg 4 · 23–29 Nov`, ringkasan
/// `N transaksi · ▲ · ▼ · ◆`, `Filter · N` + urut, daftar per hari.
class LevelDrillScreen extends ConsumerStatefulWidget {
  const LevelDrillScreen({super.key, required this.args});

  final LevelDrillArgs args;

  @override
  ConsumerState<LevelDrillScreen> createState() => _LevelDrillScreenState();
}

class _LevelDrillScreenState extends ConsumerState<LevelDrillScreen> {
  late LevelDrillArgs _args = widget.args;
  late ScrollController _controller = _makeController();

  /// Pengendali baru per level+filter: offset tersimpan level itu dipakai
  /// sebagai `initialScrollOffset` (daftar diberi key per args, jadi posisi
  /// lama tidak disalin ke level lain).
  ScrollController _makeController() {
    final key = _args;
    final offsets = ref.read(levelDrillScrollProvider);
    final c = ScrollController(initialScrollOffset: offsets[key] ?? 0);
    c.addListener(() {
      if (c.hasClients) offsets[key] = c.offset;
    });
    return c;
  }

  void _setArgs(LevelDrillArgs next) {
    final old = _controller;
    setState(() {
      _args = next;
      _controller = _makeController();
    });
    // Dilepas setelah daftar lama dibongkar dari pohon.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Naik level: filter dibawa, posisi gulir level itu dipulihkan.
  void _goUp(Crumb c) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LevelDrillScreen(
          args: _args.copyWith(view: c.view, anchor: c.anchor),
        ),
      ),
    );
  }

  Future<void> _openFilter(List<Transaction> periodRows) async {
    final next = await showModalBottomSheet<LevelDrillArgs>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _LevelFilterSheet(
        args: _args,
        memberChoices: (periodRows.map((t) => t.memberEmail).toSet().toList()
          ..sort()),
      ),
    );
    if (next != null && mounted) _setArgs(next);
  }

  @override
  Widget build(BuildContext context) {
    final r = _args.range;
    final rows = ref.watch(periodRowsProvider((start: r.start, end: r.end)));
    final categories = ref.watch(categoriesProvider).maybeWhen(
          data: (list) => {for (final c in list) c.id: c},
          orElse: () => const <String, Category>{},
        );
    final names = ref.watch(memberNamesProvider).maybeWhen(
          data: (m) => m,
          orElse: () => const <String, String>{},
        );
    final crumbs = periodCrumbs(_args.view, _args.anchor);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(_args.title)),
      body: rows.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: NyatetSkeletonCard(height: 240),
        ),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: NyatetErrorSection(
            message: 'Transaksi gagal dimuat',
            onRetry: () => ref.invalidate(periodRowsProvider),
          ),
        ),
        data: (all) {
          final list = _args.apply(all);
          final sum = ReportService.summarize(list);
          final summaryParts = [
            if (_args.memberEmail != null)
              'Anggota: ${memberLabel(names, _args.memberEmail!)}',
            if (_args.categoryId != null)
              'Kategori: ${_args.categoryId!.isEmpty ? 'Tanpa kategori' : categories[_args.categoryId]?.name ?? 'Kategori'}',
            if (_args.basket != null) _args.basket!.label,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Wrap(
                  key: const Key('level-breadcrumb'),
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (var i = 0; i < crumbs.length; i++) ...[
                      if (i > 0)
                        ExcludeSemantics(
                          child: Text('›', style: theme.textTheme.bodyMedium),
                        ),
                      i == crumbs.length - 1
                          ? Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 14),
                              child: Text(
                                crumbs[i].label,
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            )
                          : TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              onPressed: () => _goUp(crumbs[i]),
                              child: Text(crumbs[i].label),
                            ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '${list.length} transaksi · ▲ ${plainNumber(sum.masuk)} · '
                  '▼ ${plainNumber(sum.terpakai)} · '
                  '◆ ${plainNumber(sum.disisihkan)}',
                  key: const Key('level-summary'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Row(
                  children: [
                    Semantics(
                      label: 'Filter, ${_args.filterCount} aktif',
                      button: true,
                      excludeSemantics: true,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          backgroundColor: _args.filterCount == 0
                              ? null
                              : theme.colorScheme.primaryContainer,
                        ),
                        onPressed: () => _openFilter(all),
                        child: Text(_args.filterCount == 0
                            ? 'Filter'
                            : 'Filter · ${_args.filterCount}'),
                      ),
                    ),
                    const Spacer(),
                    PopupMenuButton<TxSort>(
                      tooltip: 'Urutkan',
                      initialValue: _args.sort,
                      onSelected: (s) => _setArgs(_args.copyWith(sort: s)),
                      itemBuilder: (_) => [
                        for (final s in TxSort.values)
                          PopupMenuItem(value: s, child: Text(s.label)),
                      ],
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Center(
                          widthFactor: 1,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text('${_args.sort.label} ▾'),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (summaryParts.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Text(
                    summaryParts.join(' · '),
                    key: const Key('level-filter-summary'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              const Divider(height: 1),
              Expanded(
                child: list.isEmpty
                    ? NyatetEmptyState(
                        title: 'Tidak ada transaksi di '
                            '${periodTitle(_args.view, _args.anchor)}',
                        actionLabel:
                            _args.filterCount > 0 ? 'Hapus filter' : null,
                        action: _args.filterCount > 0
                            ? () => _setArgs(_args.copyWith(
                                  basket: () => null,
                                  categoryId: () => null,
                                  memberEmail: () => null,
                                ))
                            : null,
                      )
                    : DayGroupedList(
                        key: ValueKey(_args),
                        controller: _controller,
                        rows: list,
                        grouped: _args.sort == TxSort.dateDesc,
                        categories: categories,
                        names: names,
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Satu sheet filter (pola `Filter · N` U5): jenis, kategori, anggota.
class _LevelFilterSheet extends ConsumerStatefulWidget {
  const _LevelFilterSheet({required this.args, required this.memberChoices});

  final LevelDrillArgs args;
  final List<String> memberChoices;

  @override
  ConsumerState<_LevelFilterSheet> createState() => _LevelFilterSheetState();
}

class _LevelFilterSheetState extends ConsumerState<_LevelFilterSheet> {
  late LevelDrillArgs _draft = widget.args;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = ref.watch(memberNamesProvider).maybeWhen(
          data: (m) => m,
          orElse: () => const <String, String>{},
        );
    final categories = ref.watch(categoriesProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <Category>[],
        );
    final active = _draft.filterCount;

    Widget choice(String label, bool selected, VoidCallback onTap) =>
        ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => setState(onTap),
        );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    active == 0 ? 'Filter' : 'Filter · $active',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup panel filter',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text('Jenis', style: theme.textTheme.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                choice('Semua', _draft.basket == null,
                    () => _draft = _draft.copyWith(basket: () => null)),
                for (final b in const [
                  Basket.masuk,
                  Basket.terpakai,
                  Basket.disisihkan,
                ])
                  choice(b.label, _draft.basket == b,
                      () => _draft = _draft.copyWith(basket: () => b)),
              ],
            ),
            const SizedBox(height: 8),
            Text('Kategori', style: theme.textTheme.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                choice('Semua', _draft.categoryId == null,
                    () => _draft = _draft.copyWith(categoryId: () => null)),
                if (_draft.categoryId == '')
                  choice('Tanpa kategori', true, () {}),
                for (final c in categories)
                  choice(c.name, _draft.categoryId == c.id,
                      () => _draft = _draft.copyWith(categoryId: () => c.id)),
              ],
            ),
            const SizedBox(height: 8),
            Text('Anggota', style: theme.textTheme.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                choice('Semua', _draft.memberEmail == null,
                    () => _draft = _draft.copyWith(memberEmail: () => null)),
                for (final e in widget.memberChoices)
                  choice(memberLabel(names, e), _draft.memberEmail == e,
                      () => _draft = _draft.copyWith(memberEmail: () => e)),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: active == 0
                        ? null
                        : () => setState(() => _draft = _draft.copyWith(
                              basket: () => null,
                              categoryId: () => null,
                              memberEmail: () => null,
                            )),
                    child: const Text('Reset semua'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_draft),
                    child: const Text('Terapkan filter'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
