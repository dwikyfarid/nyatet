// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/daily_allowance.dart' show isDailyGlass;
import '../../domain/pocket/pocket_id.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/date_field.dart';
import '../v2/day_grouped_list.dart';
import '../v2/number_source_sheet.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../v2/tokens.dart';
import '../v2/tx_avatar.dart';
import '../widgets/pocket_glass.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';
import 'glass_form_screen.dart';
import 'split_screen.dart';
import 'transactions_screen.dart' show openQuickAdd;

/// Layer 3: isi satu gelas, lalu transaksi dan pemindahan yang menyentuhnya,
/// terbaru di atas.
class PocketDetailScreen extends ConsumerWidget {
  const PocketDetailScreen({super.key, required this.id, required this.name});

  final PocketId id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(pocketActivityProvider(id));
    final cats = {
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        c.id: c,
    };
    final names = ref.watch(memberNamesProvider).value ?? const {};
    final entries =
        ref.watch(pocketEntriesProvider).value ?? const <PocketEntry>[];
    final pockets = {for (final e in entries) e.id.encode(): e.name};
    final canManage = ref.watch(canManagePocketsProvider);
    final now = ref.watch(nowProvider)();
    final looks = ref.watch(glassLooksProvider);
    final glass = entries.where((e) => e.id == id).firstOrNull;
    final category =
        id is CategoryPocket ? cats[(id as CategoryPocket).categoryId] : null;
    // Nama terbaru: gelas bisa baru saja diganti namanya.
    final title = category?.name ?? glass?.name ?? name;
    final look = switch (id) {
      CategoryPocket() => looks.glass(title),
      GoalPocket() => GlassLooks.wish(title),
      Unallocated() => looks.txn(TransactionType.inFlow, null),
    };
    final free = ref.watch(pocketBalancesProvider).value?.unallocated;

    String pocketName(String raw) =>
        raw == 'unallocated' ? 'Belum dibagi' : (pockets[raw] ?? 'Gelas lama');

