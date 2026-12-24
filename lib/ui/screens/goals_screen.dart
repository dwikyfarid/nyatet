// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/goal_math.dart';
import '../../domain/pocket/pocket_id.dart';
import '../../domain/pocket/pocket_repository.dart';
import '../../domain/wishlist_math.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/date_field.dart';
import '../v2/number_source_sheet.dart';
import '../v2/state_views.dart';
import '../v2/svg_path.dart';
import '../v2/tetes_style.dart';
import '../v2/tx_avatar.dart';
import '../widgets/kamus_button.dart';
import '../widgets/hold_button.dart';
import '../widgets/pocket_glass.dart' show glassAmount;
import '../widgets/quick_record.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/transaction_detail.dart';
import '../widgets/vessel.dart';
import 'wish_form_screen.dart';

/// Persen terkumpul; 100% hanya bila benar-benar tercapai.
String _percent(GoalProgress p) =>
    p.achieved ? '100%' : '${(p.ratio * 100).round().clamp(0, 99)}%';

Vessel _vesselOf(GoalProgress p) => Vessel.forName(p.goal.name, wish: true);

TimbaCountdown? _countdown(GoalProgress p) => p.achieved
    ? null
    : timbaCountdown(
        remaining: p.remaining,
        rhythm: TimbaRhythm.parse(p.goal.rhythm),
        rhythmAmount: p.goal.rhythmAmount,
        monthlyAllocation: p.monthlyAllocation,
      );

Future<void> _openForm(BuildContext context, {Goal? goal, String? name}) =>
    Navigator.of(context).push(
      tetesRoute<void>(context, WishFormScreen(goal: goal, name: name)),
    );

