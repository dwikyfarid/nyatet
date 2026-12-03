// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/report_service.dart';
import '../format.dart';
import '../../home_shell.dart';
import '../providers.dart';
import '../widgets/global_search_results.dart';
import '../v2/date_field.dart';
import '../v2/number_source_sheet.dart';
import 'draft_queue_screen.dart';
import 'settings_screen.dart';

/// L2 — Beranda cockpit (F8): 4 keranjang D-17, alokasi teratas, tujuan,
/// draf menunggu. Setiap angka bisa diketuk (D-16).
class CockpitScreen extends ConsumerWidget {
  const CockpitScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthKey = ref.watch(selectedMonthProvider);
    final month = DateTime.parse('$monthKey-01');
    final summary = ref.watch(cashSummaryProvider);
    final goals = ref.watch(goalsProvider);
    final allocations = ref.watch(allocationRowsProvider);
    final pending = ref.watch(pendingDraftsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nyatet'),
        actions: [
          NyatetDateField(
            label: 'Bulan',
            value: month,
            monthOnly: true,
            onPicked: (picked) => ref
                .read(selectedMonthProvider.notifier)
                .state = ReportService.monthKey(picked),
          ),
          IconButton(
            tooltip: 'Pengaturan',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SettingsScreen(),
              ),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          // D-47: tidak dirender (dan tidak ter-compile) di build rilis.
          if (ref.watch(devToolsEnabledProvider)) const DevMenu(),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              onChanged: (v) =>
                  ref.read(globalQueryProvider.notifier).state = v,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Cari transaksi, kategori, tujuan, anggota…',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: ref.watch(globalQueryProvider).trim().isEmpty
                ? RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(cashSummaryProvider);
                      ref.invalidate(goalsProvider);
                      ref.invalidate(allocationRowsProvider);
                    },
                    child: ListView(
                      // 72 = tinggi FAB (56) + margin (16): cukup agar kartu terakhir tidak
                      // tertutup FAB; 88 dulu membuat isi beranda melewati satu layar
                      // setelah pemilih bulan memakai target ketuk 48dp (F8/D-18).
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 72),
                      children: [
                        summary.when(
                          loading: () => const _SkeletonCard(),
                          error: (e, _) => _ErrorBanner(message: '$e'),
                          data: (s) => _BalanceTap(summary: s, month: month),
                        ),
                        const SizedBox(height: 12),
                        allocations.when(
                          loading: () => const SizedBox.shrink(),
                          error: (e, _) => _ErrorBanner(message: '$e'),
                          data: (rows) => _AllocationTopCard(rows: rows),
                        ),
                        const SizedBox(height: 12),
                        goals.when(
                          loading: () => const SizedBox.shrink(),
                          error: (e, _) => _ErrorBanner(message: '$e'),
                          data: (list) => _GoalsCard(goals: list),
                        ),
                        const SizedBox(height: 12),
                        pending.when(
                          loading: () => const SizedBox.shrink(),
                          error: (e, _) => _ErrorBanner(message: '$e'),
                          data: (list) => list.isEmpty
                              ? const SizedBox.shrink()
                              : Card(
                                  child: ListTile(
                                    leading: const Icon(Icons.inbox_outlined),
                                    title: Text(
                                        '${list.length} draf menunggu konfirmasi'),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const DraftQueueScreen(),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  )
                : ref.watch(globalSearchProvider).when(
                      loading: () => const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 12),
                            Text('Mencari di data lokal…'),
                          ],
                        ),
                      ),
                      error: (e, _) =>
                          Center(child: Text('Pencarian gagal: $e')),
                      data: (result) => GlobalSearchResults(result: result),
                    ),
          ),
        ],
      ),
    );
  }
}

