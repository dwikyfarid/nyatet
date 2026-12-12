// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/goal_math.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/category_icon.dart';
import '../v2/date_field.dart';
import '../v2/tokens.dart';
import '../widgets/transaction_detail.dart';
import '../widgets/wish_jar.dart';
import '../../domain/wishlist_math.dart';
import '../../domain/pocket/pocket_id.dart';

/// L5 — Wishlist (F10, tema air 11 Des 2026): tiap impian = tempayan yang
/// ditimba sedikit demi sedikit. Progres selalu persen + nominal + status
/// eksplisit. Pembuatan hanya admin; uang masuk lewat Bagi (kantong).
class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    final session = ref.watch(sessionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Wishlist'),
        actions: [
          if (session.isAdmin)
            IconButton(
              tooltip: 'Tambah impian',
              onPressed: () => _createGoal(context, ref),
              icon: const Icon(Icons.add),
            ),
        ],
      ),
      body: goals.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Gagal memuat wishlist: $e')),
        data: (list) {
          if (list.isEmpty) {
            return _EmptyWishlist(
              onAdd: session.isAdmin
                  ? (example) => _createGoal(context, ref, name: example)
                  : null,
            );
          }
          final sorted = GoalMath.sortForDisplay(list);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _SummaryCard(goals: list),
              for (final p in sorted) ...[
                const SizedBox(height: 8),
                _GoalCard(progress: p),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _createGoal(
    BuildContext context,
    WidgetRef ref, {
    String? name,
  }) async {
    final nameField = TextEditingController(text: name);
    final target = TextEditingController();
    final monthly = TextEditingController();
    var step = 0;
    var rhythm = TimbaRhythm.monthly;
    DateTime? due;

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Langkah ${step + 1} dari 3',
                  style: Theme.of(ctx).textTheme.labelLarge,
                ),
                LinearProgressIndicator(value: (step + 1) / 3),
                const SizedBox(height: 16),
                if (step == 0) ...[
                  TextField(
                    controller: nameField,
                    decoration: const InputDecoration(labelText: 'Nama impian'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: target,
                    keyboardType: TextInputType.number,
                    inputFormatters: [RupiahInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Harga',
                      prefixText: 'Rp ',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Pakai tenggat'),
                    value: due != null,
                    onChanged: (v) => setState(() {
                      final now = ref.read(nowProvider)();
                      due = v ? DateTime(now.year, now.month + 6) : null;
                    }),
                  ),
                  if (due != null)
                    NyatetDateField(
                      label: 'Tenggat (bulan)',
                      value: due!,
                      monthOnly: true,
                      onPicked: (d) =>
                          setState(() => due = DateTime(d.year, d.month)),
                    ),
                ] else if (step == 1)
                  _RhythmStep(
                    rhythm: rhythm,
                    amount: monthly,
                    price: parseRupiah(target.text),
                    onRhythm: (r) => setState(() => rhythm = r),
                    onAmount: () => setState(() {}),
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Nama: ${nameField.text}'),
                      Text('Harga: ${formatRupiah(parseRupiah(target.text))}'),
                      Text(due == null
                          ? 'Tenggat: tanpa tenggat'
                          : 'Tenggat: ${NyatetDateField.monthLabel(due!)}'),
                      Text(
                        'Timba per ${rhythm.unit}: '
                        '${formatRupiah(parseRupiah(monthly.text))}',
                      ),
                    ],
                  ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (step > 0)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() => step--),
                          child: const Text('Kembali'),
                        ),
                      ),
                    if (step > 0) const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          if (step < 2) {
                            setState(() => step++);
                            return;
                          }
                          try {
                            await ref
                                .read(allocationRepositoryProvider)
                                .createGoal(
                                  policy: ref.read(accessPolicyProvider),
                                  name: nameField.text.trim(),
                                  targetAmount: parseRupiah(target.text),
                                  monthlyAllocation: rhythm.monthlyEquivalent(
                                      parseRupiah(monthly.text)),
                                  rhythm: rhythm.code,
                                  rhythmAmount: parseRupiah(monthly.text),
                                  dueDate: due,
                                );
                            if (ctx.mounted) Navigator.of(ctx).pop(true);
                          } on AllocationRuleViolation catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(e.message)));
                            }
                          }
                        },
                        child: Text(step < 2 ? 'Lanjut' : 'Simpan impian'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (created == true) {
      ref.invalidate(goalsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impian disimpan')),
        );
      }
    }
  }
}

