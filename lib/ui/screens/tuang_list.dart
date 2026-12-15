// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/pocket/pocket_id.dart';
import '../../domain/pocket/pocket_repository.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/day_grouped_list.dart';
import '../v2/state_views.dart';
import '../v2/tokens.dart';
import 'pocket_detail_screen.dart';

/// Tab "Tuang" di Transaksi: uang yang dituang dari Belum dibagi ke gelas,
/// atau dipindah antar-gelas, pada bulan terpilih. Ketuk baris → gelas tujuan.
class TuangList extends ConsumerWidget {
  const TuangList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moves = ref.watch(tuangMovesProvider);
    final pockets = ref.watch(pocketEntriesProvider).maybeWhen(
          data: (l) => {for (final e in l) e.id.encode(): e.name},
          orElse: () => const <String, String>{},
        );
    final names = ref.watch(memberNamesProvider).maybeWhen(
          data: (m) => m,
          orElse: () => const <String, String>{},
        );
    final now = ref.watch(nowProvider)();
    String pocketName(String raw) =>
        raw == 'unallocated' ? 'Belum dibagi' : (pockets[raw] ?? 'Gelas');

    return moves.when(
      loading: () => const NyatetSkeletonCard(height: 240),
      error: (e, _) => NyatetErrorSection(
        message: 'Riwayat tuang gagal dimuat',
        onRetry: () => ref.invalidate(tuangMovesProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const Center(
            key: Key('tuang-empty'),
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Belum ada uang yang dituang bulan ini',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final groups = <DateTime, List<PocketMove>>{};
        for (final m in list) {
          final d = m.date.toLocal();
          groups.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(m);
        }
        final total = list
            .where((m) => m.fromPocket == 'unallocated')
            .fold<double>(0, (a, m) => a + m.amount);
        return ListView(
          key: const Key('tuang-list'),
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                '${list.length} tuang · ${formatRupiah(total)} dari Belum dibagi',
                key: const Key('tuang-summary'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            for (final g in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  dayHeaderLabel(g.key, now: now),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: NyatetTokens.of(context).label,
                      ),
                ),
              ),
              for (final m in g.value)
                _TuangRow(
                  move: m,
                  from: pocketName(m.fromPocket),
                  to: pocketName(m.toPocket),
                  who: m.memberEmail == PocketRepository.systemActor
                      ? 'otomatis'
                      : memberLabel(names, m.memberEmail),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _TuangRow extends StatelessWidget {
  const _TuangRow({
    required this.move,
    required this.from,
    required this.to,
    required this.who,
  });

  final PocketMove move;
  final String from;
  final String to;
  final String who;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final theme = Theme.of(context);
    final note = move.note;
    return Semantics(
      button: true,
      label: 'Tuang ${formatRupiah(move.amount)} dari $from ke $to',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PocketDetailScreen(
              id: PocketId.decode(move.toPocket),
              name: to,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: t.water,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child:
                    Icon(Icons.water_drop_outlined, size: 20, color: t.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$from → $to',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      [
                        who,
                        if (note != null && note.isNotEmpty) note,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatRupiah(move.amount).replaceFirst('Rp ', ''),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: t.deepWater,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
