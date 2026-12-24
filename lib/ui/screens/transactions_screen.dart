// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;

import '../../data/database/app_database.dart';
import '../../domain/report_service.dart';
import '../../domain/transaction_filters.dart';
import '../format.dart';
import '../onboarding/record_gate.dart';
import '../providers.dart';
import '../v2/date_field.dart';
import '../v2/day_grouped_list.dart';
import '../v2/number_source_sheet.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../widgets/quick_record.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';
import 'global_search_screen.dart';
import 'quick_add_screen.dart';
import 'tuang_list.dart';

export '../v2/day_grouped_list.dart' show dayHeaderLabel, dayNet;

/// L3/U5 — Daftar transaksi gaya Tetes: angka bulan terpilih di kepala,
/// tab jenis lengket, lalu daftar per hari dengan header lengket.
/// Filter dan posisi gulir dipertahankan (F15/D-16).
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  late final ScrollController _controller;
  late final TextEditingController _search;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(searchQueryProvider));
    _searching = _search.text.isNotEmpty;
    _controller = ScrollController(
      initialScrollOffset: ref.read(txScrollOffsetProvider),
    )..addListener(() {
        if (_controller.hasClients) {
          ref.read(txScrollOffsetProvider.notifier).state = _controller.offset;
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _search.clear();
    ref.read(searchQueryProvider.notifier).state = '';
    setState(() => _searching = false);
  }

  void _openFilterPanel(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const _FilterPanel(),
      );

  void _searchEverywhere(BuildContext context, String query) {
    ref.read(globalQueryProvider.notifier).state = query;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const GlobalSearchScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showTuang = ref.watch(allocationVisibleProvider);
    final tuang = ref.watch(txTuangTabProvider) && showTuang;
    final type = ref.watch(txTypeFilterProvider);
    final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');

    return TetesPage(
      body: Builder(
        builder: (context) => CustomScrollView(
          controller: _controller,
          slivers: [
            SliverToBoxAdapter(child: _header(context, month, tuang: tuang)),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabsHeader(
                TetesSegments<String?>(
                  keyPrefix: 'tx-tab',
                  items: [
                    (null, 'Semua'),
                    (TransactionType.outFlow, 'Keluar'),
                    (TransactionType.inFlow, 'Masuk'),
                    if (showTuang) (_tuangTab, 'Tuang'),
                  ],
                  value: tuang ? _tuangTab : type,
                  onChanged: (v) {
                    ref.read(txTuangTabProvider.notifier).state =
                        v == _tuangTab;
                    if (v != _tuangTab) {
                      ref.read(txTypeFilterProvider.notifier).state = v;
                    }
                  },
                ),
              ),
            ),
            if (tuang) const TuangList() else ..._list(context, month),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  static const String _tuangTab = 'tuang';

  Widget _header(BuildContext context, DateTime month, {required bool tuang}) {
    final query = ref.watch(searchQueryProvider);
    final type = ref.watch(txTypeFilterProvider);
    final rows = ref.watch(filteredTransactionsProvider).value;
    final searching = _searching && !tuang;
    // Keluar/Masuk sudah terlihat di tab, jadi tidak dihitung sebagai filter.
    final active = _hiddenFilterCount(ref);
    return SkyHeader(
      mood: !tuang && rows != null && rows.isEmpty
          ? TetesMood.tidur
          : TetesMood.senang,
      awake: ref.watch(homeTabProvider) == 1,
      title: searching
          ? Semantics(
              label: 'Cari transaksi',
              textField: true,
              child: TextField(
                key: const Key('tx-search'),
                controller: _search,
                autofocus: query.isEmpty,
                textInputAction: TextInputAction.search,
                style: TetesStyle.body(16, color: TetesStyle.ink),
                decoration: tetesInput('Cari').copyWith(
                  fillColor: Colors.white,
                  isDense: true,
                ),
                onChanged: (v) =>
                    ref.read(searchQueryProvider.notifier).state = v,
              ),
            )
          : Text('Transaksi', style: TetesStyle.title(24, color: Colors.white)),
      actions: [
        if (searching)
          IconButton(
            tooltip: 'Tutup pencarian',
            color: Colors.white,
            onPressed: _clearSearch,
            icon: const Icon(Icons.close_rounded),
          )
        else if (!tuang)
          IconButton(
            tooltip: 'Cari transaksi',
            color: Colors.white,
            onPressed: () => setState(() => _searching = true),
            icon: const Icon(Icons.search_rounded),
          ),
        if (!tuang)
          IconButton(
            key: const Key('tx-filter'),
            tooltip: active == 0 ? 'Filter' : 'Filter, $active aktif',
            color: Colors.white,
            onPressed: () => _openFilterPanel(context),
            icon: Badge(
              isLabelVisible: active > 0,
              backgroundColor: TetesStyle.gold,
              textColor: TetesStyle.ink,
              label: Text('$active'),
              child: const Icon(Icons.filter_list_rounded),
            ),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NyatetDateField(
            label: 'Bulan',
            value: month,
            monthOnly: true,
            onPicked: (picked) => ref
                .read(selectedMonthProvider.notifier)
                .state = ReportService.monthKey(picked),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      '${tuang ? 'Dituang' : labelTipe(_summed(type))}, '
                      '${NyatetDateField.monthLabel(month)}',
                      key: const Key('tx-bulan'),
                      style: TetesStyle.body(15, color: Colors.white),
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down_rounded,
                      color: Colors.white),
                ],
              ),
            ),
          ),
          if (tuang)
            const TuangTotal()
          else if (rows != null)
            _Total(
              rows: rows,
              type: _summed(type),
              month: month,
              filters: _filterSummary(ref),
            ),
        ],
      ),
    );
  }

  /// Tab Semua menampilkan uang keluar; masuknya ada di tab Masuk.
  static String _summed(String? type) => type ?? TransactionType.outFlow;

  List<Widget> _list(BuildContext context, DateTime month) {
    final txs = ref.watch(filteredTransactionsProvider);
    final query = ref.watch(searchQueryProvider).trim();
    return txs.when(
      // Setinggi posisi gulir tersimpan, supaya posisi itu tidak terpotong
      // sebelum daftarnya datang.
      loading: () => [
        SliverToBoxAdapter(
          child: SizedBox(
            height: _controller.initialScrollOffset +
                MediaQuery.sizeOf(context).height,
            child: const Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: NyatetSkeletonCard(height: 240),
              ),
            ),
          ),
        ),
      ],
      error: (e, _) => [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: NyatetErrorSection(
              message: 'Transaksi gagal dimuat',
              onRetry: () => ref.invalidate(visibleTransactionsProvider),
            ),
          ),
        ),
      ],
      data: (list) => list.isEmpty
          ? [
              SliverToBoxAdapter(
                child: _EmptyList(
                  month: month,
                  hasFilter: ref.watch(txTypeFilterProvider) != null ||
                      _hiddenFilterCount(ref) > 0,
                  query: query,
                  onReset: () => _resetFilters(ref),
                  onSearchAll: () => _searchEverywhere(context, query),
                ),
              ),
            ]
          : dayGroupedSlivers(
              rows: list,
              grouped: ref.watch(txSortProvider) == TxSort.dateDesc,
              categories: ref.watch(_categoryMapProvider),
              names: ref.watch(memberNamesProvider).value ?? const {},
              now: ref.watch(nowProvider)(),
            ),
    );
  }
}

