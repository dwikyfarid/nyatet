// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/period_report.dart';
import '../../domain/report_service.dart';
import '../../domain/transaction_filters.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/day_grouped_list.dart';
import '../v2/period_labels.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';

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

/// L17 — Level drill gaya Tetes: jejak periode dan ringkasan di kepala,
/// `Filter · N`, lalu daftar per hari.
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
      tetesRoute<void>(
        context,
        LevelDrillScreen(
          args: _args.copyWith(view: c.view, anchor: c.anchor),
        ),
      ),
    );
  }

  Future<void> _openFilter(
      BuildContext context, List<Transaction> periodRows) async {
    final next = await showModalBottomSheet<LevelDrillArgs>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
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
    return TetesPage(
      body: Builder(
        builder: (context) => rows.when(
          loading: () => Column(
            children: [
              _header(context, null),
              const Padding(
                padding: EdgeInsets.all(16),
                child: NyatetSkeletonCard(height: 240),
              ),
            ],
          ),
          error: (e, _) => Column(
            children: [
              _header(context, null),
              Padding(
                padding: const EdgeInsets.all(16),
                child: NyatetErrorSection(
                  message: 'Transaksi gagal dimuat',
                  onRetry: () => ref.invalidate(periodRowsProvider),
                ),
              ),
            ],
          ),
          data: (all) => _content(context, all, categories, names),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, List<Transaction>? list) {
    final crumbs = periodCrumbs(_args.view, _args.anchor);
    return SkyHeader(
      mascot: false,
      title: SkyHeader.heading(_args.title),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            key: const Key('level-breadcrumb'),
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (i, c) in crumbs.indexed) ...[
                if (i > 0)
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: TetesStyle.onSky),
                if (i == crumbs.length - 1)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                    child: Text(
                      c.label,
                      style: TetesStyle.title(16, color: Colors.white),
                    ),
                  )
                else
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size(44, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    onPressed: () => _goUp(c),
                    child: Text(c.label),
                  ),
              ],
            ],
          ),
          if (list != null)
            Text(
              _summary(list),
              key: const Key('level-summary'),
              style: TetesStyle.body(15, color: Colors.white),
            ),
        ],
      ),
    );
  }

  /// `12 transaksi, masuk Rp 5.000, keluar Rp 9.000`; yang nol dilewati.
  static String _summary(List<Transaction> list) {
    final sum = ReportService.summarize(list);
    return [
      '${list.length} transaksi',
      for (final (label, v) in [
        ('masuk', sum.masuk),
        ('keluar', sum.terpakai),
        ('ditimba', sum.disisihkan),
      ])
        if (v > 0) '$label ${formatRupiah(v)}',
    ].join(', ');
  }

  Widget _content(
    BuildContext context,
    List<Transaction> all,
    Map<String, Category> categories,
    Map<String, String> names,
  ) {
    final list = _args.apply(all);
    final active = _args.filterCount;
    final summaryParts = [
      if (_args.memberEmail case final email?) memberLabel(names, email),
      if (_args.categoryId case final id?)
        id.isEmpty ? 'Tanpa gelas' : categories[id]?.name ?? 'Gelas',
      if (_args.basket case final b?) b.label,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, list),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Row(
            children: [
              TetesChip(
                key: const Key('level-filter'),
                label: active == 0 ? 'Filter' : 'Filter · $active',
                selected: active > 0,
                onTap: () => _openFilter(context, all),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  summaryParts.join(', '),
                  key: const Key('level-filter-summary'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TetesStyle.body(14, color: TetesStyle.grey),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? NyatetEmptyState(
                  title: 'Tidak ada transaksi di '
                      '${periodTitle(_args.view, _args.anchor)}',
                  actionLabel: active > 0 ? 'Hapus filter' : null,
                  action: active > 0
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
    final names = ref.watch(memberNamesProvider).value ?? const {};
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final active = _draft.filterCount;

    Widget choice(String label, bool selected, LevelDrillArgs Function() next,
            {GlassLook? vessel}) =>
        TetesChip(
          label: label,
          vessel: vessel,
          selected: selected,
          onTap: () => setState(() => _draft = next()),
        );

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Filter', style: TetesStyle.title(24)),
                      ),
                      IconButton(
                        tooltip: 'Tutup panel filter',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  TetesChoices('Urutan', [
                    for (final s in TxSort.values)
                      choice(s.label, _draft.sort == s,
                          () => _draft.copyWith(sort: s)),
                  ]),
                  TetesChoices('Jenis', [
                    choice('Semua', _draft.basket == null,
                        () => _draft.copyWith(basket: () => null)),
                    for (final b in const [
                      Basket.masuk,
                      Basket.terpakai,
                      Basket.disisihkan,
                    ])
                      choice(b.label, _draft.basket == b,
                          () => _draft.copyWith(basket: () => b)),
                  ]),
                  TetesChoices('Gelas', [
                    choice('Semua', _draft.categoryId == null,
                        () => _draft.copyWith(categoryId: () => null)),
                    if (_draft.categoryId == '')
                      choice('Tanpa gelas', true, () => _draft),
                    for (final c in categories)
                      choice(c.name, _draft.categoryId == c.id,
                          () => _draft.copyWith(categoryId: () => c.id),
                          vessel: ref
                              .watch(glassLooksProvider)
                              .txn(c.type, c.name)),
                  ]),
                  TetesChoices('Siapa', [
                    choice('Semua', _draft.memberEmail == null,
                        () => _draft.copyWith(memberEmail: () => null)),
                    for (final e in widget.memberChoices)
                      choice(memberLabel(names, e), _draft.memberEmail == e,
                          () => _draft.copyWith(memberEmail: () => e)),
                  ]),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: FilledButton(
                    style: tetesPill(kTetesSoft, SkyColors.of(context).deep),
                    onPressed: active == 0
                        ? null
                        : () => setState(() => _draft = _draft.copyWith(
                              basket: () => null,
                              categoryId: () => null,
                              memberEmail: () => null,
                            )),
                    child: const Text('Reset'),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: tetesPill(TetesStyle.gold, TetesStyle.ink),
                    onPressed: () => Navigator.of(context).pop(_draft),
                    child: const Text('Terapkan'),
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
