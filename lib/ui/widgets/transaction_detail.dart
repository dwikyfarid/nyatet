// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/delete_reason.dart';
import '../../domain/edit_history.dart';
import '../../domain/transaction_service.dart';
import '../format.dart';
import '../providers.dart';
import 'receipt_thumbnail.dart';

/// Level 3.3 drill-down (D-16): detail satu transaksi + aksi sesuai role.
/// Dipakai dari daftar transaksi maupun dari cockpit/drill-down.
Future<void> showTransactionDetail(
  BuildContext context,
  WidgetRef ref,
  Transaction txn,
) async {
  final policy = ref.read(accessPolicyProvider);
  final editDecision = policy.canEdit(txn);
  final deleteDecision = policy.canDelete(txn);

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              'No. transaksi ${txn.txnNo ?? '-'}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              txn.merchant ?? labelTipe(txn.type),
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text('${labelTipe(txn.type)} ${formatRupiah(txn.amount)}'),
            const SizedBox(height: 4),
            Text(formatTanggalWaktu(txn.date)),
            const SizedBox(height: 4),
            Text('${txn.memberEmail} • sumber ${txn.source}'),
            if (txn.receiptUrl != null && txn.receiptUrl!.isNotEmpty) ...[
              const SizedBox(height: 8),
              ReceiptThumbnail(source: txn.receiptUrl!),
            ],
            if (txn.refNo != null && txn.refNo!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('No. referensi: ${txn.refNo}'),
            ],
            if (txn.note != null) ...[
              const SizedBox(height: 8),
              Text('Catatan: ${txn.note}'),
            ],
            if (txn.rawText != null) ...[
              const SizedBox(height: 8),
              Text('Teks asli: ${txn.rawText}'),
            ],
            const SizedBox(height: 16),
            // Aksi yang pasti ditolak tidak ditampilkan sebagai tombol mati:
            // alasannya ditulis di tempat, bukan hilang di balik sheet.
            for (final reason in {
              if (!editDecision.allowed) editDecision.reason,
              if (!deleteDecision.allowed) deleteDecision.reason,
            })
              if (reason != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lock_outline, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(reason)),
                    ],
                  ),
                ),
            if (editDecision.allowed || deleteDecision.allowed)
              Container(
                padding: const EdgeInsets.only(top: 12),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0xFFECECF4))),
                ),
                child: Row(
                  children: [
                    if (editDecision.allowed)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            editTransaction(context, ref, txn);
                          },
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit transaksi'),
                        ),
                      ),
                    if (editDecision.allowed && deleteDecision.allowed)
                      const SizedBox(width: 12),
                    if (deleteDecision.allowed)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            deleteTransaction(context, ref, txn);
                          },
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Hapus transaksi'),
                        ),
                      ),
                  ],
                ),
              ),
            if (policy.canView(txn).allowed) ...[
              const SizedBox(height: 16),
              _RiwayatSection(txnId: txn.id),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Bagian "Riwayat": memuat audit log transaksi. Tersembunyi bila kosong.
class _RiwayatSection extends ConsumerWidget {
  const _RiwayatSection({required this.txnId});
  final String txnId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(editHistoryProvider(txnId)).value;
    if (entries == null || entries.isEmpty) return const SizedBox.shrink();
    final names = ref.watch(memberNamesProvider).value ?? const {};
    return HistoryList(entries: entries, memberNames: names);
  }
}

/// `7 Des 2026 15:03` (hari tanpa nol di depan).
String _stamp(DateTime ts) {
  final l = ts.toLocal();
  final hh = l.hour.toString().padLeft(2, '0');
  final mm = l.minute.toString().padLeft(2, '0');
  return '${l.day} ${kBulanPendek[l.month - 1]} ${l.year} $hh:$mm';
}

/// Daftar riwayat edit: nilai lama dicoret, nilai baru di sebelahnya.
class HistoryList extends StatelessWidget {
  const HistoryList({
    super.key,
    required this.entries,
    this.memberNames = const {},
  });

  final List<HistoryEntry> entries;
  final Map<String, String> memberNames;

