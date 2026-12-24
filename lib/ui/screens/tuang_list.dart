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
import '../v2/tetes_style.dart';
import '../widgets/vessel.dart';
import 'pocket_detail_screen.dart';

const String _unallocated = 'unallocated';

/// Total yang dituang dari Belum dibagi pada bulan terpilih.
class TuangTotal extends ConsumerWidget {
  const TuangTotal({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(tuangMovesProvider).value;
    if (list == null) return const SizedBox.shrink();
    final poured = [
      for (final m in list)
        if (m.fromPocket == _unallocated) m.amount,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatRupiah(poured.fold<double>(0, (a, b) => a + b)),
            key: const Key('tuang-total'),
            style: TetesStyle.title(34, color: Colors.white, height: 1.15),
          ),
        ),
        Text(
          '${poured.length} kali tuang',
          style: TetesStyle.body(14, color: TetesStyle.onSky),
        ),
      ],
    );
  }
}

/// Tab "Tuang" di Transaksi (sliver): uang yang dituang dari Belum dibagi ke
/// gelas, atau dipindah antar-gelas, pada bulan terpilih. Ketuk baris → gelas
/// tujuan.
class TuangList extends ConsumerWidget {
  const TuangList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moves = ref.watch(tuangMovesProvider);
    final pockets = ref.watch(pocketEntriesProvider).maybeWhen(
          data: (l) => {for (final e in l) e.id.encode(): e.name},
          orElse: () => const <String, String>{},
        );
    final names = ref.watch(memberNamesProvider).value ?? const {};
    final now = ref.watch(nowProvider)();
    String pocketName(String raw) =>
        raw == _unallocated ? 'Belum dibagi' : (pockets[raw] ?? 'Gelas');

    return moves.when(
      loading: () => const SliverPadding(
        padding: EdgeInsets.all(16),
        sliver: SliverToBoxAdapter(child: NyatetSkeletonCard(height: 240)),
      ),
      error: (e, _) => SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverToBoxAdapter(
          child: NyatetErrorSection(
            message: 'Riwayat tuang gagal dimuat',
            onRetry: () => ref.invalidate(tuangMovesProvider),
          ),
        ),
      ),
      data: (list) {
        if (list.isEmpty) {
          return SliverToBoxAdapter(
            key: const Key('tuang-empty'),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'Belum ada yang dituang',
                textAlign: TextAlign.center,
                style: TetesStyle.title(20),
              ),
            ),
          );
        }
        final groups = <DateTime, List<PocketMove>>{};
        for (final m in list) {
          final d = m.date.toLocal();
          groups.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(m);
        }
        return SliverList.list(
          key: const Key('tuang-list'),
          children: [
            for (final g in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Text(
                  dayHeaderLabel(g.key, now: now),
                  style:
                      TetesStyle.body(14, color: TetesStyle.grey, heavy: true),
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

class _TuangRow extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final looks = ref.watch(glassLooksProvider);
    GlassLook look(String raw, String name) => raw == _unallocated
        ? looks.txn(TransactionType.inFlow, null)
        : raw.startsWith('goal:')
            ? GlassLooks.wish(name)
            : looks.glass(name);
    final note = move.note;
    return Semantics(
      button: true,
      label: 'Tuang ${formatRupiah(move.amount)} dari $from ke $to',
      excludeSemantics: true,
      onTap: () => _open(context),
      child: InkWell(
        onTap: () => _open(context),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.symmetric(vertical: 8),
          constraints: const BoxConstraints(minHeight: 66),
          decoration: const BoxDecoration(
            border:
                Border(bottom: BorderSide(color: TetesStyle.line, width: 2)),
          ),
          child: Row(
            children: [
              VesselIcon.look(look(move.fromPocket, from), size: 32),
              const Icon(Icons.arrow_right_alt_rounded,
                  size: 20, color: TetesStyle.grey),
              VesselIcon.look(look(move.toPocket, to), size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      move.fromPocket == _unallocated ? to : '$from ke $to',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TetesStyle.body(16, heavy: true),
                    ),
                    Text(
                      [
                        who,
                        if (note != null && note.isNotEmpty) note,
                      ].join(', '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TetesStyle.body(14, color: TetesStyle.grey),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(formatRupiah(move.amount), style: TetesStyle.title(17)),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PocketDetailScreen(
            id: PocketId.decode(move.toPocket),
            name: to,
          ),
        ),
      );
}