String monthLabel(DateTime month) {
  const names = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  final local = month.toLocal();
  return '${names[local.month - 1]} ${local.year}';
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.summary, required this.month});

  final CashSummary summary;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sisa kas', style: theme.textTheme.bodySmall),
            Text(
              formatRupiah(summary.sisaKas),
              key: const Key('sisa-kas'),
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 4),
            const _UnallocatedLine(),
            const Divider(height: 24),
            Row(
              children: [
                for (final t in [
                  (
                    label: 'Masuk',
                    arrow: '▲',
                    amount: summary.masuk,
                    basket: Basket.masuk
                  ),
                  (
                    label: 'Terpakai',
                    arrow: '▼',
                    amount: summary.terpakai,
                    basket: Basket.terpakai
                  ),
                  (
                    label: 'Disisihkan',
                    arrow: '◆',
                    amount: summary.disisihkan,
                    basket: Basket.disisihkan
                  ),
                ])
                  Expanded(
                    child: _BasketTile(
                      label: t.label,
                      arrow: t.arrow,
                      amount: t.amount,
                      basket: t.basket,
                      month: month,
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

/// Tile keranjang (U2): nominal ringkas, tanpa warna makna masuk (D-67).
class _BasketTile extends ConsumerWidget {
  const _BasketTile({
    required this.label,
    required this.arrow,
    required this.amount,
    required this.basket,
    required this.month,
  });

  final String label;
  final String arrow;
  final double amount;
  final Basket basket;
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () async {
        final service = ref.read(reportServiceProvider);
        final policy = ref.read(accessPolicyProvider);
        final rows = await service.listBasket(policy, month, basket);
        if (!context.mounted) return;
        await showNumberSourceSheet(
          context,
          NumberSourceData(
            title: label,
            periodLabel: _monthShort(month),
            value: amount,
            formulaLines: [(label, amount)],
            count: rows.length,
            rangeLabel: _range(month),
            topRows: [
              for (final t in rows.take(5))
                (t.merchant ?? t.note ?? 'Transaksi', t.amount),
            ],
            onOpenTransactions: () =>
                _openTransactions(ref, type: basket.types.first),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$arrow $label', style: theme.textTheme.bodySmall),
            const SizedBox(height: 2),
            Text(
              formatShortRupiah(amount),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnallocatedLine extends ConsumerWidget {
  const _UnallocatedLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(unallocatedProvider);
    return value.when(
      loading: () => const Text('Belum dialokasikan —'),
      error: (e, _) => Text('Belum dialokasikan gagal dihitung'),
      data: (amount) => Text(
        'Belum dialokasikan ${formatRupiah(amount)}',
        style: Theme.of(context).textTheme.bodySmall,
        key: const Key('belum-dialokasikan'),
      ),
    );
  }
}

class _AllocationTopCard extends ConsumerWidget {
  const _AllocationTopCard({required this.rows});

  final List<Budget> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final spend = ref.watch(categorySpendProvider).maybeWhen(
          data: (m) => m,
          orElse: () => const <String, double>{},
        );

    String nameFor(String id) => categories.maybeWhen(
          data: (list) =>
              list.where((c) => c.id == id).map((c) => c.name).firstOrNull ??
              'Kategori',
          orElse: () => 'Kategori',
        );

    // U2: hanya kategori ≥80% terpakai/alokasi yang masuk "perlu perhatian".
    final attention = rows
        .where((b) =>
            b.allocatedAmount > 0 &&
            (spend[b.categoryId] ?? 0) / b.allocatedAmount >= 0.8)
        .toList()
      ..sort((a, b) {
        final ra = (spend[a.categoryId] ?? 0) / a.allocatedAmount;
        final rb = (spend[b.categoryId] ?? 0) / b.allocatedAmount;
        return rb.compareTo(ra);
      });
    final shown = attention.take(3).toList();
    final others = rows.length - shown.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Alokasi perlu perhatian',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => ref.read(homeTabProvider.notifier).state = 2,
                  child: const Text('Semua ›'),
                ),
              ],
            ),
            if (rows.isEmpty)
              const Text('Belum ada alokasi bulan ini')
            else if (shown.isEmpty)
              const Text('Semua kategori dalam alokasi')
            else
              for (final b in shown)
                Builder(
                  builder: (context) {
                    final spent = spend[b.categoryId] ?? 0;
                    final ratio =
                        (spent / b.allocatedAmount).clamp(0, 1).toDouble();
                    final pct = (spent / b.allocatedAmount * 100).round();
                    return InkWell(
                      onTap: () => showNumberSourceSheet(
                        context,
                        NumberSourceData(
                          title: nameFor(b.categoryId),
                          periodLabel: _monthShort(
                            DateTime.parse(
                                '${ref.read(selectedMonthProvider)}-01'),
                          ),
                          value: b.allocatedAmount - spent,
                          formulaLines: [
                            ('Alokasi', b.allocatedAmount),
                            ('Terpakai', -spent),
                          ],
                          count: 0,
                          rangeLabel: 'alokasi − terpakai',
                          topRows: const [],
                          onOpenTransactions: () => _openTransactions(
                            ref,
                            type: TransactionType.outFlow,
                            categoryId: b.categoryId,
                          ),
                        ),
                      ),
                      onLongPress: () =>
                          ref.read(homeTabProvider.notifier).state = 2,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(nameFor(b.categoryId)),
                                Text(pct >= 100 ? '$pct% ▲' : '$pct% ▼'),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            if (others > 0)
              Text(
                '$others kategori lain normal',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

class _GoalsCard extends ConsumerWidget {
  const _GoalsCard({required this.goals});

  final List<GoalProgress> goals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Aset keluarga',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => ref.read(homeTabProvider.notifier).state = 3,
                  child: const Text('Semua tujuan'),
                ),
              ],
            ),
            if (goals.isEmpty)
              const Text('Belum ada tujuan dana')
            else
              ...goals.take(2).map(
                    (g) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(g.goal.name),
                      subtitle: Text(
                        '${(g.ratio * 100).round()}% — '
                        '${formatRupiah(g.collected)} dari '
                        '${formatRupiah(g.goal.targetAmount)} · '
                        '${g.statusLabel}',
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: SizedBox(
        height: 160,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text('Data belum bisa dimuat: $message'),
      ),
    );
  }
}

/// U1: hero/tile angka membuka sheet asal-usul; tekan lama = lompat ke tempat
/// angka itu diatur (di sini: tab Alokasi).
class _BalanceTap extends ConsumerWidget {
  const _BalanceTap({required this.summary, required this.month});

  final CashSummary summary;
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () async {
        final service = ref.read(reportServiceProvider);
        final policy = ref.read(accessPolicyProvider);
        // Sisa kas = masuk − terpakai − disisihkan: penyusunnya ketiga
        // keranjang, keluar ditampilkan negatif.
        final rows = [
          for (final b in const [
            Basket.masuk,
            Basket.terpakai,
            Basket.disisihkan,
          ])
            ...(await service.listBasket(policy, month, b))
                .map((t) => (t, b == Basket.masuk ? 1 : -1)),
        ]..sort((a, b) => b.$1.date.compareTo(a.$1.date));
        if (!context.mounted) return;
        await showNumberSourceSheet(
          context,
          NumberSourceData(
            title: 'Sisa kas',
            periodLabel: _monthShort(month),
            value: summary.sisaKas,
            formulaLines: [
              ('Masuk', summary.masuk),
              ('Terpakai', -summary.terpakai),
              ('Disisihkan', -summary.disisihkan),
            ],
            count: rows.length,
            rangeLabel: _range(month),
            topRows: [
              for (final (t, sign) in rows.take(5))
                (t.merchant ?? t.note ?? labelTipe(t.type), sign * t.amount),
            ],
            onOpenTransactions: () => _openTransactions(ref),
          ),
        );
      },
      onLongPress: () => ref.read(homeTabProvider.notifier).state = 2,
      child: _BalanceCard(summary: summary, month: month),
    );
  }
}

String _monthShort(DateTime d) {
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
  return '${months[d.month - 1]} ${d.year}';
}

String _range(DateTime d) {
  final start = DateTime(d.year, d.month);
  final end = DateTime(d.year, d.month + 1, 0);
  return '${start.day} ${_monthShort(start)} – ${end.day} ${_monthShort(end)}';
}

/// "Buka di Transaksi" membawa filter yang sama dengan angka yang diketuk
/// (SPEC v2 §3.6); filter lain dilepas supaya jumlahnya cocok.
void _openTransactions(WidgetRef ref, {String? type, String? categoryId}) {
  ref.read(txTypeFilterProvider.notifier).state = type;
  ref.read(txSourceFilterProvider.notifier).state = null;
  ref.read(txCategoryFilterProvider.notifier).state = categoryId;
  ref.read(txMemberFilterProvider.notifier).state = null;
  ref.read(homeTabProvider.notifier).state = 1;
}