/// Kartu ringkas: total terkumpul, total target, jumlah tujuan.
/// Langkah 2 form impian: pilih ritme timba + nominal per ritme.
class _RhythmStep extends StatelessWidget {
  const _RhythmStep({
    required this.rhythm,
    required this.amount,
    required this.price,
    required this.onRhythm,
    required this.onAmount,
  });

  final TimbaRhythm rhythm;
  final TextEditingController amount;
  final double price;
  final ValueChanged<TimbaRhythm> onRhythm;
  final VoidCallback onAmount;

  @override
  Widget build(BuildContext context) {
    final perPeriod = parseRupiah(amount.text);
    final countdown = timbaCountdown(
      remaining: price,
      rhythm: rhythm,
      rhythmAmount: perPeriod,
      monthlyAllocation: 0,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<TimbaRhythm>(
          key: const Key('wish-rhythm'),
          showSelectedIcon: false,
          segments: [
            for (final r in TimbaRhythm.values)
              ButtonSegment(value: r, label: Text(r.label)),
          ],
          selected: {rhythm},
          onSelectionChanged: (s) => onRhythm(s.first),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('wish-rhythm-amount'),
          controller: amount,
          keyboardType: TextInputType.number,
          inputFormatters: [RupiahInputFormatter()],
          onChanged: (_) => onAmount(),
          decoration: InputDecoration(
            labelText: 'Timba per ${rhythm.unit}',
            prefixText: 'Rp ',
          ),
        ),
        if (countdown != null) ...[
          const SizedBox(height: 8),
          Text(
            '${countdown.text}'
            '${rhythm == TimbaRhythm.monthly ? '' : ' · ≈ ${formatRupiah(rhythm.monthlyEquivalent(perPeriod))}/bulan'}',
            key: const Key('wish-rhythm-hint'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.goals});

  final List<GoalProgress> goals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = NyatetTokens.of(context);
    final collected = goals.fold<double>(0, (a, g) => a + g.collected);
    final target = goals.fold<double>(0, (a, g) => a + g.goal.targetAmount);
    return Card(
      key: const Key('goals-summary'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child:
                        Text('Terkumpul', style: theme.textTheme.bodyMedium)),
                Text('${goals.length} impian',
                    style: theme.textTheme.bodyMedium),
              ],
            ),
            Text(
              formatRupiah(collected),
              style: TextStyle(
                fontSize: t.heroSize,
                fontWeight: FontWeight.bold,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text('dari target ${formatRupiah(target)}',
                style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _GoalCard extends ConsumerWidget {
  const _GoalCard({required this.progress});

  final GoalProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = progress.goal;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => GoalDetailScreen(goalId: g.id),
        )),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WishJar(ratio: progress.ratio),
              const SizedBox(width: 14),
              Expanded(child: GoalHeader(progress: progress)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Isi kartu tujuan (nama, tenggat, terkumpul/target, %, bar, kurang/perlu).
/// Dipakai di daftar dan di atas detail tujuan.
class GoalHeader extends ConsumerWidget {
  const GoalHeader({super.key, required this.progress});

  final GoalProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final t = NyatetTokens.of(context);
    final g = progress.goal;
    final now = ref.watch(nowProvider)();
    final due = g.dueDate;
    final perMonth = GoalMath.neededPerMonth(
        remaining: progress.remaining, due: due, now: now);
    final percent = (progress.ratio * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(g.name, style: theme.textTheme.titleMedium)),
            const SizedBox(width: 8),
            Text(
              progress.achieved
                  ? '✓ tercapai'
                  : (due == null
                      ? 'tanpa tenggat'
                      : NyatetDateField.monthLabel(due)),
              key: Key('goal-due-${g.id}'),
              style: theme.textTheme.bodyMedium?.copyWith(color: t.label),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                '${formatRupiah(progress.collected)} / '
                '${formatRupiah(g.targetAmount)}',
                key: Key('goal-progress-${g.id}'),
              ),
            ),
            const SizedBox(width: 8),
            Text('$percent%', key: Key('goal-percent-${g.id}')),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: progress.ratio,
            minHeight: 8,
            color: t.primary,
            backgroundColor: t.divider,
          ),
        ),
        if (!progress.achieved) ...[
          const SizedBox(height: 6),
          Text(
            'Kurang ${formatRupiah(progress.remaining)}'
            '${perMonth == null ? '' : ' · perlu ${formatRupiah(perMonth)}/bln'}',
            key: Key('goal-need-${g.id}'),
            style: theme.textTheme.bodySmall,
          ),
          if (timbaCountdown(
            remaining: progress.remaining,
            rhythm: TimbaRhythm.parse(g.rhythm),
            rhythmAmount: g.rhythmAmount,
            monthlyAllocation: progress.monthlyAllocation,
          )
              case final countdown?)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${countdown.text} · Semangat!',
                key: Key('goal-countdown-${g.id}'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: t.deepWater,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// Detail tujuan: kartu ringkas + riwayat (termasuk pengeluaran dari kantong tujuan). Ketuk baris →
/// Detail transaksi.
class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({super.key, required this.goalId});

  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    final history = ref.watch(goalHistoryProvider(goalId));
    final progress = goals.value?.where((p) => p.goal.id == goalId).firstOrNull;
    final now = ref.watch(nowProvider)();
    final key = GoalPocket(goalId).encode();
    // Jadwal timba terisi = setoran lama (goal_deposit) + uang yang dituang
    // ke kantong wishlist ini.
    final fills = <DateTime>[
      ...?history.value
          ?.where((t) => t.type == TransactionType.goalDeposit)
          .map((t) => t.date),
      ...?ref
          .watch(pocketActivityProvider(GoalPocket(goalId)))
          .value
          ?.where((a) => a.move?.toPocket == key)
          .map((a) => a.when),
    ];
    final calendar = timbaCalendar(fills: fills, now: now);
    return Scaffold(
      appBar: AppBar(title: Text(progress?.goal.name ?? 'Wishlist')),
      body: progress == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        WishJar(
                          ratio: progress.ratio,
                          width: 96,
                          height: 124,
                          showPercent: true,
                        ),
                        const SizedBox(width: 14),
                        Expanded(child: GoalHeader(progress: progress)),
                      ],
                    ),
                  ),
                ),
                if (!progress.achieved) ...[
                  const SizedBox(height: 10),
                  _StreakBanner(calendar: calendar),
                ],
                const SizedBox(height: 10),
                _TimbaCalendar(calendar: calendar),
                const SizedBox(height: 16),
                Text('Riwayat', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                history.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Gagal memuat riwayat: $e'),
                  data: (rows) => rows.isEmpty
                      ? const Text('Belum ada riwayat')
                      : Column(
                          children: [
                            for (final txn in rows) _HistoryRow(txn: txn),
                          ],
                        ),
                ),
              ],
            ),
    );
  }
}

