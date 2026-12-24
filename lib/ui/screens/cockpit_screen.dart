// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/daily_allowance.dart';
import '../../domain/gamification.dart';
import '../../domain/report_service.dart';
import '../../domain/pocket/pocket_id.dart';
import '../../domain/pocket/pocket_ledger.dart';
import '../format.dart';
import '../onboarding/auto_capture_banner.dart';
import '../providers.dart';
import 'allocation_screen.dart';
import '../v2/date_field.dart';
import '../v2/number_source_sheet.dart';
import '../v2/tetes_style.dart';
import '../widgets/beranda_hero.dart';
import '../widgets/pocket_glass.dart';
import '../widgets/quick_record.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/wallet_widgets.dart';
import 'split_screen.dart';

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

    final Widget wallet = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (cutover) {
        // Dompet Pribadi belum dimulai: ketik uang sekarang.
        AsyncData(value: null) when private => [
            const SizedBox(height: 12),
            const StartPrivateWallet(),
          ],
        AsyncData() when private => [
            _MonthRow(month: month, showAlloc: showAlloc),
            const _PocketHome(),
            const SizedBox(height: 12),
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: AllowanceButton(),
            ),
          ],
        // Sebelum setup kantong: cockpit lama tanpa perubahan.
        // Setelah setup: anak tanpa sakelar tetap melihat ringkasan lama
        // miliknya (D-03), bukan layar kosong.
        AsyncData(value: final start) => [
            _MonthRow(month: month, showAlloc: showAlloc),
            if (start != null && showAlloc) const _PocketHome() else ...legacy,
          ],
        // hasError juga benar saat Riverpod mengulang (loading + error).
        _ when cutover.hasError => [
            _ErrorBanner(message: '${cutover.error}'),
          ],
        _ => [const _SkeletonCard()],
      },
    );

    return TetesPage(
      body: RefreshIndicator(
        onRefresh: () async => ref.refreshMoneyProviders(),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _HomeHero(
              pockets: cutover.value != null && (private || showAlloc),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Izin notifikasi ditolak/dicabut: satu baris,
                  // ketuk → Pengaturan.
                  const AutoCaptureBanner(),
                  const FrequentSection(),
                  wallet,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bulan yang ditampilkan (ketuk = ganti) dan pintu mode "Atur".
class _MonthRow extends ConsumerWidget {
  const _MonthRow({required this.month, required this.showAlloc});

  final DateTime month;
  final bool showAlloc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thisYear = month.year == ref.watch(nowProvider)().year;
    final label = monthLabel(month);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: NyatetDateField(
                label: 'Bulan',
                value: month,
                monthOnly: true,
                onPicked: (picked) => ref
                    .read(selectedMonthProvider.notifier)
                    .state = ReportService.monthKey(picked),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          thisYear ? label.split(' ').first : label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TetesStyle.title(20),
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down_rounded),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Tema air: Alokasi digabung ke Beranda sebagai mode "Atur".
          if (showAlloc)
            TextButton(
              key: const Key('atur-gelas'),
              onPressed: () => openAturGelas(context),
              child: const Text('Atur'),
            ),
        ],
      ),
    );
  }
}

/// Kepala Beranda: draf di balon ucapan, jatah hari ini, Belum dibagi.
/// [pockets] = role ini boleh melihat gelas dan gelasnya sudah disiapkan.
class _HomeHero extends ConsumerWidget {
  const _HomeHero({required this.pockets});

  final bool pockets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final private = ref.watch(privateWalletProvider);
    final pending = ref.watch(pendingDraftsProvider);
    final drafts =
        private ? const <TransactionDraft>[] : pending.value ?? const [];
    final daily = pockets ? ref.watch(dailyAllowanceProvider).value : null;
    final allowance = daily?.allowance;
    final balances = pockets ? ref.watch(pocketBalancesProvider).value : null;

