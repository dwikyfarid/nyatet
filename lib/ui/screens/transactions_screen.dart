// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/transaction_filters.dart';
import '../format.dart';
import '../providers.dart';
import '../widgets/transaction_detail.dart';
import 'quick_add_screen.dart';
import '../../domain/report_service.dart';
import '../../domain/transaction_service.dart';
import '../v2/category_icon.dart';
import '../v2/date_field.dart';
import '../v2/number_source_sheet.dart';
import '../v2/state_views.dart';
import 'global_search_screen.dart';

/// L3/U5 — Daftar transaksi v2: chip bulan, ringkasan filter satu baris +
/// `Filter · N`, ringkasan ▲/▼, daftar per hari dengan header lengket.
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

  void _resetFilters() {
    ref.read(txTypeFilterProvider.notifier).state = null;
    ref.read(txSourceFilterProvider.notifier).state = null;
    ref.read(txCategoryFilterProvider.notifier).state = null;
    ref.read(txMemberFilterProvider.notifier).state = null;
  }

  void _clearSearch() {
    _search.clear();
    ref.read(searchQueryProvider.notifier).state = '';
    setState(() => _searching = false);
  }

  Future<void> _openFilterPanel(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _FilterPanel(),
    );
  }

  void _searchEverywhere(BuildContext context, String query) {
    ref.read(globalQueryProvider.notifier).state = query;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const GlobalSearchScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final txs = ref.watch(filteredTransactionsProvider);
    final typeFilter = ref.watch(txTypeFilterProvider);
    final sourceFilter = ref.watch(txSourceFilterProvider);
    final categoryFilter = ref.watch(txCategoryFilterProvider);
    final memberFilter = ref.watch(txMemberFilterProvider);
    final query = ref.watch(searchQueryProvider);
    final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');
    final categories = ref.watch(categoriesProvider).maybeWhen(
          data: (list) => {for (final c in list) c.id: c},
          orElse: () => const <String, Category>{},
        );
    final names = ref.watch(memberNamesProvider).maybeWhen(
          data: (m) => m,
          orElse: () => const <String, String>{},
        );
    final activeCount = activeTransactionFilterCount(
      type: typeFilter,
      source: sourceFilter,
      categoryId: categoryFilter,
      memberEmail: memberFilter,
    );

    // D-64c/D-70 #9: satu baris ringkasan filter, bukan deretan chip.
    final summaryParts = [
      if (typeFilter != null) labelTipe(typeFilter),
      if (categoryFilter != null)
        categories[categoryFilter]?.name ?? 'Kategori',
      if (memberFilter != null) memberLabel(names, memberFilter),
      if (sourceFilter != null) _sourceLabel(sourceFilter),
    ];
    final filterSummary =
        summaryParts.isEmpty ? 'Semua transaksi' : summaryParts.join(' · ');

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? Semantics(
                label: 'Cari transaksi',
                textField: true,
                child: TextField(
                  key: const Key('tx-search'),
                  controller: _search,
                  autofocus: query.isEmpty,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'Cari… pisahkan kata dengan koma',
                    border: InputBorder.none,
                  ),
                  onChanged: (v) =>
                      ref.read(searchQueryProvider.notifier).state = v,
                ),
              )
            : const Text('Transaksi'),
        actions: [
          if (_searching)
            IconButton(
              tooltip: 'Tutup pencarian',
              onPressed: _clearSearch,
              icon: const Icon(Icons.close),
            )
          else
            IconButton(
              tooltip: 'Cari transaksi',
              onPressed: () => setState(() => _searching = true),
              icon: const Icon(Icons.search),
            ),
          IconButton(
            tooltip: 'Catat transaksi',
            onPressed: () => openQuickAdd(context),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                Flexible(
                  child: NyatetDateField(
                    label: 'Bulan',
                    value: month,
                    monthOnly: true,
                    onPicked: (picked) => ref
                        .read(selectedMonthProvider.notifier)
                        .state = ReportService.monthKey(picked),
                  ),
                ),
                const Spacer(),
                Semantics(
                  label: 'Filter transaksi, $activeCount aktif',
                  button: true,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: activeCount == 0
                          ? null
                          : Theme.of(context).colorScheme.primaryContainer,
                    ),
                    onPressed: () => _openFilterPanel(context),
                    child: Text(
                      activeCount == 0 ? 'Filter' : 'Filter · $activeCount',
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (activeCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  filterSummary,
                  key: const Key('tx-filter-summary'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          if (query.trim().isNotEmpty)
            _SearchSummary(
              query: query,
              hits: txs.maybeWhen(data: (l) => l.length, orElse: () => null),
              onClear: _clearSearch,
            ),
          Expanded(
            child: txs.when(
              loading: () => const NyatetSkeletonCard(height: 240),
              error: (e, _) => NyatetErrorSection(
                message: 'Transaksi gagal dimuat',
                onRetry: () => ref.invalidate(visibleTransactionsProvider),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return _EmptyList(
                    month: month,
                    hasFilter: activeCount > 0,
                    query: query.trim(),
                    onReset: _resetFilters,
                    onSearchAll: () => _searchEverywhere(context, query),
                  );
                }
                return Column(
                  children: [
                    _ResultSummary(rows: list, month: month),
                    Expanded(
                      child: _GroupedList(
                        controller: _controller,
                        rows: list,
                        grouped: ref.watch(txSortProvider) == TxSort.dateDesc,
                        categories: categories,
                        names: names,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

String _sourceLabel(String v) => switch (v) {
      TransactionSource.notif => 'Notifikasi',
      TransactionSource.ocr => 'OCR',
      TransactionSource.manual => 'Manual',
      _ => v,
    };

/// F17: ringkasan kata cari dalam satu baris (bukan chip per kata).
class _SearchSummary extends StatelessWidget {
  const _SearchSummary({
    required this.query,
    required this.hits,
    required this.onClear,
  });

  final String query;
  final int? hits;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final terms = searchTerms(query);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${terms.join(', ')} · ${terms.length} kata'
              '${hits == null ? '' : ' · $hits hasil'}',
              key: const Key('tx-search-summary'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(onPressed: onClear, child: const Text('Hapus semua')),
        ],
      ),
    );
  }
}

/// Baris `N transaksi` kiri, `▲ x · ▼ y` kanan; ketuk = sheet asal-usul.
class _ResultSummary extends StatelessWidget {
  const _ResultSummary({required this.rows, required this.month});

  final List<Transaction> rows;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    double sum(bool Function(Transaction) test) =>
        rows.where(test).fold(0.0, (a, t) => a + t.amount);
    final masuk = sum((t) =>
        t.type == TransactionType.inFlow ||
        t.type == TransactionType.goalWithdrawal);
    final keluar = sum((t) => t.type == TransactionType.outFlow);
    final small = Theme.of(context).textTheme.bodySmall;
    return InkWell(
      key: const Key('tx-result-summary'),
      onTap: () {
        final top = [...rows]..sort((a, b) => b.amount.compareTo(a.amount));
        showNumberSourceSheet(
          context,
          NumberSourceData(
            title: 'Transaksi',
            periodLabel: NyatetDateField.monthLabel(month),
            value: masuk - keluar,
            formulaLines: [('▲ Masuk', masuk), ('▼ Keluar', -keluar)],
            count: rows.length,
            rangeLabel: _monthRange(month),
            topRows: [
              for (final t in top.take(5))
                (t.merchant ?? t.note ?? labelTipe(t.type), t.amount),
            ],
            onOpenTransactions: () {},
          ),
        );
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(child: Text('${rows.length} transaksi', style: small)),
              Text(
                '▲ ${formatShortRupiah(masuk).replaceFirst('Rp ', '')}'
                ' · ▼ ${formatShortRupiah(keluar).replaceFirst('Rp ', '')}',
                style: small,
              ),
            ],
          ),
        ),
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              query.isNotEmpty
                  ? 'Tidak ada "$query" di $period'
                  : hasFilter
                      ? 'Tidak ada transaksi dengan filter ini di $period'
                      : 'Belum ada transaksi di $period',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            if (query.isNotEmpty)
              FilledButton.icon(
                onPressed: onSearchAll,
                icon: const Icon(Icons.travel_explore),
                label: const Text('Cari di semua'),
              )
            else if (hasFilter)
              OutlinedButton.icon(
                onPressed: onReset,
                icon: const Icon(Icons.clear),
                label: const Text('Hapus filter'),
              )
            else
              FilledButton.icon(
                onPressed: () => openQuickAdd(context),
                icon: const Icon(Icons.add),
                label: const Text('Catat transaksi'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Daftar per hari dengan header lengket + total harian (SPEC v2 §3.2).
class _GroupedList extends ConsumerWidget {
  const _GroupedList({
    required this.controller,
    required this.rows,
    required this.grouped,
    required this.categories,
    required this.names,
  });

  final ScrollController controller;
  final List<Transaction> rows;
  final bool grouped;
  final Map<String, Category> categories;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget tile(Transaction t) => _TransactionTile(
          txn: t,
          category: categories[t.categoryId],
          memberName: memberLabel(names, t.memberEmail),
        );

    if (!grouped) {
      return CustomScrollView(
        controller: controller,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 24),
            sliver: SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) => tile(rows[i]),
            ),
          ),
        ],
      );
    }

    final groups = <DateTime, List<Transaction>>{};
    for (final t in rows) {
      final d = t.date.toLocal();
      groups.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(t);
    }
    return CustomScrollView(
      controller: controller,
      slivers: [
        for (final entry in groups.entries)
          SliverMainAxisGroup(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _DayHeader(day: entry.key, rows: entry.value),
              ),
              SliverList.builder(
                itemCount: entry.value.length,
                itemBuilder: (_, i) => tile(entry.value[i]),
              ),
            ],
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

/// `Hari ini, 28 Nov` / `Kemarin, 27 Nov` / `26 Nov`.
String dayHeaderLabel(DateTime day, {DateTime? now}) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final base = '${day.day} ${months[day.month - 1]}'
      '${day.year == today.year ? '' : ' ${day.year}'}';
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Hari ini, $base';
  if (diff == 1) return 'Kemarin, $base';
  return base;
}

/// Total harian = masuk − keluar − disisihkan (transfer netral).
double dayNet(List<Transaction> rows) => rows.fold(0.0, (sum, t) {
      return switch (t.type) {
        TransactionType.inFlow ||
        TransactionType.goalWithdrawal =>
          sum + t.amount,
        TransactionType.outFlow ||
        TransactionType.goalDeposit =>
          sum - t.amount,
        _ => sum,
      };
    });

class _DayHeader extends SliverPersistentHeaderDelegate {
  _DayHeader({required this.day, required this.rows});

  final DateTime day;
  final List<Transaction> rows;

  @override
  double get minExtent => 36;
  @override
  double get maxExtent => 36;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final net = dayNet(rows);
    final style = Theme.of(context)
        .textTheme
        .labelLarge
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          Expanded(child: Text(dayHeaderLabel(day), style: style)),
          Text(
            '${net >= 0 ? '+' : '−'}${formatRupiah(net.abs())}',
            style: style,
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_DayHeader old) => old.day != day || old.rows != rows;
}

/// Panel filter L15: keadaan tanpa filter, semua pilihan, dan reset.
class _FilterPanel extends ConsumerWidget {
  const _FilterPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = ref.watch(txTypeFilterProvider);
    final source = ref.watch(txSourceFilterProvider);
    final category = ref.watch(txCategoryFilterProvider);
    final member = ref.watch(txMemberFilterProvider);
    final active = activeTransactionFilterCount(
      type: type,
      source: source,
      categoryId: category,
      memberEmail: member,
    );
    final categories = ref.watch(categoriesProvider);

    void reset() {
      ref.read(txTypeFilterProvider.notifier).state = null;
      ref.read(txSourceFilterProvider.notifier).state = null;
      ref.read(txCategoryFilterProvider.notifier).state = null;
      ref.read(txMemberFilterProvider.notifier).state = null;
    }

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
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup panel filter',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (active == 0)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('Belum ada filter dipilih'),
              ),
            Text('Jenis', style: Theme.of(context).textTheme.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in const [
                  (label: 'Semua', value: null),
                  (label: 'Keluar', value: TransactionType.outFlow),
                  (label: 'Masuk', value: TransactionType.inFlow),
                  (label: 'Transfer', value: TransactionType.transfer),
                ])
                  FilterChip(
                    label: Text(entry.label),
                    selected: type == entry.value,
                    onSelected: (_) => ref
                        .read(txTypeFilterProvider.notifier)
                        .state = entry.value,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Sumber', style: Theme.of(context).textTheme.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in const [
                  (label: 'Semua', value: null),
                  (label: 'Notifikasi', value: TransactionSource.notif),
                  (label: 'OCR', value: TransactionSource.ocr),
                  (label: 'Manual', value: TransactionSource.manual),
                ])
                  FilterChip(
                    label: Text(entry.label),
                    selected: source == entry.value,
                    onSelected: (_) => ref
                        .read(txSourceFilterProvider.notifier)
                        .state = entry.value,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Kategori', style: Theme.of(context).textTheme.titleSmall),
            categories.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Kategori gagal dimuat: $e'),
              data: (list) => Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Semua'),
                    selected: category == null,
                    onSelected: (_) => ref
                        .read(txCategoryFilterProvider.notifier)
                        .state = null,
                  ),
                  for (final c in list)
                    ChoiceChip(
                      label: Text(c.name),
                      selected: category == c.id,
                      onSelected: (_) => ref
                          .read(txCategoryFilterProvider.notifier)
                          .state = c.id,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text('Anggota', style: Theme.of(context).textTheme.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Semua'),
                  selected: member == null,
                  onSelected: (_) =>
                      ref.read(txMemberFilterProvider.notifier).state = null,
                ),
                for (final email
                    in ref.watch(txMemberChoicesProvider).maybeWhen(
                          data: (list) => list,
                          orElse: () => const <String>[],
                        ))
                  ChoiceChip(
                    label: Text(memberLabel(
                      ref.watch(memberNamesProvider).maybeWhen(
                            data: (m) => m,
                            orElse: () => const <String, String>{},
                          ),
                      email,
                    )),
                    selected: member == email,
                    onSelected: (_) =>
                        ref.read(txMemberFilterProvider.notifier).state = email,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Urutan', style: Theme.of(context).textTheme.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                for (final s in TxSort.values)
                  ChoiceChip(
                    label: Text(s.label),
                    selected: ref.watch(txSortProvider) == s,
                    onSelected: (_) =>
                        ref.read(txSortProvider.notifier).state = s,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: active == 0 ? null : reset,
                    child: const Text('Reset semua'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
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

class _TransactionTile extends ConsumerWidget {
  const _TransactionTile({
    required this.txn,
    required this.category,
    required this.memberName,
  });

  final Transaction txn;
  final Category? category;
  final String memberName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final local = txn.date.toLocal();
    final time = '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    final sub = [
      category?.name ?? labelTipe(txn.type),
      memberName,
      time,
      if (txn.source != TransactionSource.manual) _sourceLabel(txn.source),
    ].join(' · ');
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => showTransactionDetail(context, ref, txn),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            CategoryAvatar(name: category?.name, type: txn.type),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    txn.merchant ?? txn.note ?? labelTipe(txn.type),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(sub, style: theme.textTheme.bodySmall),
                  if (txn.txnNo != null)
                    Text(
                      txn.txnNo!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${typeMarker(txn.type)} '
              '${formatRupiah(txn.amount).replaceFirst('Rp ', '')}',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> openQuickAdd(BuildContext context) async {
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => const QuickAddScreen()),
  );
  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Transaksi tersimpan')),
    );
  }
}
