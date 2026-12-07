// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/delete_reason.dart';
import '../providers.dart';
import '../v2/tokens.dart';

/// Rekap admin: berapa transaksi dihapus per alasan, dipecah per sumber
/// (notifikasi / nota / manual). Dibuka dari Pengaturan > Alasan hapus.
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
    final tokens = NyatetTokens.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Alasan hapus')),
      body: counts.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('Rekap tidak bisa dimuat')),
        data: (map) {
          if (map.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Belum ada transaksi yang dihapus dengan alasan'),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              for (final reason in DeleteReason.values)
                if (map.keys.any((k) => k.$1 == reason))
                  _ReasonCard(
                    reason: reason,
                    bySource: {
                      for (final e in map.entries)
                        if (e.key.$1 == reason) e.key.$2: e.value,
                    },
                    tokens: tokens,
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _ReasonCard extends StatelessWidget {
  const _ReasonCard({
    required this.reason,
    required this.bySource,
    required this.tokens,
  });

  final DeleteReason reason;
  final Map<String, int> bySource;
  final NyatetTokens tokens;

  @override
  Widget build(BuildContext context) {
    final total = bySource.values.fold<int>(0, (a, b) => a + b);
    final theme = Theme.of(context);
    final sources = bySource.keys.toList()..sort();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border.all(color: tokens.divider),
        borderRadius: BorderRadius.circular(tokens.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(reason.label, style: theme.textTheme.titleSmall),
              ),
              const SizedBox(width: 12),
              Text('$total', style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 8),
          for (final s in sources)
            Text(
              '${DeleteReasonsScreen.sourceLabel(s)}: ${bySource[s]}',
              style: theme.textTheme.bodyMedium?.copyWith(color: tokens.label),
            ),
        ],
      ),
    );
  }
}