/// Pengingat timba bulan ini + beruntun (gamifikasi ringan, satu baris).
class _StreakBanner extends StatelessWidget {
  const _StreakBanner({required this.calendar});

  final List<TimbaMonth> calendar;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final streak = timbaStreak(calendar);
    final pending = calendar.any((m) => m.state == TimbaState.sekarang);
    final streakText = streak > 0 ? 'Beruntun $streak bulan' : null;
    final text = pending
        ? 'Bulan ini belum ditimba.'
            '${streakText == null ? '' : ' $streakText, jangan putus!'}'
        : (streakText == null
            ? 'Bulan ini sudah ditimba.'
            : 'Bulan ini sudah ditimba. $streakText!');
    return Container(
      key: const Key('wish-streak'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: pending ? t.amberBg : t.water,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: pending ? t.amberText : t.deepWater,
        ),
      ),
    );
  }
}

/// Kalender timba bulanan: terisi ✓, terlewat (putus-putus merah), bulan
/// ini (amber), nanti (abu).
class _TimbaCalendar extends StatelessWidget {
  const _TimbaCalendar({required this.calendar});

  final List<TimbaMonth> calendar;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final past = calendar.where((m) => m.state != TimbaState.nanti).toList();
    final filled = past.where((m) => m.filled).length;
    Widget dot(TimbaMonth m) {
      final (bg, border, fg, mark, label) = switch (m.state) {
        TimbaState.terisi || TimbaState.sekarangTerisi => (
            t.primary,
            null,
            Colors.white,
            '✓',
            'terisi'
          ),
        TimbaState.terlewat => (
            Colors.white,
            Border.all(color: t.redText, width: 1.5),
            t.redText,
            '',
            'terlewat'
          ),
        TimbaState.sekarang => (
            t.amberBg,
            Border.all(color: t.amberText, width: 2),
            t.amberText,
            '!',
            'bulan ini, belum'
          ),
        TimbaState.nanti => (t.navBg, null, t.label, '', 'nanti'),
      };
      final name = NyatetDateField.monthLabel(m.month).split(' ').first;
      return Semantics(
        label: '$name: $label',
        excludeSemantics: true,
        child: Column(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: border,
              ),
              child: Text(
                mark,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              name.substring(0, 3),
              style: TextStyle(fontSize: 10.5, color: t.label),
            ),
          ],
        ),
      );
    }

    return Card(
      key: const Key('wish-calendar'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Kalender timba · tiap bulan',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ),
                Text(
                  '$filled dari ${past.length} terisi',
                  style: TextStyle(fontSize: 11, color: t.label),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [for (final m in calendar) dot(m)],
            ),
          ],
        ),
      ),
    );
  }
}

