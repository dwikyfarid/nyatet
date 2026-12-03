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

/// L5 — Tujuan dana (F10). Progres selalu persen + nominal + status eksplisit.
/// Setoran boleh dilakukan anggota (D-20); pembuatan tujuan hanya admin.
class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    final session = ref.watch(sessionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tujuan'),
        actions: [
          if (session.isAdmin)
            IconButton(
              tooltip: 'Buat tujuan',
              onPressed: () => _createGoal(context, ref),
              icon: const Icon(Icons.add),
            ),
        ],
      ),
      body: goals.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Gagal memuat tujuan: $e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Belum ada tujuan'),
                  const SizedBox(height: 12),
                  if (session.isAdmin)
                    FilledButton.icon(
                      onPressed: () => _createGoal(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text('Buat tujuan'),
                    ),
                ],
              ),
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

  Future<void> _createGoal(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final target = TextEditingController();
    final monthly = TextEditingController();
    var step = 0;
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
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nama tujuan'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: target,
                    keyboardType: TextInputType.number,
                    inputFormatters: [RupiahInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Target dana',
                      prefixText: 'Rp ',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Pakai tenggat'),
                    value: due != null,
                    onChanged: (v) => setState(() => due = v
                        ? DateTime(
                            DateTime.now().year, DateTime.now().month + 6)
                        : null),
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
                  TextField(
                    controller: monthly,
                    keyboardType: TextInputType.number,
                    inputFormatters: [RupiahInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Alokasi per bulan',
                      prefixText: 'Rp ',
                    ),
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Nama: ${name.text}'),
                      Text('Target: ${formatRupiah(parseRupiah(target.text))}'),
                      Text(due == null
                          ? 'Tenggat: tanpa tenggat'
                          : 'Tenggat: ${NyatetDateField.monthLabel(due!)}'),
                      Text(
                        'Alokasi/bulan: ${formatRupiah(parseRupiah(monthly.text))}',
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
                                  name: name.text.trim(),
                                  targetAmount: parseRupiah(target.text),
                                  monthlyAllocation: parseRupiah(monthly.text),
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
                        child: Text(step < 2 ? 'Lanjut' : 'Buat tujuan'),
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
          const SnackBar(content: Text('Tujuan dibuat')),
        );
      }
    }
  }
}

/// Kartu ringkas: total terkumpul, total target, jumlah tujuan.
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
                Text('${goals.length} tujuan',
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
    final theme = Theme.of(context);
    final g = progress.goal;
    final policy = ref.watch(accessPolicyProvider);
    final canDeposit = policy.canDepositToGoal().allowed;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => GoalDetailScreen(goalId: g.id),
        )),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GoalHeader(progress: progress),
              // Tujuan tercapai tidak menerima setoran lagi (SPEC v2 §3.5).
              if (!progress.achieved && canDeposit) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    key: Key('goal-deposit-${g.id}'),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48)),
                    onPressed: () => _deposit(context, ref, progress),
                    child: Text(
                        '${typeMarker(TransactionType.goalDeposit)} Setor',
                        style: theme.textTheme.labelLarge),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deposit(
    BuildContext context,
    WidgetRef ref,
    GoalProgress progress,
  ) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Setor ke ${progress.goal.name}'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [RupiahInputFormatter()],
          decoration: const InputDecoration(
            labelText: 'Nominal setoran',
            prefixText: 'Rp ',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Simpan setoran'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(allocationRepositoryProvider).deposit(
            policy: ref.read(accessPolicyProvider),
            goalId: progress.goal.id,
            amount: parseRupiah(controller.text),
          );
      ref.invalidate(goalsProvider);
      ref.invalidate(cashSummaryProvider);
      ref.invalidate(visibleTransactionsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Setoran tersimpan — tercatat sebagai Disisihkan, bukan pengeluaran'),
          ),
        );
      }
    } on AllocationRuleViolation catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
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
        ],
      ],
    );
  }
}

/// Detail tujuan: kartu ringkas + riwayat setoran/penarikan. Ketuk baris →
/// Detail transaksi.
class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({super.key, required this.goalId});

  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    final history = ref.watch(goalHistoryProvider(goalId));
    final progress = goals.value?.where((p) => p.goal.id == goalId).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(progress?.goal.name ?? 'Tujuan')),
      body: progress == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: GoalHeader(progress: progress),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Riwayat', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                history.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Gagal memuat riwayat: $e'),
                  data: (rows) => rows.isEmpty
                      ? const Text('Belum ada setoran')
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
