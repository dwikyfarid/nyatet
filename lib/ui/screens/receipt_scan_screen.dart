// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/database/app_database.dart';
import '../../ocr/receipt_parser.dart';
import '../../ocr/receipt_scan.dart';
import '../format.dart';
import '../providers.dart';
import 'transactions_screen.dart' show openQuickAdd;

/// L11a/L11b — foto nota (F5). Akurasi OCR BELUM diukur (butuh nota asli);
/// layar ini tidak pernah mengklaim persentase akurasi.
class ReceiptScanScreen extends ConsumerStatefulWidget {
  const ReceiptScanScreen({super.key});

  @override
  ConsumerState<ReceiptScanScreen> createState() => _ReceiptScanScreenState();
}

enum _Stage { pick, reading, review, error }

class _ReceiptScanScreenState extends ConsumerState<ReceiptScanScreen> {
  _Stage _stage = _Stage.pick;
  OcrDraft? _draft;
  String? _message;
  bool _saving = false;
  final Map<ReceiptFieldKey, TextEditingController> _controllers = {};

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    setState(() {
      _stage = _Stage.reading;
      _message = null;
    });
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 2400,
      );
      if (picked == null) {
        setState(() => _stage = _Stage.pick);
        return;
      }
      final raw = await ref.read(receiptReaderProvider).readText(picked.path);
      if (!mounted) return;
      if (raw.trim().isEmpty) {
        // Default sementara: tidak ada teks → tawarkan ulang/manual. Perilaku
        // ini menunggu keputusan produk PM (bukan diklaim sebagai final).
        setState(() {
          _stage = _Stage.error;
          _message = 'Tidak ada teks yang terbaca di foto ini.';
        });
        return;
      }
      final scan = const ReceiptParser().parse(raw);
      final draft = OcrDraft(scan);
      _controllers
        ..clear()
        ..addEntries(
          ReceiptFieldKey.values.map(
            (k) => MapEntry(k, TextEditingController(text: draft.value(k))),
          ),
        );
      setState(() {
        _draft = draft;
        _stage = _Stage.review;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _Stage.error;
        _message = 'Kamera/galeri tidak bisa dibuka: $e';
      });
    }
  }

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null || !draft.canSave || _saving) return;
    setState(() => _saving = true);
    try {
      final dateText = draft.value(ReceiptFieldKey.date);
      final parsedDate = DateTime.tryParse(dateText);
      final policy = ref.read(accessPolicyProvider);
      await ref.read(transactionRepositoryProvider).create(
        date: parsedDate ?? DateTime.now(),
        type: TransactionType.outFlow,
        amount: draft.amountValue,
        memberEmail: policy.email,
        source: TransactionSource.ocr,
        merchant: draft.value(ReceiptFieldKey.merchant).isEmpty
            ? null
            : draft.value(ReceiptFieldKey.merchant),
        // receipt_url kosong sampai upload Drive benar-benar ada (F5).
        receiptUrl: null,
        rawText: draft.scan.rawText,
      );
      ref.refreshMoneyProviders();
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Transaksi dari nota tersimpan — ${formatRupiah(draft.amountValue)}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _message = 'Gagal menyimpan: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return Scaffold(
      appBar: AppBar(title: const Text('Foto nota')),
      body: switch (_stage) {
        _Stage.pick => _PickView(onPick: _pick),
        _Stage.reading => const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Membaca nota…'),
              ],
            ),
          ),
        _Stage.error => _ErrorView(
            message: _message ?? 'Foto tidak terbaca',
            onRetry: () => setState(() => _stage = _Stage.pick),
            onManual: () {
              Navigator.of(context).pop();
              openQuickAdd(context);
            },
          ),
        _Stage.review => _ReviewView(
            draft: draft!,
            controllers: _controllers,
            saving: _saving,
            onTouch: (k) => setState(() => draft.touch(k)),
            onChanged: (k, v) => setState(() => draft.update(k, v)),
            onSave: _save,
            message: _message,
          ),
      },
    );
  }
}

class _PickView extends StatelessWidget {
  const _PickView({required this.onPick});
  final Future<void> Function(ImageSource) onPick;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      children: [
        const Icon(Icons.receipt_long, size: 56),
        const SizedBox(height: 12),
        Text('Foto nota', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text(
          'Total, tanggal, dan nama toko diisi otomatis. Periksa sebelum '
          'menyimpan.',
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => onPick(ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Ambil foto'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => onPick(ImageSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Pilih dari galeri'),
        ),
        const SizedBox(height: 8),
        const Text(
          'Kalau izin kamera ditolak, galeri tetap bisa dipakai.',
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    required this.onManual,
  });
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      children: [
        Text('Nota belum terbaca', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(message),
        const SizedBox(height: 16),
        FilledButton(onPressed: onRetry, child: const Text('Coba foto lagi')),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: onManual,
          child: const Text('Catat manual'),
        ),
      ],
    );
  }
}

class _ReviewView extends StatelessWidget {
  const _ReviewView({
    required this.draft,
    required this.controllers,
    required this.saving,
    required this.onTouch,
    required this.onChanged,
    required this.onSave,
    required this.message,
  });

  final OcrDraft draft;
  final Map<ReceiptFieldKey, TextEditingController> controllers;
  final bool saving;
  final void Function(ReceiptFieldKey) onTouch;
  final void Function(ReceiptFieldKey, String) onChanged;
  final VoidCallback onSave;
  final String? message;

  @override
  Widget build(BuildContext context) {
    // Satu sumber hitungan untuk semua tempat di layar (D-29).
    final pending = draft.pendingReviewCount;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('Periksa hasil', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          pending == 0
              ? 'Semua field sudah diperiksa'
              : '$pending field perlu diperiksa',
          key: const Key('ocr-pending-count'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        for (final key in ReceiptFieldKey.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: controllers[key],
              onTap: () => onTouch(key),
              onChanged: (v) => onChanged(key, v),
              decoration: InputDecoration(
                labelText: key.label,
                border: const OutlineInputBorder(),
                suffixIcon: (draft.scan.field(key).needsReview &&
                        !draft.isTouched(key))
                    ? const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: Center(
                          widthFactor: 1,
                          child: Text('periksa'),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(message!),
          ),
        FilledButton(
          onPressed: draft.canSave && !saving ? onSave : null,
          child: Text(saving ? 'Menyimpan…' : 'Pakai & Simpan'),
        ),
        const SizedBox(height: 8),
        const Text(
          'Foto nota belum diunggah; tautan nota diisi setelah fitur Drive ada.',
        ),
      ],
    );
  }
}