    return BerandaHero(
      bubble: switch (drafts) {
        [final draft, ...] => DraftBubble(draft: draft),
        // Kepala pendek (gelas belum ada): tanpa Tetes, tanpa ucapan.
        _ when !pockets => null,
        _ when private => const BubbleText('Cuma kamu yang lihat.'),
        _ when pending.hasError =>
          BubbleText('Draf belum bisa dimuat: ${pending.error}'),
        _ when pending.hasValue => const BubbleText('Semua sudah dicatat!'),
        _ => const SizedBox.shrink(),
      },
      underBubble: drafts.length < 2
          ? null
          : Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => openDraftQueue(context),
                child: Text('${drafts.length - 1} draf lagi ›'),
              ),
            ),
      tetes: pockets
          ? HomeTetes(
              mood:
                  allowance?.low ?? false ? TetesMood.cemas : TetesMood.senang,
            )
          : null,
      main: daily == null ? null : _DailyAllowance(daily: daily),
      footer: balances == null ? null : _Unallocated(balances: balances),
      water: allowance?.ratio ?? 0.5,
    );
  }
}

/// "Jatah hari ini"; ketuk = rumusnya.
class _DailyAllowance extends ConsumerWidget {
  const _DailyAllowance({required this.daily});

  final ({DailyAllowance allowance, int count, List<Transaction> rows}) daily;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = daily.allowance;
    return InkWell(
      key: const Key('jatah-hari-ini'),
      onTap: () => unawaited(showNumberSourceSheet(
        context,
        NumberSourceData(
          title: 'Jatah hari ini',
          periodLabel: a.daysLeft == 1
              ? 'hari terakhir bulan ini'
              : '${a.daysLeft} hari lagi',
          value: a.left,
          formulaLines: [
            for (final g in a.glasses) (g.name, g.balance),
            if (a.spentToday > 0) ('Sudah keluar hari ini', a.spentToday),
            ('Dibagi ${a.daysLeft} hari', a.perDay.floorToDouble()),
            if (a.spentToday > 0) ('Dikurangi keluar hari ini', -a.spentToday),
          ],
          count: daily.count,
          rangeLabel: 'hari ini',
          topRows: [
            for (final t in daily.rows.take(5))
              (t.merchant ?? t.note ?? 'Transaksi', -t.amount),
          ],
          onOpenTransactions: () => openTransactionsWithFilter(
            ref,
            type: TransactionType.outFlow,
          ),
        ),
      )),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Jatah hari ini', style: TetesStyle.body(15)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatRupiah(a.left),
              key: const Key('jatah-amount'),
              maxLines: 1,
              style: TetesStyle.title(38,
                  height: 1.15, color: a.left < 0 ? _minusOnSky : null),
            ),
          ),
        ],
      ),
    );
  }
}

/// Merah muda yang terbaca di atas air gelap.
const Color _minusOnSky = Color(0xFFFFC9C2);

/// "Belum dibagi" di atas air gelap, dengan tombol Bagi (admin).
class _Unallocated extends ConsumerWidget {
  const _Unallocated({required this.balances});