  static String _aksi(String a) => switch (a) {
        'create' => 'Dibuat',
        'update' => 'Diubah',
        'delete' => 'Dihapus',
        'pocket_move' => 'Pindah kantong',
        _ => a,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Riwayat', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_stamp(e.ts)} · ${memberLabel(memberNames, e.memberEmail)}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(_aksi(e.action), style: theme.textTheme.bodyMedium),
                for (final c in e.changes)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '${c.label}: '),
                      TextSpan(
                        text: c.before ?? '(kosong)',
                        style: const TextStyle(
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                      const TextSpan(text: '  '),
                      TextSpan(
                        text: c.after ?? '(kosong)',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ])),
                  ),
                if (e.deleteReasonLabel != null)
                  Text(
                    'Alasan: ${e.deleteReasonLabel}'
                    '${e.deleteNote != null ? ' — ${e.deleteNote}' : ''}',
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

Future<void> editTransaction(
  BuildContext context,
  WidgetRef ref,
  Transaction txn,
) async {
  final controller = TextEditingController(
    text: formatRupiah(txn.amount).replaceFirst('Rp ', ''),
  );
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        top: 8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Edit transaksi', style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [RupiahInputFormatter()],
            decoration: const InputDecoration(
              labelText: 'Jumlah',
              prefixText: 'Rp ',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Simpan perubahan'),
            ),
          ),
        ],
      ),
    ),
  );
  if (saved != true) return;

  try {
    await ref.read(transactionServiceProvider).updateManual(
          policy: ref.read(accessPolicyProvider),
          txn: txn,
          date: txn.date,
          type: txn.type,
          amount: parseRupiah(controller.text),
          categoryId: txn.categoryId,
          note: txn.note,
        );
    _refreshReports(ref);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Perubahan tersimpan, tercatat di audit log')),
      );
    }
  } on AccessDenied catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.reason)));
    }
  }
}

Future<void> deleteTransaction(
  BuildContext context,
  WidgetRef ref,
  Transaction txn,
) async {
  final choice = await showDeleteReasonSheet(context);
  if (choice == null) return;

  try {
    await ref.read(transactionServiceProvider).delete(
          policy: ref.read(accessPolicyProvider),
          txn: txn,
          reason: choice.reason,
          note: choice.note,
        );
    _refreshReports(ref);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Transaksi ditandai terhapus (soft delete)')),
      );
    }
  } on AccessDenied catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.reason)));
    }
  }
}

/// Hasil sheet alasan hapus.
class DeleteChoice {
  const DeleteChoice(this.reason, this.note);
  final DeleteReason reason;
  final String? note;
}

/// Sheet pilih alasan hapus. Null bila dibatalkan. "Simpan" baru aktif setelah
/// alasan dipilih; untuk `other` catatan wajib terisi.
Future<DeleteChoice?> showDeleteReasonSheet(BuildContext context) {
  return showModalBottomSheet<DeleteChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => const _DeleteReasonSheet(),
  );
}

class _DeleteReasonSheet extends StatefulWidget {
  const _DeleteReasonSheet();

  @override
  State<_DeleteReasonSheet> createState() => _DeleteReasonSheetState();
}

class _DeleteReasonSheetState extends State<_DeleteReasonSheet> {
  final _note = TextEditingController();
  DeleteReason? _reason;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _valid =>
      _reason != null &&
      (_reason != DeleteReason.other || _note.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 0,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kenapa dihapus?', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Transaksi tidak dihapus permanen, hanya ditandai terhapus.',
              style: theme.textTheme.bodySmall,
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final r in DeleteReason.values)
                    Semantics(
                      inMutuallyExclusiveGroup: true,
                      checked: _reason == r,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        minVerticalPadding: 8,
                        leading: Icon(_reason == r
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked),
                        title: Text(r.label),
                        onTap: () => setState(() => _reason = r),
                      ),
                    ),
                  if (_reason == DeleteReason.other)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: _note,
                        onChanged: (_) => setState(() {}),
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Catatan (wajib)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _valid
                        ? () {
                            final n = _note.text.trim();
                            Navigator.of(context).pop(DeleteChoice(
                              _reason!,
                              n.isEmpty ? null : n,
                            ));
                          }
                        : null,
                    child: const Text('Simpan'),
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

void _refreshReports(WidgetRef ref) => ref.refreshMoneyProviders();
