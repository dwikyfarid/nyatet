// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/gamification.dart';
import '../../domain/report_service.dart';
import '../../domain/pocket/pocket_id.dart';
import '../../domain/pocket/pocket_ledger.dart';
import '../format.dart';
import '../../home_shell.dart';
import '../onboarding/auto_capture_banner.dart';
import '../providers.dart';
import 'allocation_screen.dart';
import '../v2/date_field.dart';
import '../v2/number_source_sheet.dart';
import '../v2/tokens.dart';
import '../v2/water_icons.dart';
import '../widgets/pocket_glass.dart';
import '../widgets/wallet_widgets.dart';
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
    final private = ref.watch(privateWalletProvider);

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
            const WalletSwitch(),
            const SizedBox(height: 12),
            ...switch (cutover) {
              // Dompet Pribadi belum dimulai: ketik uang sekarang.
              AsyncData(value: null) when private => [
                  const StartPrivateWallet(),
                ],
              AsyncData() when private => [
                  const _PocketHome(),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: AllowanceButton(),
                  ),
                ],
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

/// Beranda setelah setup kantong, tema air (mockup 11 Des 2026): kartu
/// air "Belum dibagi" (+ Total kas), garis "di kantong", gelas kantong 4
/// kolom (tinggi = alokasi, air = saldo, arsir = sudah keluar), lalu baris
/// "Keluar bulan ini". Hanya dirender bila role boleh melihatnya (admin, atau
/// anak dengan sakelar aktif).
class _PocketHome extends ConsumerWidget {
  const _PocketHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(pocketBalancesProvider);
    final entries = ref.watch(pocketEntriesProvider);
    final spend = ref.watch(categorySpendProvider).maybeWhen(
          data: (m) => m,
          orElse: () => const <String, double>{},
        );
    final keluar = ref.watch(cashSummaryProvider).maybeWhen(
          data: (s) => s.terpakai,
          orElse: () => null,
        );
    final isAdmin = ref.watch(canManagePocketsProvider);
    final game = ref.watch(gamificationProvider).value;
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
        // Minus: kantong mengambil lebih dari kas; perlu dipindah balik.
        final unallocatedMinus = b.unallocated < -0.005;
        final hasUnallocated = b.unallocated > 0.005;
        final inPockets = list.fold<double>(
          0,
          (sum, e) => sum + (e.balance > 0 ? e.balance : 0),
        );
        final VoidCallback? onUnallocated = !isAdmin
            ? null
            : unallocatedMinus
                ? () => _moveFromPocket(context, ref, list)
                : () => openSplit(context, ref);
        final labelStyle = TextStyle(fontSize: 12, color: t.label);

