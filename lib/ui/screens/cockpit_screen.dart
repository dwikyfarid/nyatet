// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/report_service.dart';
import '../../domain/pocket/pocket_id.dart';
import '../format.dart';
import '../../home_shell.dart';
import '../onboarding/auto_capture_banner.dart';
import '../providers.dart';
import 'allocation_screen.dart';
import '../v2/date_field.dart';
import '../v2/number_source_sheet.dart';
import '../v2/tokens.dart';
import '../v2/water_icons.dart';
import '../widgets/pocket_tile.dart';
import 'draft_queue_screen.dart';
import 'pocket_detail_screen.dart';
import 'split_screen.dart';
import 'settings_screen.dart';

/// L2 — Beranda cockpit: setelah setup kantong, Total kas → Belum dibagi →
/// daftar kantong → transaksi kantong; sebelum setup, cockpit lama (4
/// keranjang D-17, alokasi, tujuan). Draf menunggu selalu tampil.
class CockpitScreen extends ConsumerWidget {
  const CockpitScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthKey = ref.watch(selectedMonthProvider);
    final month = DateTime.parse('$monthKey-01');
    final cutover = ref.watch(cutoverProvider);
    final summary = ref.watch(cashSummaryProvider);
    final goals = ref.watch(goalsProvider);
    final allocations = ref.watch(allocationRowsProvider);
    final pending = ref.watch(pendingDraftsProvider);
    final showAlloc = ref.watch(allocationVisibleProvider);

    final legacy = <Widget>[
      summary.when(
        loading: () => const _SkeletonCard(),
        error: (e, _) => _ErrorBanner(message: '$e'),
        data: (s) => _BalanceTap(summary: s, month: month),
      ),
      const SizedBox(height: 12),
      if (showAlloc) ...[
        allocations.when(
          loading: () => const SizedBox.shrink(),
          error: (e, _) => _ErrorBanner(message: '$e'),
          data: (rows) => _AllocationTopCard(rows: rows),
        ),
        const SizedBox(height: 12),
      ],
      goals.when(
        loading: () => const SizedBox.shrink(),
        error: (e, _) => _ErrorBanner(message: '$e'),
        data: (list) => _GoalsCard(goals: list),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const NyatetLogo(),
        titleSpacing: 16,
        actions: [
          // Flexible: label bulan boleh menyempit (ellipsis) bila AppBar
          // penuh (skala teks 1.3 + Menu pengujian), bukan overflow.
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
          // Tema air: Alokasi digabung ke Beranda sebagai mode "Atur".
          if (showAlloc)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: OutlinedButton.icon(
                key: const Key('atur-gelas'),
                onPressed: () => openAturGelas(context),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Atur'),
              ),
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
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(cashSummaryProvider);
          ref.invalidate(goalsProvider);
          ref.invalidate(allocationRowsProvider);
          ref.invalidate(pocketBalancesProvider);
          ref.invalidate(pocketEntriesProvider);
          ref.invalidate(cutoverProvider);
        },
        child: ListView(
          // 72 = tinggi FAB (56) + margin (16): cukup agar kartu terakhir tidak
          // tertutup FAB; 88 dulu membuat isi beranda melewati satu layar
          // setelah pemilih bulan memakai target ketuk 48dp (F8/D-18).
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 72),
          children: [
            // Izin notifikasi ditolak/dicabut: satu baris, ketuk → Pengaturan.
            const AutoCaptureBanner(),
            ...switch (cutover) {
              // Sebelum setup kantong: cockpit lama tanpa perubahan.
              AsyncData(value: null) => legacy,
              // Setelah setup: anak tanpa sakelar tetap melihat ringkasan
              // lama miliknya (D-03), bukan layar kosong.
              AsyncData() when showAlloc => [const _PocketHome()],
              AsyncData() => legacy,
              // hasError juga benar saat Riverpod mengulang (loading + error).
              _ when cutover.hasError => [
                  _ErrorBanner(message: '${cutover.error}'),
                ],
              _ => [const _SkeletonCard()],
            },
            const SizedBox(height: 12),
            pending.when(
              loading: () => const SizedBox.shrink(),
              error: (e, _) => _ErrorBanner(message: '$e'),
              data: (list) => list.isEmpty
                  ? const SizedBox.shrink()
                  : Card(
                      child: ListTile(
                        leading: const Icon(Icons.inbox_outlined),
                        title: Text('${list.length} draf menunggu konfirmasi'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const DraftQueueScreen(),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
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
                openTransactionsWithFilter(ref, type: basket.types.first),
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
                  onPressed: () => openAturGelas(context),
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
                          onOpenTransactions: () => openTransactionsWithFilter(
                            ref,
                            type: TransactionType.outFlow,
                            categoryId: b.categoryId,
                          ),
                        ),
                      ),
                      onLongPress: () => openAturGelas(context),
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
                  child: const Text('Semua wishlist'),
                ),
              ],
            ),
            if (goals.isEmpty)
              const Text('Belum ada wishlist')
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
            onOpenTransactions: () => openTransactionsWithFilter(ref),
          ),
        );
      },
      onLongPress: ref.watch(allocationVisibleProvider)
          ? () => openAturGelas(context)
          : null,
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

/// Mode "Atur" Beranda: ubah ukuran gelas (alokasi) dan tuang.
void openAturGelas(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const AllocationScreen()),
  );
}

