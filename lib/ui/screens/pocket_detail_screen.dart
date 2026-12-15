// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/pocket/pocket_id.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/day_grouped_list.dart';
import '../v2/tokens.dart';
import 'split_screen.dart';

/// Layer 3: transaksi dan pemindahan uang yang menyentuh satu kantong,
/// terbaru di atas. Baris transaksi memakai [TransactionRow] milik
/// day_grouped_list; pemindahan berupa baris sederhana (DayGroupedList hanya
/// menerima Transaction).
class PocketDetailScreen extends ConsumerWidget {
  const PocketDetailScreen({super.key, required this.id, required this.name});

  final PocketId id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(pocketActivityProvider(id));
    final cats = ref.watch(categoriesProvider).maybeWhen(
          data: (l) => {for (final c in l) c.id: c},
          orElse: () => <String, Category>{},
        );
    final names = ref.watch(memberNamesProvider).maybeWhen(
          data: (m) => m,
          orElse: () => <String, String>{},
        );
    final pockets = ref.watch(pocketEntriesProvider).maybeWhen(
          data: (l) => {for (final e in l) e.id.encode(): e.name},
          orElse: () => <String, String>{},
        );
    final isAdmin = ref.watch(canManagePocketsProvider);
    final now = ref.watch(nowProvider)();

    String pocketName(String raw) =>
        raw == 'unallocated' ? 'Belum dibagi' : (pockets[raw] ?? 'Kantong');

    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [
          if (isAdmin)
            TextButton(
              onPressed: () => openSplit(context, ref, from: id),
              child: const Text('Pindahkan'),
            ),
        ],
      ),
      body: activity.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Data belum bisa dimuat: $e')),
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('Belum ada transaksi'));
          }
          final groups = <DateTime, List<PocketActivity>>{};
          for (final a in items) {
            final d = a.when.toLocal();
            groups
                .putIfAbsent(DateTime(d.year, d.month, d.day), () => [])
                .add(a);
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              for (final g in groups.entries) ...[
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(
                    dayHeaderLabel(g.key, now: now),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: NyatetTokens.of(context).label,
                        ),
                  ),
                ),
                for (final a in g.value)
                  if (a.txn != null)
                    TransactionRow(
                      txn: a.txn!,
                      category: cats[a.txn!.categoryId],
                      memberName: memberLabel(names, a.txn!.memberEmail),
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
            ],
          );
        },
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
  Widget build(BuildContext context) {
    final label = incoming ? 'Pindah dari $otherName' : 'Pindah ke $otherName';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.swap_horiz),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                if (move.note != null && move.note!.isNotEmpty)
                  Text(move.note!,
                      style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${incoming ? '+' : '−'}'
            '${formatRupiah(move.amount).replaceFirst('Rp ', '')}',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