final _categoryMapProvider = Provider<Map<String, Category>>((ref) => {
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        c.id: c,
    });

void _resetFilters(WidgetRef ref) {
  ref.read(txTypeFilterProvider.notifier).state = null;
  ref.read(txSourceFilterProvider.notifier).state = null;
  ref.read(txCategoryFilterProvider.notifier).state = null;
  ref.read(txMemberFilterProvider.notifier).state = null;
}

/// Jenis yang tidak punya tab sendiri (Pindah) tetap dihitung filter.
String? _hiddenType(WidgetRef ref) {
  final type = ref.watch(txTypeFilterProvider);
  return type == TransactionType.outFlow || type == TransactionType.inFlow
      ? null
      : type;
}

int _hiddenFilterCount(WidgetRef ref) => activeTransactionFilterCount(
      type: _hiddenType(ref),
      source: ref.watch(txSourceFilterProvider),
      categoryId: ref.watch(txCategoryFilterProvider),
      memberEmail: ref.watch(txMemberFilterProvider),
    );

/// D-64c/D-70 #9: satu baris ringkasan filter; kosong bila tidak ada.
String _filterSummary(WidgetRef ref) {
  final category = ref.watch(txCategoryFilterProvider);
  final member = ref.watch(txMemberFilterProvider);
  final source = ref.watch(txSourceFilterProvider);
  return [
    if (_hiddenType(ref) case final type?) labelTipe(type),
    if (category != null)
      ref.watch(_categoryMapProvider)[category]?.name ?? 'Kategori',
    if (member != null)
      memberLabel(ref.watch(memberNamesProvider).value ?? const {}, member),
    if (source != null) sourceLabel(source),
  ].join(', ');
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  const _TabsHeader(this.tabs);

  final Widget tabs;

  @override
  double get minExtent => TetesSegments.height + 16;
  @override
  double get maxExtent => minExtent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: tabs,
        ),
      );

  @override
  bool shouldRebuild(_TabsHeader old) => true;
}