/// Layar kosong Wishlist: menjelaskan fungsinya dalam 3 langkah.
class _EmptyWishlist extends StatelessWidget {
  const _EmptyWishlist({required this.onAdd});

  /// Null untuk anggota (hanya admin yang boleh menambah impian).
  final void Function(String? example)? onAdd;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    Widget step(int n, String title, String sub) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: t.water,
                child: Text(
                  '$n',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: t.deepWater,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w500)),
                    Text(sub, style: TextStyle(fontSize: 12, color: t.label)),
                  ],
                ),
              ),
            ],
          ),
        );
    return ListView(
      key: const Key('wish-empty'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const Center(
          child: WishJar(ratio: 0, width: 96, height: 124),
        ),
        const SizedBox(height: 14),
        const Text(
          'Sumurmu masih kosong',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          'Wishlist adalah tempat menabung untuk impian. Tulis barang '
          'impianmu, lalu timba sedikit demi sedikit sampai penuh.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: t.label, height: 1.45),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 2),
            child: Column(
              children: [
                step(1, 'Tulis impian & harganya',
                    'Contoh: Mobil baru Rp 250.000.000'),
                step(2, 'Tentukan timba per bulan',
                    'Nominal yang sanggup kamu sisihkan tiap bulan'),
                step(
                    3,
                    'Timba rutin sampai penuh',
                    'Kalender menandai bulan yang sudah terisi, dan hitung '
                        'mundurnya selalu terlihat'),
              ],
            ),
          ),
        ),
        if (onAdd != null) ...[
          const SizedBox(height: 14),
          Text('Mulai dari contoh',
              style: TextStyle(fontSize: 12, color: t.label)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in const ['Mobil baru', 'Rumah', 'Umroh', 'Laptop'])
                ActionChip(label: Text(e), onPressed: () => onAdd!(e)),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const Key('wish-add'),
            onPressed: () => onAdd!(null),
            icon: const Icon(Icons.add),
            label: const Text('Tambah impian'),
          ),
        ] else ...[
          const SizedBox(height: 14),
          Text(
            'Admin keluarga yang menambah impian.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: t.label),
          ),
        ],
      ],
    );
  }
}

class _HistoryRow extends ConsumerWidget {
  const _HistoryRow({required this.txn});

  final Transaction txn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return InkWell(
      key: Key('goal-history-${txn.id}'),
      onTap: () => showTransactionDetail(context, ref, txn),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(labelTipe(txn.type)),
                    Text(
                      '${formatTanggalWaktu(txn.date)} · ${txn.memberEmail}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text('${typeMarker(txn.type)} ${formatRupiah(txn.amount)}'),
            ],
          ),
        ),
      ),
    );
  }
}