/// L5 — Wishlist (F10) gaya Tetes: tiap impian = wadah yang ditimba sedikit
/// demi sedikit. Menambah dan mengubah hanya untuk admin.
class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    final isAdmin = ref.watch(sessionProvider).isAdmin;
    final awake = ref.watch(homeTabProvider) == 3;

    return TetesPage(
      body: Builder(
        builder: (context) => goals.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: NyatetErrorSection(
                message: 'Wishlist gagal dimuat',
                onRetry: () => ref.invalidate(goalsProvider),
              ),
            ),
          ),
          data: (list) => list.isEmpty
              ? _EmptyWishlist(
                  awake: awake,
                  onAdd: isAdmin
                      ? (example) => _openForm(context, name: example)
                      : null,
                )
              : ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    SkyHeader(
                      title: SkyHeader.heading('Wishlist'),
                      awake: awake,
                      actions: [
                        if (isAdmin)
                          IconButton(
                            tooltip: 'Tambah impian',
                            color: Colors.white,
                            onPressed: () => _openForm(context),
                            icon: const Icon(Icons.add_rounded, size: 28),
                          ),
                        const KamusButton(),
                      ],
                      child: _Total(goals: list),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      child: Column(
                        spacing: 12,
                        children: [
                          for (final p in GoalMath.sortForDisplay(list))
                            _WishCard(progress: p),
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

/// Total terkumpul dari semua impian; ketuk = rinciannya.
class _Total extends StatelessWidget {
  const _Total({required this.goals});

  final List<GoalProgress> goals;

  @override
  Widget build(BuildContext context) {
    final collected = goals.fold<double>(0, (a, g) => a + g.collected);
    final target = goals.fold<double>(0, (a, g) => a + g.goal.targetAmount);
    return InkWell(
      key: const Key('goals-summary'),
      onTap: () => showNumberSourceSheet(
        context,
        NumberSourceData(
          title: 'Terkumpul',
          periodLabel: 'semua impian',
          value: collected,
          formulaLines: [for (final g in goals) (g.goal.name, g.collected)],
          count: goals.length,
          unit: 'impian',
          rangeLabel: 'target ${formatRupiah(target)}',
          topRows: const [],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Terkumpul', style: TetesStyle.body(15, color: Colors.white)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatRupiah(collected),
              style: TetesStyle.title(34, color: Colors.white, height: 1.15),
            ),
          ),
          Text(
            'dari ${formatRupiah(target)}',
            style: TetesStyle.body(14, color: TetesStyle.onSky),
          ),
        ],
      ),
    );
  }
}

class _WishCard extends StatelessWidget {
  const _WishCard({required this.progress});

  final GoalProgress progress;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final v = _vesselOf(p);
    return Material(
      color: v.soft,
      borderRadius: BorderRadius.circular(30),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('goal-${p.goal.id}'),
        onTap: () => Navigator.of(context)
            .push(tetesRoute(context, GoalDetailScreen(goalId: p.goal.id))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Row(
            children: [
              ExcludeSemantics(
                child: VesselIcon(
                  v,
                  size: 88,
                  level: p.ratio,
                  face: p.achieved ? VesselFace.senang : VesselFace.biasa,
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.goal.name, style: TetesStyle.title(19)),
                    Text(
                      _percent(p),
                      key: Key('goal-percent-${p.goal.id}'),
                      style: TetesStyle.title(28, height: 1.15),
                    ),
                    Text(
                      p.achieved
                          ? 'Tercapai!'
                          : 'Kurang ${formatRupiah(p.remaining)}',
                      style: TetesStyle.body(14),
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

/// Detail impian: wadah besar, tombol timba, kalender, dan riwayat.
class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({super.key, required this.goalId});

  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref
        .watch(goalsProvider)
        .value
        ?.where((p) => p.goal.id == goalId)
        .firstOrNull;
    if (p == null) {
      return const TetesPage(body: Center(child: CircularProgressIndicator()));
    }
    final now = ref.watch(nowProvider)();
    final id = GoalPocket(goalId);
    final txns = ref.watch(goalHistoryProvider(goalId));
    // Saldo awal otomatis = setoran lama yang sudah tampil sebagai transaksi.
    final moves = [
      for (final a in ref.watch(pocketActivityProvider(id)).value ??
          const <PocketActivity>[])
        if (a.move case final m?)
          if (m.memberEmail != PocketRepository.systemActor) m,
    ];
    final fills = [
      for (final t in txns.value ?? const <Transaction>[])
        if (t.type == TransactionType.goalDeposit) t.date,
      for (final m in moves)
        if (m.toPocket == id.encode()) m.date,
    ];
    final v = _vesselOf(p);
    return TetesPage(
      top: v.soft,
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.zero,
          children: [
            _DetailHeader(
                progress: p, vessel: v, now: now, cheer: fills.length),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Amounts(progress: p, now: now),
                  _TimbaButton(progress: p),
                  const SizedBox(height: 24),
                  _TimbaCalendar(fills: fills, now: now),
                  const SizedBox(height: 24),
                  Text('Riwayat', style: TetesStyle.title(20)),
                  const SizedBox(height: 4),
                  txns.when(
                    loading: () => const NyatetSkeletonCard(height: 120),
                    error: (e, _) => NyatetErrorSection(
                      message: 'Riwayat gagal dimuat',
                      onRetry: () => ref.invalidate(goalHistoryProvider),
                    ),
                    data: (rows) =>
                        _History(txns: rows, moves: moves, pocket: id.encode()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailHeader extends ConsumerWidget {
  const _DetailHeader({
    required this.progress,
    required this.vessel,
    required this.now,
    required this.cheer,
  });

  final GoalProgress progress;
  final Vessel vessel;
  final DateTime now;
  final int cheer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = progress;
    final finish = p.goal.dueDate ?? _countdown(p)?.finishMonth(now);
    return ColoredBox(
      color: vessel.soft,
      child: Stack(
        children: [
          const Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            height: 22,
            child: WaveEdge(),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
                child: Row(
                  children: [
                    const BackButton(),
                    Expanded(
                      child: Text(
                        p.goal.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TetesStyle.title(24),
                      ),
                    ),
                    if (ref.watch(sessionProvider).isAdmin)
                      IconButton(
                        tooltip: 'Ubah impian',
                        onPressed: () => _openForm(context, goal: p.goal),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 34),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ExcludeSemantics(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: p.ratio),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 800),
                        curve: Curves.easeOut,
                        builder: (context, level, _) => VesselIcon(
                          vessel,
                          size: 176,
                          level: level,
                          face:
                              p.achieved ? VesselFace.senang : VesselFace.biasa,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _percent(p),
                              key: Key('goal-percent-${p.goal.id}'),
                              style: TetesStyle.title(46, height: 1.05),
                            ),
                          ),
                          Text(
                            p.achieved
                                ? 'Tercapai!'
                                : finish == null
                                    ? 'tanpa tenggat'
                                    : NyatetDateField.monthLabel(finish),
                            key: Key('goal-due-${p.goal.id}'),
                            style: TetesStyle.body(15),
                          ),
                          const SizedBox(height: 14),
                          Tetes(
                            mood: p.achieved
                                ? TetesMood.girang
                                : TetesMood.senang,
                            width: 78,
                            cheer: cheer,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Amounts extends StatelessWidget {
  const _Amounts({required this.progress, required this.now});

  final GoalProgress progress;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final perMonth = GoalMath.neededPerMonth(
        remaining: p.remaining, due: p.goal.dueDate, now: now);
    final countdown = _countdown(p);
    final note = TetesStyle.body(15, color: TetesStyle.grey);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(formatRupiah(p.collected), style: TetesStyle.title(26)),
        ),
        Text(
          p.achieved
              ? 'dari ${formatRupiah(p.goal.targetAmount)}'
              : 'Kurang ${formatRupiah(p.remaining)} dari '
                  '${formatRupiah(p.goal.targetAmount)}',
          key: Key('goal-need-${p.goal.id}'),
          style: note,
        ),
        if (countdown != null)
          Text(countdown.text,
              key: Key('goal-countdown-${p.goal.id}'), style: note),
        if (perMonth != null)
          Text(
            'Perlu ${formatRupiah(perMonth)} per bulan',
            key: Key('goal-per-month-${p.goal.id}'),
            style: note,
          ),
      ],
    );
  }
}

/// Tahan untuk menuang satu kali timba dari Belum dibagi. Hanya untuk yang
/// boleh mengatur gelas, dan hanya bila nominal timbanya sudah ditentukan.
class _TimbaButton extends ConsumerWidget {
  const _TimbaButton({required this.progress});

  final GoalProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = progress;
    final each =
        p.goal.rhythmAmount > 0 ? p.goal.rhythmAmount : p.monthlyAllocation;
    final started = ref.watch(cutoverProvider).value != null;
    final free = ref.watch(pocketBalancesProvider).value?.unallocated;
    if (p.achieved ||
        each <= 0 ||
        !started ||
        free == null ||
        !ref.watch(canManagePocketsProvider)) {
      return const SizedBox.shrink();
    }
    final amount = each < p.remaining ? each : p.remaining;
    final enough = free + 0.005 >= amount;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: enough
          ? HoldButton(
              key: const Key('wish-timba'),
              semanticLabel: 'Tahan untuk timba ${formatRupiah(amount)}',
              color: TetesStyle.gold,
              fillColor: TetesStyle.goldDeep,
              radius: 28,
              minHeight: 56,
              onShortTap: () =>
                  QuickRecorder.of(context).hint('Tahan sebentar untuk timba'),
              onHeld: () => QuickRecorder.of(context).pour(
                PocketEntry(
                  id: GoalPocket(p.goal.id),
                  name: p.goal.name,
                  balance: p.collected,
                  monthAllocation: p.monthlyAllocation,
                ),
                amount,
              ),
              child: Text(
                'Tahan untuk timba ${glassAmount(amount)}',
                style: TetesStyle.title(18, color: TetesStyle.ink),
              ),
            )
          : Container(
              key: const Key('wish-timba-kurang'),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: TetesStyle.cream,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(
                'Belum dibagi tinggal ${formatRupiah(free < 0 ? 0 : free)}, '
                'belum cukup untuk timba ${glassAmount(amount)}.',
                style: TetesStyle.body(15),
              ),
            ),
    );
  }
}

/// Kalender timba bulanan: tetes emas = terisi, kosong bergaris = terlewat,
/// garis emas = bulan ini, abu = nanti.
class _TimbaCalendar extends StatelessWidget {
  const _TimbaCalendar({required this.fills, required this.now});

  final List<DateTime> fills;
  final DateTime now;

  static const int _shown = 6;

  @override
  Widget build(BuildContext context) {
    final past = timbaCalendar(fills: fills, now: now, monthsAhead: 0);
    final months = [
      ...past,
      for (var i = 1; past.length + i <= _shown; i++)
        TimbaMonth(DateTime(now.year, now.month + i), TimbaState.nanti),
    ];
    final streak = timbaStreak(past);
    final pending = past.last.state == TimbaState.sekarang;
    return Column(
      key: const Key('wish-calendar'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Kalender timba', style: TetesStyle.title(20)),
            ),
            Text(
              streak > 0
                  ? 'Beruntun $streak bulan'
                  : pending
                      ? 'Bulan ini belum'
                      : '',
              key: const Key('wish-streak'),
              style: TetesStyle.body(14, color: TetesStyle.grey),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final m in months) Expanded(child: _Drop(month: m)),
          ],
        ),
      ],
    );
  }
}

class _Drop extends StatelessWidget {
  const _Drop({required this.month});

  final TimbaMonth month;

  @override
  Widget build(BuildContext context) {
    final (fill, line, icon, label) = switch (month.state) {
      TimbaState.terisi || TimbaState.sekarangTerisi => (
          TetesStyle.gold,
          TetesStyle.gold,
          Icons.check_rounded,
          'terisi'
        ),
      TimbaState.terlewat => (
          Colors.white,
          const Color(0xFF9C2A23),
          Icons.close_rounded,
          'terlewat'
        ),
      TimbaState.sekarang => (
          TetesStyle.cream,
          TetesStyle.goldDeep,
          null,
          'bulan ini, belum'
        ),
      TimbaState.nanti => (TetesStyle.line, TetesStyle.line, null, 'nanti'),
    };
    final name = kBulanPendek[month.month.month - 1];
    return Semantics(
      label: '$name: $label',
      excludeSemantics: true,
      child: Column(
        children: [
          CustomPaint(
            size: const Size(34, 44),
            painter: _DropPainter(fill, line),
            child: SizedBox(
              width: 34,
              height: 44,
              child: Align(
                alignment: const Alignment(0, 0.5),
                child: icon == null
                    ? null
                    : Icon(icon,
                        size: 20,
                        color: icon == Icons.check_rounded
                            ? TetesStyle.ink
                            : line),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(name, maxLines: 1, style: TetesStyle.body(14, heavy: true)),
        ],
      ),
    );
  }
}

class _DropPainter extends CustomPainter {
  const _DropPainter(this.fill, this.line);

  final Color fill;
  final Color line;

  static final Path _path =
      svgPath('M17 2 C17 2 3 18 3 28 C3 37 9 42 17 42 C25 42 31 37 31 28 '
          'C31 18 17 2 17 2Z');

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..drawPath(_path, Paint()..color = fill)
    ..drawPath(
      _path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

  @override
  bool shouldRepaint(_DropPainter o) => o.fill != fill || o.line != line;
}

/// Setoran lama, timba lewat gelas, dan belanja dari impian ini, terbaru
/// dulu. Baris transaksi membuka detailnya.
class _History extends ConsumerWidget {
  const _History({
    required this.txns,
    required this.moves,
    required this.pocket,
  });

  final List<Transaction> txns;
  final List<PocketMove> moves;
  final String pocket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(memberNamesProvider).value ?? const {};
    String who(DateTime at, String email) =>
        '${formatTanggal(at)}, ${memberLabel(names, email)}';
    final rows = <(DateTime, Widget)>[
      for (final t in txns)
        (
          t.date,
          _HistoryRow(
            key: Key('goal-history-${t.id}'),
            title: t.type == TransactionType.outFlow
                ? t.merchant ?? 'Dibelanjakan'
                : t.type == TransactionType.goalDeposit
                    ? 'Setoran'
                    : 'Diambil',
            detail: who(t.date, t.memberEmail),
            // Dilihat dari impian: setoran menambah, sisanya mengurangi.
            amount:
                t.type == TransactionType.goalDeposit ? t.amount : -t.amount,
            onTap: () => showTransactionDetail(context, ref, t),
          ),
        ),
      for (final m in moves)
        (
          m.date,
          _HistoryRow(
            key: Key('goal-move-${m.id}'),
            title: m.toPocket == pocket ? 'Ditimba' : 'Diambil',
            detail: who(m.date, m.memberEmail),
            amount: m.toPocket == pocket ? m.amount : -m.amount,
          ),
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text('Belum ada timba',
            style: TetesStyle.body(15, color: TetesStyle.grey)),
      );
    }
    return Column(children: [for (final r in rows) r.$2]);
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    super.key,
    required this.title,
    required this.detail,
    required this.amount,
    this.onTap,
  });

  final String title;
  final String detail;

  /// Bertanda, dari sisi impian.
  final double amount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border:
                Border(bottom: BorderSide(color: TetesStyle.line, width: 2)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TetesStyle.body(16, heavy: true)),
                    Text(detail,
                        style: TetesStyle.body(14, color: TetesStyle.grey)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${amount < 0 ? '−' : '+'}${formatRupiah(amount.abs())}',
                style: TetesStyle.title(
                  17,
                  color: amountColor(amount < 0
                      ? TransactionType.outFlow
                      : TransactionType.inFlow),
                ),
              ),
            ],
          ),
        ),
      );
}

/// Belum ada impian: ajakan menulis yang pertama.
class _EmptyWishlist extends StatelessWidget {
  const _EmptyWishlist({required this.onAdd, required this.awake});

  /// Null untuk anggota (hanya admin yang boleh menambah impian).
  final void Function(String? example)? onAdd;
  final bool awake;

  @override
  Widget build(BuildContext context) => ListView(
        key: const Key('wish-empty'),
        padding: EdgeInsets.zero,
        children: [
          ColoredBox(
            color: SkyColors.of(context).sky,
            child: Stack(
              children: [
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: -1,
                  height: 22,
                  child: WaveEdge(),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
                      child: Row(
                        children: [
                          Expanded(child: SkyHeader.heading('Wishlist')),
                          const KamusButton(),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 56),
                      child: Center(
                        child: Tetes(
                          mood: TetesMood.senang,
                          width: 156,
                          awake: awake,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Mau nabung buat apa?',
                  textAlign: TextAlign.center,
                  style: TetesStyle.title(27),
                ),
                const SizedBox(height: 6),
                Text(
                  onAdd == null
                      ? 'Admin keluarga yang menulis impian.'
                      : 'Tulis impian, lalu timba sedikit-sedikit.',
                  textAlign: TextAlign.center,
                  style: TetesStyle.body(16, color: TetesStyle.grey),
                ),
                if (onAdd case final add?) ...[
                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('wish-add'),
                    style: tetesPill(TetesStyle.gold, TetesStyle.ink),
                    onPressed: () => add(null),
                    child: const Text('Tulis impian'),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
}