        final cats = [
          for (final e in list)
            if (e.id is CategoryPocket) e,
        ];
        final mission = MonthlyMission(
          safe: cats.where((e) => e.balance >= -0.005).length,
          total: cats.length,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (mission.total > 0) ...[
              _MissionCard(
                mission: mission,
                level: game?.level,
                owner:
                    ref.watch(privateWalletProvider) ? 'Pribadi' : 'Keluarga',
                monthName: _monthShort(
                  DateTime.parse('${ref.watch(selectedMonthProvider)}-01'),
                ).split(' ').first,
              ),
              const SizedBox(height: 8),
            ],
            UnallocatedWaterCard(
              minus: unallocatedMinus,
              ratio: b.totalKas <= 0 ? 0 : b.unallocated / b.totalKas,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const Key('belum-dibagi'),
                  onTap: onUnallocated,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Belum dibagi',
                          style: unallocatedMinus
                              ? labelStyle.copyWith(color: t.redText)
                              : labelStyle,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      formatRupiah(b.unallocated),
                                      key: const Key('belum-dibagi-amount'),
                                      style: TextStyle(
                                        fontSize: t.heroSize,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.3,
                                        color:
                                            unallocatedMinus ? t.redText : null,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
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
                                    ),
                                  InkWell(
                                    key: const Key('total-kas-tap'),
                                    onTap: () =>
                                        _openTotalKas(context, ref, b, list),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Text.rich(
                                        TextSpan(
                                          style: labelStyle,
                                          children: [
                                            const TextSpan(text: 'Total kas'),
                                            const TextSpan(text: ' '),
                                            TextSpan(
                                              text: formatRupiah(b.totalKas),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                            const TextSpan(text: ' ›'),
                                          ],
                                        ),
                                        key: const Key('total-kas'),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isAdmin && hasUnallocated) ...[
                              const SizedBox(width: 8),
                              FilledButton(
                                key: const Key('bagi'),
                                onPressed: onUnallocated,
                                child: const Text('Bagi ↓'),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _PourLine(color: t.primary)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text.rich(
                    TextSpan(
                      style: TextStyle(fontSize: 11, color: t.label),
                      children: [
                        const TextSpan(text: 'di kantong '),
                        TextSpan(
                          text: formatShortRupiah(inPockets),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(child: _PourLine(color: t.primary)),
              ],
            ),
            const SizedBox(height: 10),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Belum ada kantong', textAlign: TextAlign.center),
              )
            else
              LayoutBuilder(
                builder: (context, c) {
                  // 4 kolom di 360dp; skala teks besar → 3 kolom.
                  final cols =
                      c.maxWidth / MediaQuery.textScalerOf(context).scale(1) >=
                              300
                          ? 4
                          : 3;
                  final w = (c.maxWidth - 8 * (cols - 1)) / cols;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final e in list)
                        SizedBox(
                          width: w,
                          child: PocketGlassTile(
                            id: e.id,
                            name: e.name,
                            balance: e.balance,
                            monthAllocation: e.monthAllocation,
                            spent: switch (e.id) {
                              CategoryPocket(:final categoryId) =>
                                spend[categoryId] ?? 0,
                              _ => 0,
                            },
                            stars: switch (e.id) {
                              CategoryPocket(:final categoryId) =>
                                game?.stars[categoryId] ?? 0,
                              _ => 0,
                            },
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    PocketDetailScreen(id: e.id, name: e.name),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            if (keluar != null) ...[
              const SizedBox(height: 8),
              const Divider(height: 1),
              InkWell(
                key: const Key('keluar-bulan-ini'),
                onTap: () => openTransactionsWithFilter(
                  ref,
                  type: TransactionType.outFlow,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(Icons.water_drop_outlined, size: 16, color: t.label),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Keluar bulan ini',
                              style: TextStyle(fontSize: 11, color: t.label)),
                          Text(
                            '${formatRupiah(keluar)} ›',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Misi bulanan keluarga: tutup bulan tanpa gelas minus + level keluarga.
class _MissionCard extends StatelessWidget {
  const _MissionCard({
    required this.mission,
    required this.level,
    required this.monthName,
    required this.owner,
  });

  /// "Keluarga" atau "Pribadi" (dompet terbuka).
  final String owner;
  final MonthlyMission mission;
  final int? level;
  final String monthName;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    return Container(
      key: const Key('misi-bulanan'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1)),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.star_rounded, color: t.gold, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    style: const TextStyle(fontSize: 12),
                    children: [
                      TextSpan(
                        text: 'Misi $monthName: ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const TextSpan(text: 'tutup bulan tanpa gelas minus'),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: mission.progress,
                    minHeight: 5,
                    backgroundColor: t.divider,
                    color: t.amberText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${mission.safe}/${mission.total} aman',
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              if (level != null)
                Text(
                  '$owner Lv $level',
                  key: const Key('level-keluarga'),
                  style: TextStyle(fontSize: 10, color: t.label),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PourLine extends StatelessWidget {
  const _PourLine({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        height: 4,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      );
}

/// Sheet asal-usul Total kas (sejak awal pemakaian kantong).
Future<void> _openTotalKas(
  BuildContext context,
  WidgetRef ref,
  PocketBalances b,
  List<PocketEntry> list,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final TotalKasActivity act;
  // Provider autoDispose: tahan dengan listener selama menunggu, supaya
  // tidak dibuang saat masih loading.
  final sub = ref.listenManual(totalKasActivityProvider.future, (_, __) {});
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
            t.type == TransactionType.inFlow ? t.amount : -t.amount,
          ),
      ],
      onOpenTransactions: () => openTransactionsWithFilter(ref),
    ),
  );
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
