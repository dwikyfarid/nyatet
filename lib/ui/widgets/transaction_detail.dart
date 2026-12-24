// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/delete_reason.dart';
import '../../domain/edit_history.dart';
import '../../domain/pocket/pocket_id.dart';
import '../../domain/transaction_service.dart';
import '../format.dart';
import '../providers.dart';
import '../screens/pocket_detail_screen.dart';
import '../v2/day_grouped_list.dart' show sourceLabel;
import '../v2/tetes_style.dart';
import '../v2/tx_avatar.dart';
import 'quick_record.dart';
import 'receipt_thumbnail.dart';
import 'tetes.dart';
import 'tetes_controls.dart';
import 'vessel.dart';

/// Level 3.3 drill-down (D-16): detail satu transaksi + aksi sesuai role.
/// Dipakai dari daftar transaksi maupun dari cockpit/drill-down.
Future<void> showTransactionDetail(
  BuildContext context,
  WidgetRef ref,
  Transaction txn,
) =>
    Navigator.of(context)
        .push<void>(tetesRoute(context, TransactionDetailScreen(txn: txn)));

class TransactionDetailScreen extends ConsumerWidget {
  const TransactionDetailScreen({super.key, required this.txn});

  final Transaction txn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policy = ref.watch(accessPolicyProvider);
    final edit = policy.canEdit(txn);
    final delete = policy.canDelete(txn);
    final category = (ref.watch(categoriesProvider).value ?? const [])
        .where((c) => c.id == txn.categoryId)
        .firstOrNull;
    final goal = (ref.watch(goalsProvider).value ?? const [])
        .where((g) => g.goal.id == txn.goalId)
        .firstOrNull;
    final names = ref.watch(memberNamesProvider).value ?? const {};
    final place = txnPlace(txn.type, category?.name);
    final soft = txn.type == TransactionType.transfer
        ? const Color(0xFFDFE7FF)
        : Vessel.forTxn(txn.type, category?.name).soft;

    // Ketuk gelas atau wishlist → riwayatnya.
    VoidCallback? openPocket(PocketId id, String name) =>
        ref.watch(allocationVisibleProvider)
            ? () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PocketDetailScreen(id: id, name: name),
                  ),
                )
            : null;

    return TetesPage(
      top: soft,
      bottom: !delete.allowed
          ? null
          : Builder(
              builder: (context) => SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton.icon(
                    style: tetesPill(
                        const Color(0xFFFFDEDB), const Color(0xFF9C2A23)),
                    onPressed: () async {
                      final gone = await deleteTransaction(context, ref, txn);
                      if (gone && context.mounted) Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Hapus'),
                  ),
                ),
              ),
            ),
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.zero,
          children: [
            _DetailHeader(
              txn: txn,
              soft: soft,
              title: txn.merchant ?? txn.note ?? place,
              category: category?.name,
              onEdit: !edit.allowed
                  ? null
                  : () async {
                      final saved = await editTransaction(context, ref, txn);
                      if (saved && context.mounted) Navigator.of(context).pop();
                    },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Fact('Jenis', labelTipe(txn.type)),
                  if (goal != null)
                    _Fact(
                      'Wishlist',
                      goal.goal.name,
                      onTap:
                          openPocket(GoalPocket(goal.goal.id), goal.goal.name),
                    ),
                  if (category != null)
                    _Fact(
                      category.type == TransactionType.outFlow
                          ? 'Gelas'
                          : 'Kategori',
                      category.name,
                      onTap: category.type == TransactionType.outFlow
                          ? openPocket(
                              CategoryPocket(category.id), category.name)
                          : null,
                    ),
                  _Fact('Dicatat oleh', memberLabel(names, txn.memberEmail)),
                  _Fact('Sumber', sourceLabel(txn.source)),
                  if (txn.txnNo case final no?) _Fact('Nomor', no, copy: true),
                  if (txn.refNo case final no? when no.isNotEmpty)
                    _Fact('No. referensi', no, copy: true),
                  if (txn.note case final note?) _Fact('Catatan', note),
                  if (txn.rawText case final raw?) _Fact('Teks asli', raw),
                  if (txn.receiptUrl case final url? when url.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ReceiptThumbnail(source: url),
                    ),
                  ],
                  // Aksi yang pasti ditolak tidak ditampilkan sebagai tombol
                  // mati: alasannya ditulis di tempat.
                  for (final reason in {
                    if (!edit.allowed) edit.reason,
                    if (!delete.allowed) delete.reason,
                  })
                    if (reason != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.lock_outline_rounded,
                                size: 20, color: TetesStyle.grey),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                reason,
                                style:
                                    TetesStyle.body(15, color: TetesStyle.grey),
                              ),
                            ),
                          ],
                        ),
                      ),
                  if (policy.canView(txn).allowed) ...[
                    const SizedBox(height: 24),
                    _RiwayatSection(txnId: txn.id),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailHeader extends StatelessWidget {
  const _DetailHeader({
    required this.txn,
    required this.soft,
    required this.title,
    required this.category,
    required this.onEdit,
  });

  final Transaction txn;
  final Color soft;
  final String title;
  final String? category;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: soft,
        child: Stack(
          children: [
            Positioned(
              right: 22,
              bottom: 34,
              child: TxnIcon(type: txn.type, category: category, size: 104),
            ),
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const BackButton(),
                      if (onEdit case final edit?)
                        IconButton(
                          tooltip: 'Ubah transaksi',
                          onPressed: edit,
                          icon: const Icon(Icons.edit_outlined),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsetsDirectional.fromSTEB(20, 12, 136, 56),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TetesStyle.body(17),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          signedAmount(txn.type, txn.amount),
                          style: TetesStyle.title(36, height: 1.15),
                        ),
                      ),
                      Text(
                        formatTanggalWaktu(txn.date),
                        style: TetesStyle.body(14),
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

/// Satu baris fakta; [onTap] membuka asalnya.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value, {this.onTap, this.copy = false});

  final String label;
  final String value;
  final VoidCallback? onTap;

  /// Nilai bisa diseleksi untuk disalin.
  final bool copy;

  @override
  Widget build(BuildContext context) {
    final style = TetesStyle.body(16, heavy: true);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: TetesStyle.line, width: 2)),
        ),
        child: Row(
          children: [
            Text(label, style: TetesStyle.body(15, color: TetesStyle.grey)),
            const SizedBox(width: 16),
            Expanded(
              child: copy
                  ? SelectableText(value,
                      textAlign: TextAlign.end, style: style)
                  : Text(value, textAlign: TextAlign.end, style: style),
            ),
            if (onTap != null) const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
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
        Text('Riwayat', style: TetesStyle.title(20)),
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

/// Ubah nominal. `true` bila tersimpan.
Future<bool> editTransaction(
  BuildContext context,
  WidgetRef ref,
  Transaction txn,
) async {
  final amount = await showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _EditSheet(amount: txn.amount),
  );
  if (amount == null || !context.mounted) return false;

  final recorder = QuickRecorder.of(context);
  try {
    await ref.read(transactionServiceProvider).updateManual(
          policy: ref.read(accessPolicyProvider),
          txn: txn,
          date: txn.date,
          type: txn.type,
          amount: amount,
          categoryId: txn.categoryId,
          note: txn.note,
        );
    ref.refreshMoneyProviders();
    recorder.hint('Perubahan tersimpan');
    return true;
  } on AccessDenied catch (e) {
    recorder.warn(e.reason);
    return false;
  }
}

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.amount});

  final double amount;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _amount = TextEditingController(
    text: formatRupiah(widget.amount).replaceFirst('Rp ', ''),
  );

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Ubah jumlah', style: TetesStyle.title(24)),
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [RupiahInputFormatter()],
                style: TetesStyle.title(26),
                decoration: tetesInput('0').copyWith(prefixText: 'Rp '),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: tetesPill(TetesStyle.gold, TetesStyle.ink),
                onPressed: () =>
                    Navigator.of(context).pop(parseRupiah(_amount.text)),
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      );
}