  final PocketBalances balances;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = balances;
    final entries =
        ref.watch(pocketEntriesProvider).value ?? const <PocketEntry>[];
    final isAdmin = ref.watch(canManagePocketsProvider);
    // Minus: kantong mengambil lebih dari kas; perlu dipindah balik.
    final minus = b.unallocated < -0.005;
    final VoidCallback act = minus
        ? () => _moveFromPocket(context, ref, entries)
        : () => openSplit(context, ref);
    return Row(
      children: [
        Expanded(
          child: InkWell(
            key: const Key('belum-dibagi'),
            onTap:
                isAdmin ? act : () => _openTotalKas(context, ref, b, entries),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  minus ? 'Belum dibagi, minus' : 'Belum dibagi',
                  style: TetesStyle.body(14, color: TetesStyle.onSky),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatRupiah(b.unallocated),
                    key: const Key('belum-dibagi-amount'),
                    style:
                        TetesStyle.title(20, color: minus ? _minusOnSky : null),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (isAdmin && b.unallocated.abs() > 0.005)
          FilledButton(
            key: Key(minus ? 'pindahkan' : 'bagi'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: SkyColors.of(context).deep,
              minimumSize: const Size(48, 48),
            ),
            onPressed: act,
            child: Text(minus ? 'Pindahkan' : 'Bagi'),
          ),
      ],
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
                                Expanded(child: Text(nameFor(b.categoryId))),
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

/// Gelas-gelas, angka bulan ini, dan misi. Hanya dirender bila role boleh
/// melihatnya (admin, atau anak dengan sakelar aktif).
class _PocketHome extends ConsumerWidget {
  const _PocketHome();

  static const int _columns = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(pocketBalancesProvider);
    final entries = ref.watch(pocketEntriesProvider);
    final spend = ref.watch(categorySpendProvider).value ?? const {};
    final keluar = ref.watch(cashSummaryProvider).value?.terpakai;
    final game = ref.watch(gamificationProvider).value;
    return balances.when(
      loading: () => const _SkeletonCard(),
      error: (e, _) => _ErrorBanner(message: '$e'),
      data: (b) {
        // Nilai lama dipertahankan selama memuat ulang, supaya gelas tidak
        // dibangun ulang dan perubahannya bisa dianimasikan.
        final list = entries.value ?? const <PocketEntry>[];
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
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Belum ada gelas', textAlign: TextAlign.center),
              )
            else
              LayoutBuilder(
                builder: (context, c) => Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in list)
                      SizedBox(
                        width: (c.maxWidth - 6 * (_columns - 1)) / _columns,
                        child: PocketGlassTile(
                          // Dompet ikut di kunci: ganti dompet bukan
                          // "isi bertambah".
                          key: ValueKey((e.isPrivate, e.id)),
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
                          look: e.id is CategoryPocket
                              ? ref.watch(glassLooksProvider).glass(e.name)
                              : null,
                          onTap: () => openGlass(context, e),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            IntrinsicHeight(
                child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                if (keluar != null)
                  Expanded(
                    child: _NumberTile(
                      key: const Key('keluar-bulan-ini'),
                      label: 'Keluar bulan ini',
                      value: keluar,
                      onTap: () => openTransactionsWithFilter(
                        ref,
                        type: TransactionType.outFlow,
                      ),
                    ),
                  ),
                Expanded(
                  child: _NumberTile(
                    key: const Key('total-kas-tap'),
                    label: 'Total kas',
                    value: b.totalKas,
                    onTap: () => _openTotalKas(context, ref, b, list),
                  ),
                ),
              ],
            )),
            if (mission.total > 0) ...[
              const SizedBox(height: 10),
              _MissionCard(
                mission: mission,
                level: game?.level,
                owner:
                    ref.watch(privateWalletProvider) ? 'Pribadi' : 'Keluarga',
                monthName: _monthShort(
                  DateTime.parse('${ref.watch(selectedMonthProvider)}-01'),
                ).split(' ').first,
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Satu angka di kotak krem; ketuk = asalnya.
class _NumberTile extends StatelessWidget {
  const _NumberTile({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final double value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: TetesStyle.cream,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(formatRupiah(value), style: TetesStyle.title(20)),
                ),
              ],
            ),
          ),
        ),
      );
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
    return Container(
      key: const Key('misi-bulanan'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: TetesStyle.line,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          const Icon(Icons.star_rounded, color: TetesStyle.goldDeep, size: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    style: TetesStyle.body(13),
                    children: [
                      TextSpan(
                        text: 'Misi $monthName: ',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const TextSpan(text: 'tutup bulan tanpa gelas minus'),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: mission.progress,
                    minHeight: 8,
                    backgroundColor: Colors.white,
                    color: TetesStyle.goldDeep,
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
                style: TetesStyle.title(15),
              ),
              if (level != null)
                Text(
                  '$owner Lv $level',
                  key: const Key('level-keluarga'),
                  style: TetesStyle.body(12, color: TetesStyle.grey),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Membuka asal Total kas dari layar lain (Kamus Tetes).
Future<void> showTotalKas(BuildContext context, WidgetRef ref) async {
  final sub = ref.listenManual(pocketBalancesProvider.future, (_, __) {});
  final list = ref.listenManual(pocketEntriesProvider.future, (_, __) {});
  try {
    final balances = await sub.read();
    final entries = await list.read();
    if (!context.mounted) return;
    await _openTotalKas(context, ref, balances, entries);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Total kas belum bisa dibuka. Coba lagi.'),
    ));
  } finally {
    sub.close();
    list.close();
  }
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
      onOpenTransactions: () {
        openTransactionsWithFilter(ref);
        // Dari Kamus Tetes, layar kamusnya ikut ditutup.
        Navigator.of(context).popUntil((r) => r.isFirst);
      },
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