    return TetesPage(
      top: look.soft,
      body: Builder(
        builder: (context) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            _GlassHeader(
              title: title,
              look: look,
              id: id,
              balance: id is Unallocated ? free : glass?.balance,
              capacity: glass?.monthAllocation ?? 0,
              onEdit: canManage &&
                      category != null &&
                      !ref.watch(privateWalletProvider)
                  ? () => openGlassForm(context, category: category)
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                spacing: 8,
                children: [
                  if (category != null)
                    _Action(
                      icon: Icons.add_rounded,
                      label: 'Catat',
                      color: look.soft,
                      onTap: () =>
                          openQuickAdd(context, categoryId: category.id),
                    ),
                  if (canManage) ...[
                    if (id is! Unallocated)
                      _Action(
                        icon: Icons.download_rounded,
                        label: 'Isi',
                        color: look.soft,
                        onTap: () => openSplit(context, ref),
                      ),
                    _Action(
                      icon: Icons.swap_horiz_rounded,
                      label: id is Unallocated ? 'Bagi' : 'Pindahkan',
                      color: look.soft,
                      onTap: () => openSplit(context, ref,
                          from: id is Unallocated ? null : id),
                    ),
                  ],
                ],
              ),
            ),
            ...activity.when(
              loading: () => [const NyatetSkeletonCard(height: 160)],
              error: (e, _) => [
                NyatetErrorSection(
                  message: 'Riwayat gagal dimuat',
                  onRetry: () => ref.invalidate(pocketActivityProvider(id)),
                ),
              ],
              data: (items) {
                if (items.isEmpty) {
                  return [
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Belum ada transaksi',
                        textAlign: TextAlign.center,
                        style: TetesStyle.body(16, color: TetesStyle.grey),
                      ),
                    ),
                  ];
                }
                final groups = <DateTime, List<PocketActivity>>{};
                for (final a in items) {
                  final d = a.when.toLocal();
                  groups
                      .putIfAbsent(DateTime(d.year, d.month, d.day), () => [])
                      .add(a);
                }
                return [
                  // Anggota hanya melihat transaksinya sendiri, jadi
                  // rata-ratanya akan salah.
                  if (canManage && id is CategoryPocket && isDailyGlass(title))
                    _Pace(
                      name: title,
                      now: now,
                      balance: glass?.balance ?? 0,
                      month: [
                        for (final a in items)
                          if (a.txn case final t?
                              when t.date.toLocal().year == now.year &&
                                  t.date.toLocal().month == now.month &&
                                  !t.date.isAfter(now))
                            t,
                      ],
                    ),
                  for (final g in groups.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                      child: Text(
                        dayHeaderLabel(g.key, now: now),
                        style: TetesStyle.body(14,
                            color: TetesStyle.grey, heavy: true),
                      ),
                    ),
                    for (final a in g.value)
                      if (a.txn case final t?)
                        TransactionRow(
                          txn: t,
                          category: cats[t.categoryId],
                          memberName: memberLabel(names, t.memberEmail),
                        )
                      else
                        _MoveRow(
                          move: a.move!,
                          incoming: a.move!.toPocket == id.encode(),
                          otherName: pocketName(
                            a.move!.toPocket == id.encode()
                                ? a.move!.fromPocket
                                : a.move!.toPocket,
                          ),
                        ),
                  ],
                ];
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassHeader extends StatelessWidget {
  const _GlassHeader({
    required this.title,
    required this.look,
    required this.id,
    required this.balance,
    required this.capacity,
    required this.onEdit,
  });

  final String title;
  final GlassLook look;
  final PocketId id;

  /// null = belum dimuat.
  final double? balance;
  final double capacity;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final amount = balance ?? 0;
    final level = id is Unallocated
        ? (amount > 0 ? 0.6 : 0.0)
        : glassLevel(balance: amount, monthAllocation: capacity, spent: 0);
    final state =
        glassState(id: id, balance: amount, monthAllocation: capacity);
    final minus = amount < -0.005;
    return ColoredBox(
      color: look.soft,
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
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Row(
                  children: [
                    const SizedBox(width: 4),
                    const BackButton(),
                    Expanded(
                      child: Text(title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TetesStyle.title(24)),
                    ),
                    if (onEdit != null)
                      IconButton(
                        tooltip: 'Ubah gelas',
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 34),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(minus ? 'Minus' : 'Sisa',
                              style: TetesStyle.body(16)),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formatRupiah(amount.abs()),
                              key: const Key('gelas-sisa'),
                              style: TetesStyle.title(34,
                                  color: minus
                                      ? NyatetTokens.of(context).redText
                                      : null),
                            ),
                          ),
                          if (capacity > 0)
                            Text('dari ${formatRupiah(capacity)}',
                                style: TetesStyle.body(15)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ExcludeSemantics(
                      child: VesselIcon.look(
                        look,
                        size: 124,
                        level: level,
                        face: vesselFace(state, level),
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

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
              child: Column(
                children: [
                  Icon(icon, size: 24),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, style: TetesStyle.body(15, heavy: true)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Rata-rata keluar per hari bulan ini dan perkiraan kapan gelasnya habis.
class _Pace extends StatelessWidget {
  const _Pace({
    required this.name,
    required this.now,
    required this.balance,
    required this.month,
  });

  final String name;
  final DateTime now;
  final double balance;

  /// Transaksi keluar gelas ini sejak tanggal 1.
  final List<Transaction> month;

  @override
  Widget build(BuildContext context) {
    final spent = month.fold(0.0, (a, t) => a + t.amount);
    if (spent <= 0) return const SizedBox.shrink();
    final perDay = (spent / now.day).roundToDouble();
    final empty =
        DateTime(now.year, now.month, now.day + (balance / perDay).floor());
    final lasts = !empty.isBefore(DateTime(now.year, now.month + 1, 0));
    final period = NyatetDateField.monthLabel(now);
    // Selalu di bulan ini, jadi tanpa tahun.
    final date = '${empty.day} ${period.split(' ').first}';

    void open() => showNumberSourceSheet(
          context,
          NumberSourceData(
            title: 'Rata-rata per hari',
            periodLabel: name,
            value: perDay,
            formulaLines: [
              ('Keluar dalam ${now.day} hari', spent),
              if (balance > 0) ('Sisa di gelas', balance),
            ],
            count: month.length,
            rangeLabel: '1–${now.day} $period',
            topRows: [
              for (final t in month.take(5))
                (t.merchant ?? t.note ?? name, t.amount),
            ],
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: InkWell(
        key: const Key('gelas-laju'),
        onTap: open,
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          decoration: BoxDecoration(
            color: TetesStyle.cream,
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Tetes(
                  mood:
                      balance > 0 && lasts ? TetesMood.senang : TetesMood.cemas,
                  width: 44,
                  awake: false,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      balance <= 0
                          ? 'Sudah habis'
                          : lasts
                              ? 'Cukup sampai akhir bulan'
                              : 'Habis sekitar $date',
                      style: TetesStyle.title(17),
                    ),
                    Text('Rata-rata ${formatRupiah(perDay)} per hari',
                        style: TetesStyle.body(14)),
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

class _MoveRow extends StatelessWidget {
  const _MoveRow({
    required this.move,
    required this.incoming,
    required this.otherName,
  });

  final PocketMove move;
  final bool incoming;
  final String otherName;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(vertical: 8),
        constraints: const BoxConstraints(minHeight: 62),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: TetesStyle.line, width: 2)),
        ),
        child: Row(
          children: [
            const TxnIcon(type: TransactionType.transfer),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    incoming
                        ? 'Pindah dari $otherName'
                        : 'Pindah ke $otherName',
                    style: TetesStyle.body(16, heavy: true),
                  ),
                  if (move.note case final note? when note.isNotEmpty)
                    Text(note,
                        style: TetesStyle.body(14, color: TetesStyle.grey)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${incoming ? '+' : '−'}${formatRupiah(move.amount)}',
              style: TetesStyle.title(17,
                  color: incoming ? const Color(0xFF1F6B42) : null),
            ),
          ],
        ),
      );
}