/// Hapus dengan alasan. `true` bila terhapus.
Future<bool> deleteTransaction(
  BuildContext context,
  WidgetRef ref,
  Transaction txn,
) async {
  final choice = await showDeleteReasonSheet(
    context,
    subject: '${txn.merchant ?? txn.note ?? labelTipe(txn.type)}, '
        '${formatRupiah(txn.amount)}',
  );
  if (choice == null || !context.mounted) return false;

  final recorder = QuickRecorder.of(context);
  try {
    await ref.read(transactionServiceProvider).delete(
          policy: ref.read(accessPolicyProvider),
          txn: txn,
          reason: choice.reason,
          note: choice.note,
        );
    ref.refreshMoneyProviders();
    recorder.hint('Transaksi dihapus');
    return true;
  } on AccessDenied catch (e) {
    recorder.warn(e.reason);
    return false;
  }
}

/// Hasil sheet alasan hapus.
class DeleteChoice {
  const DeleteChoice(this.reason, this.note);
  final DeleteReason reason;
  final String? note;
}

/// Sheet pilih alasan hapus. Null bila dibatalkan. "Hapus" baru aktif setelah
/// alasan dipilih; untuk `other` catatan wajib terisi.
Future<DeleteChoice?> showDeleteReasonSheet(
  BuildContext context, {
  String? subject,
}) =>
    showModalBottomSheet<DeleteChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _DeleteReasonSheet(subject: subject),
    );

class _DeleteReasonSheet extends StatefulWidget {
  const _DeleteReasonSheet({this.subject});

  final String? subject;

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

  void _submit() {
    final n = _note.text.trim();
    Navigator.of(context).pop(DeleteChoice(_reason!, n.isEmpty ? null : n));
  }

  @override
  Widget build(BuildContext context) {
    final subject = widget.subject;
    return SafeArea(
      top: false,
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Kenapa dihapus?',
                                  style: TetesStyle.title(26)),
                              if (subject != null)
                                Text(
                                  subject,
                                  style: TetesStyle.body(15,
                                      color: TetesStyle.grey),
                                ),
                            ],
                          ),
                        ),
                        const Tetes(mood: TetesMood.cemas, width: 72),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final r in DeleteReason.values)
                          TetesChip(
                            label: r.label,
                            selected: _reason == r,
                            onTap: () => setState(() => _reason = r),
                          ),
                      ],
                    ),
                    if (_reason == DeleteReason.other) ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: _note,
                        onChanged: (_) => setState(() {}),
                        style: TetesStyle.body(16),
                        decoration: tetesInput('Catatan'),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      'Tetap tersimpan di riwayat.',
                      style: TetesStyle.body(15, color: TetesStyle.grey),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: FilledButton(
                      style: tetesPill(kTetesSoft, SkyColors.of(context).deep),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      style: tetesPill(const Color(0xFFBA1A1A), Colors.white),
                      onPressed: _valid ? _submit : null,
                      child: const Text('Hapus'),
                    ),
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
