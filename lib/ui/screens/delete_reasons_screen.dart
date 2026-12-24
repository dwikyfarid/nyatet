// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:drift/drift.dart' show BooleanExpressionOperators, OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/delete_reason.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../v2/tx_avatar.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';

/// Transaksi yang dihapus dengan satu alasan, terbaru di atas.
final _deletedForProvider =
    FutureProvider.autoDispose.family<List<Transaction>, DeleteReason>(
  (ref, reason) {
    final db = ref.watch(databaseProvider);
    return (db.select(db.transactions)
          ..where((t) =>
              t.isDeleted.equals(true) & t.deleteReason.equals(reason.code))
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .get();
  },
);

/// Rekap admin: berapa transaksi dihapus per alasan, dipecah per sumber
/// (notifikasi / nota / manual). Ketuk alasan = daftar transaksinya.
class DeleteReasonsScreen extends ConsumerWidget {
  const DeleteReasonsScreen({super.key});

  static String sourceLabel(String source) => switch (source) {
        'notif' => 'Notifikasi',
        'ocr' => 'Nota',
        'manual' => 'Manual',
        _ => source,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(deleteReasonCountsProvider);
    final total = counts.value?.values.fold(0, (a, b) => a + b) ?? 0;
    return TetesPage(
      body: Column(
        children: [
          SkyHeader(
            title: SkyHeader.heading('Alasan hapus'),
            child: Text(
              total == 0 ? '' : '$total dihapus',
              style: TetesStyle.title(26, color: Colors.white),
            ),
          ),
          Expanded(
            child: counts.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: NyatetSkeletonCard(),
                ),
              ),
              error: (_, __) => TetesMessage(
                title: 'Rekap tidak bisa dibuka',
                mood: TetesMood.cemas,
                actions: [
                  FilledButton(
                    onPressed: () => ref.invalidate(deleteReasonCountsProvider),
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
              data: (map) => map.isEmpty
                  ? const TetesMessage(title: 'Belum ada yang dihapus')
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        for (final reason in DeleteReason.values)
                          if ({
                            for (final e in map.entries)
                              if (e.key.$1 == reason) e.key.$2: e.value,
                          }
                              case final bySource when bySource.isNotEmpty)
                            _ReasonCard(reason: reason, bySource: bySource),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReasonCard extends StatelessWidget {
  const _ReasonCard({required this.reason, required this.bySource});

  final DeleteReason reason;
  final Map<String, int> bySource;

  @override
  Widget build(BuildContext context) {
    final total = bySource.values.fold(0, (a, b) => a + b);
    final sources = bySource.keys.toList()..sort();
    void open() => unawaited(showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _DeletedSheet(reason),
        ));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFFF1F3FB),
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(reason.label,
                          style: TetesStyle.body(16, heavy: true)),
                      Wrap(
                        spacing: 12,
                        children: [
                          for (final s in sources)
                            Text(
                              '${DeleteReasonsScreen.sourceLabel(s)}: '
                              '${bySource[s]}',
                              style:
                                  TetesStyle.body(14, color: TetesStyle.grey),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text('$total', style: TetesStyle.title(26)),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeletedSheet extends ConsumerWidget {
  const _DeletedSheet(this.reason);

  final DeleteReason reason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list =
        ref.watch(_deletedForProvider(reason)).value ?? const <Transaction>[];
    final names = {
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        c.id: c.name,
    };
    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Text(reason.label, style: TetesStyle.title(21)),
            for (final t in list)
              Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: TetesStyle.line, width: 2),
                  ),
                ),
                child: Row(
                  children: [
                    TxnIcon(type: t.type, category: names[t.categoryId]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.merchant ?? txnPlace(t.type, names[t.categoryId]),
                            style: TetesStyle.body(15, heavy: true),
                          ),
                          Text(
                            [
                              formatTanggal(t.date),
                              if (t.deleteNote case final note?
                                  when note.isNotEmpty)
                                note,
                            ].join(', '),
                            style: TetesStyle.body(14, color: TetesStyle.grey),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      signedAmount(t.type, t.amount),
                      style: TetesStyle.title(16),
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