/// "Buka di Transaksi" membawa filter yang sama dengan angka yang diketuk
/// (SPEC v2 §3.6); filter lain dilepas supaya jumlahnya cocok.
void openTransactionsWithFilter(
  WidgetRef ref, {
  String? type,
  String? categoryId,
}) {
  ref.read(txTypeFilterProvider.notifier).state = type;
  ref.read(txSourceFilterProvider.notifier).state = null;
  ref.read(txCategoryFilterProvider.notifier).state = categoryId;
  ref.read(txMemberFilterProvider.notifier).state = null;
  ref.read(homeTabProvider.notifier).state = 1;
}

/// Beranda setelah setup kantong: Total kas, baris Belum dibagi, daftar
/// kantong. Hanya dirender bila role boleh melihatnya (admin, atau anak
/// dengan sakelar aktif).
class _PocketHome extends ConsumerWidget {
  const _PocketHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(pocketBalancesProvider);
    final entries = ref.watch(pocketEntriesProvider);
    final isAdmin = ref.watch(sessionProvider).isAdmin;
    return balances.when(
      loading: () => const _SkeletonCard(),
      error: (e, _) => _ErrorBanner(message: '$e'),
      data: (b) {
        final list = entries.maybeWhen(
          data: (l) => l,
          orElse: () => const <PocketEntry>[],
        );
        final theme = Theme.of(context);
        final t = NyatetTokens.of(context);
        // Belum dibagi merah dua arah: positif (belum dibagi) dan minus
        // (kantong mengambil lebih dari kas; perlu dipindah balik).
        final unallocatedMinus = b.unallocated < -0.005;
        final unallocatedRed = b.unallocated > 0 || unallocatedMinus;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: InkWell(
                key: const Key('total-kas-tap'),
                borderRadius: BorderRadius.circular(t.radius),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final TotalKasActivity act;
                  // Provider autoDispose: tahan dengan listener selama
                  // menunggu, supaya tidak dibuang saat masih loading.
                  final sub = ref.listenManual(
                    totalKasActivityProvider.future,
                    (_, __) {},
                  );
                  try {
                    act = await sub.read();
                  } catch (e) {
                    messenger.showSnackBar(SnackBar(
                      content: Text('Rincian Total kas gagal dimuat: $e'),
                    ));
                    return;
                  } finally {
                    sub.close();
                  }
                  if (!context.mounted) return;
                  // Total kas dihitung sejak awal pemakaian kantong, bukan
                  // per bulan terpilih.
                  await showNumberSourceSheet(
                    context,
                    NumberSourceData(
                      title: 'Total kas',
                      periodLabel: 'saat ini',
                      value: b.totalKas,
                      formulaLines: [
                        ('Belum dibagi', b.unallocated),
                        for (final e in list) (e.name, e.balance),
                      ],
                      count: act.count,
                      rangeLabel: 'sejak awal pemakaian kantong',
                      topRows: [
                        for (final t in act.top.take(5))
                          (
                            t.merchant ?? t.note ?? labelTipe(t.type),
                            t.type == TransactionType.inFlow
                                ? t.amount
                                : -t.amount,
                          ),
                      ],
                      onOpenTransactions: () => openTransactionsWithFilter(ref),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total kas', style: theme.textTheme.bodySmall),
                      Text(
                        formatRupiah(b.totalKas),
                        key: const Key('total-kas'),
                        style: TextStyle(
                          fontSize: t.heroSize,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              color: unallocatedRed ? t.redBg : null,
              child: InkWell(
                key: const Key('belum-dibagi'),
                borderRadius: BorderRadius.circular(t.radius),
                onTap: !isAdmin
                    ? null
                    : unallocatedMinus
                        ? () => _moveFromPocket(context, ref, list)
                        : () => openSplit(context, ref),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        unallocatedRed
                            ? Icons.error_outline
                            : Icons.inventory_2_outlined,
                        color: unallocatedRed ? t.redText : t.label,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Belum dibagi',
                              style: TextStyle(
                                color: unallocatedRed ? t.redText : null,
                              ),
                            ),
                            if (unallocatedMinus)
                              Text(
                                isAdmin
                                    ? 'Minus — pindahkan dari kantong'
                                    : 'Minus',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: t.redText,
                                ),
                              )
                            else if (unallocatedRed && isAdmin)
                              Text(
                                'Ketuk untuk bagi ke kantong',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: t.redText,
                                ),
                              )
                            else if (unallocatedRed)
                              Text(
                                'Belum dibagi ke kantong',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: t.redText,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatRupiah(b.unallocated),
                        key: const Key('belum-dibagi-amount'),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: unallocatedRed ? t.redText : null,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text('Kantong', style: theme.textTheme.titleMedium),
                  ),
                  if (list.isEmpty)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Text('Belum ada kantong'),
                    )
                  else
                    for (final e in list)
                      PocketTile(
                        id: e.id,
                        name: e.name,
                        balance: e.balance,
                        monthAllocation: e.monthAllocation,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                PocketDetailScreen(id: e.id, name: e.name),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Belum dibagi minus: admin memilih kantong bersaldo sebagai sumber, lalu
/// layar Bagi terbuka dalam mode pindah dari kantong itu.
Future<void> _moveFromPocket(
  BuildContext context,
  WidgetRef ref,
  List<PocketEntry> entries,
) async {
  final sources = [
    for (final e in entries)
      if (e.balance > 0.005) e,
  ];
  final picked = await showModalBottomSheet<PocketId>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text('Pindahkan ke Belum dibagi dari kantong'),
          ),
          if (sources.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text('Tidak ada kantong yang bersaldo'),
            )
          else
            for (final e in sources)
              ListTile(
                title: Text(e.name),
                trailing: Text(formatRupiah(e.balance)),
                onTap: () => Navigator.of(sheetContext).pop(e.id),
              ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  await openSplit(context, ref, from: picked);
}