/// Total di kepala layar; ketuk = asal angkanya per gelas.
class _Total extends ConsumerWidget {
  const _Total({
    required this.rows,
    required this.type,
    required this.month,
    required this.filters,
  });

  final List<Transaction> rows;
  final String type;
  final DateTime month;
  final String filters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counted = [
      for (final t in rows)
        if (t.type == type) t,
    ];
    final total = counted.fold(0.0, (a, t) => a + t.amount);
    return InkWell(
      key: const Key('tx-result-summary'),
      onTap: counted.isEmpty
          ? null
          : () => _openSource(context, ref, counted, total),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatRupiah(total),
              style: TetesStyle.title(34, color: Colors.white, height: 1.15),
            ),
          ),
          Text(
            '${counted.length} transaksi',
            style: TetesStyle.body(14, color: TetesStyle.onSky),
          ),
          if (filters.isNotEmpty)
            Text(
              filters,
              key: const Key('tx-filter-summary'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TetesStyle.body(14, color: TetesStyle.onSky),
            ),
        ],
      ),
    );
  }

  void _openSource(
    BuildContext context,
    WidgetRef ref,
    List<Transaction> counted,
    double total,
  ) {
    final categories = ref.read(_categoryMapProvider);
    final byGlass = <String, double>{};
    for (final t in counted) {
      final name = categories[t.categoryId]?.name ??
          (type == TransactionType.outFlow ? 'Tanpa gelas' : labelTipe(type));
      byGlass[name] = (byGlass[name] ?? 0) + t.amount;
    }
    final lines = byGlass.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = [...counted]..sort((a, b) => b.amount.compareTo(a.amount));
    showNumberSourceSheet(
      context,
      NumberSourceData(
        title: labelTipe(type),
        periodLabel: NyatetDateField.monthLabel(month),
        value: total,
        formulaLines: [for (final e in lines) (e.key, e.value)],
        count: counted.length,
        rangeLabel: _monthRange(month),
        topRows: [
          for (final t in top.take(5))
            (t.merchant ?? t.note ?? labelTipe(t.type), t.amount),
        ],
      ),
    );
  }
}

String _monthRange(DateTime m) {
  final end = DateTime(m.year, m.month + 1, 0);
  return '1 – ${end.day} ${NyatetDateField.monthLabel(m)}';
}

class _EmptyList extends StatelessWidget {
  const _EmptyList({
    required this.month,
    required this.hasFilter,
    required this.query,
    required this.onReset,
    required this.onSearchAll,
  });

  final DateTime month;
  final bool hasFilter;
  final String query;
  final VoidCallback onReset;
  final VoidCallback onSearchAll;

  @override
  Widget build(BuildContext context) {
    final period = NyatetDateField.monthLabel(month);
    final (title, detail, label, action) = query.isNotEmpty
        ? ('Tidak ketemu', '"$query" di $period', 'Cari di semua', onSearchAll)
        : hasFilter
            ? (
                'Tidak ada yang cocok',
                'Dengan filter ini di $period',
                'Hapus filter',
                onReset
              )
            : (
                'Tetes masih tidur',
                'Belum ada yang dicatat di $period.',
                'Bangunkan, catat satu',
                () => openQuickAdd(context)
              );
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 32, 32, 24),
      child: Column(
        children: [
          Text(title, textAlign: TextAlign.center, style: TetesStyle.title(27)),
          const SizedBox(height: 6),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: TetesStyle.body(16, color: TetesStyle.grey),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: action, child: Text(label)),
          ),
        ],
      ),
    );
  }
}

/// Panel filter L15: semua pilihan langsung berlaku; tombol bawah menutup.
class _FilterPanel extends ConsumerWidget {
  const _FilterPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = ref.watch(txTypeFilterProvider);
    final source = ref.watch(txSourceFilterProvider);
    final category = ref.watch(txCategoryFilterProvider);
    final member = ref.watch(txMemberFilterProvider);
    final sort = ref.watch(txSortProvider);
    final names = ref.watch(memberNamesProvider).value ?? const {};
    final hits = ref.watch(filteredTransactionsProvider).value?.length;
    final active = type != null || _hiddenFilterCount(ref) > 0;
    final categories = [
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        // Gelas pengeluaran; sumber uang masuk hanya saat memilih Masuk.
        if (c.id == category ||
            c.type ==
                (type == TransactionType.inFlow
                    ? TransactionType.inFlow
                    : TransactionType.outFlow))
          c,
    ];

    /// Pilihan yang diketuk lagi dilepas.
    Widget group<T>(
      String title,
      StateProvider<T?> provider,
      T? value,
      List<(T, String, Vessel?)> items,
    ) =>
        _Group(title, [
          for (final (item, label, vessel) in items)
            TetesChip(
              label: label,
              vessel: vessel,
              selected: item == value,
              onTap: () => ref.read(provider.notifier).state =
                  item == value ? null : item,
            ),
        ]);

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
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
                  group('Jenis', txTypeFilterProvider, type, const [
                    (TransactionType.outFlow, 'Keluar', null),
                    (TransactionType.inFlow, 'Masuk', null),
                    (TransactionType.transfer, 'Pindah', null),
                  ]),
                  group('Gelas', txCategoryFilterProvider, category, [
                    for (final c in categories)
                      (c.id, c.name, Vessel.forTxn(c.type, c.name)),
                  ]),
                  group('Siapa', txMemberFilterProvider, member, [
                    for (final email
                        in ref.watch(txMemberChoicesProvider).value ??
                            const <String>[])
                      (email, memberLabel(names, email), null),
                  ]),
                  group('Sumber', txSourceFilterProvider, source, [
                    for (final s in const [
                      TransactionSource.notif,
                      TransactionSource.ocr,
                      TransactionSource.manual,
                    ])
                      (s, sourceLabel(s), null),
                  ]),
                  _Group('Urutan', [
                    for (final s in TxSort.values)
                      TetesChip(
                        label: s.label,
                        selected: sort == s,
                        onTap: () =>
                            ref.read(txSortProvider.notifier).state = s,
                      ),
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
                    onPressed: active ? () => _resetFilters(ref) : null,
                    child: const Text('Reset'),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    key: const Key('filter-lihat'),
                    style: tetesPill(TetesStyle.gold, TetesStyle.ink),
                    onPressed: () => Navigator.of(context).pop(),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        hits == null ? 'Lihat' : 'Lihat $hits transaksi',
                      ),
                    ),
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

class _Group extends StatelessWidget {
  const _Group(this.title, this.chips);

  final String title;
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) => chips.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TetesStyle.title(17)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: chips),
            ],
          ),
        );
}

Future<void> openQuickAdd(BuildContext context, {String? categoryId}) async {
  // Jalur tol: langkah yang terlewat dituntun dulu, lalu Catat terbuka.
  if (!await ensureReadyToRecord(context)) return;
  if (!context.mounted) return;
  final entry = await Navigator.of(context).push<SavedEntry>(
    tetesRoute(context, QuickAddScreen(initialCategoryId: categoryId)),
  );
  if (entry != null && context.mounted) {
    QuickRecorder.of(context).saved(entry);
  }
}
