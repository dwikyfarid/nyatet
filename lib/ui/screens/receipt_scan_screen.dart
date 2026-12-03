// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/transaction_service.dart';
import '../../ocr/receipt_parser.dart';
import '../../ocr/receipt_scan_service.dart';
import '../format.dart';
import '../providers.dart';
import '../widgets/category_selector.dart';

/// Hasil dari [ReceiptScanScreen] untuk layar pemanggil.
enum ReceiptScanOutcome { saved, retake, manual }

/// Field yang sedang aktif: ketuk kotak teks di foto = isi field ini.
enum _Field { amount, date, merchant }

/// Layar 7 — "Hasil baca nota" (spec UI v2 §6.2). OCR on-device: PP-OCR,
/// cadangan ML Kit. Field yang tidak terbaca ditandai amber + ▲.
class ReceiptScanScreen extends ConsumerStatefulWidget {
  const ReceiptScanScreen({super.key, required this.sourcePath});

  /// Foto dari kamera/galeri (sudah dikompres ≤1600px oleh pemilih foto).
  final String sourcePath;

  @override
  ConsumerState<ReceiptScanScreen> createState() => _ReceiptScanScreenState();
}

class _ReceiptScanScreenState extends ConsumerState<ReceiptScanScreen> {
  static const Color _amberText = Color(0xFF9A6700);
  static const Color _amberBg = Color(0xFFFFEFCF);

  ReceiptScan? _scan;
  Size? _imageSize;
  Object? _error;
  bool _saving = false;
  String? _saveError;

  int? _amount;
  DateTime _date = DateTime.now();
  bool _dateRead = false;
  String? _merchant;
  String? _categoryId;
  _Field _active = _Field.amount;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    try {
      final service = ref.read(receiptScanServiceProvider);
      final scan = await service.scan(widget.sourcePath);
      final size = await _decodeSize(scan.imagePath);
      final parsed = scan.parsed;
      String? category;
      if (parsed.merchant != null) {
        category = await ref
            .read(transactionServiceProvider)
            .guessCategoryForMerchant(parsed.merchant!);
      }
      if (!mounted) return;
      setState(() {
        _scan = scan;
        _imageSize = size;
        _amount = parsed.amount;
        _dateRead = parsed.date != null;
        _date = parsed.date ?? DateTime.now();
        _merchant = parsed.merchant;
        _categoryId = category;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  static Future<Size> _decodeSize(String path) async {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final size =
        Size(frame.image.width.toDouble(), frame.image.height.toDouble());
    frame.image.dispose();
    codec.dispose();
    return size;
  }

  Future<void> _retake() async {
    final scan = _scan;
    if (scan != null) {
      await ref.read(receiptScanServiceProvider).discard(scan.imagePath);
    }
    if (!mounted) return;
    Navigator.of(context).pop(ReceiptScanOutcome.retake);
  }

  Future<void> _manual() async {
    final scan = _scan;
    if (scan != null) {
      await ref.read(receiptScanServiceProvider).discard(scan.imagePath);
    }
    if (!mounted) return;
    Navigator.of(context).pop(ReceiptScanOutcome.manual);
  }

  /// Ketuk kotak teks di foto → isi field aktif dengan nilai baris itu.
  void _useRow(ReceiptRow row) {
    setState(() {
      switch (_active) {
        case _Field.amount:
          final amounts = ReceiptParser.amountsIn(row.text);
          if (amounts.isNotEmpty) _amount = amounts.last;
        case _Field.merchant:
          _merchant = row.text.trim();
        case _Field.date:
          final dt = ReceiptParser.dateTimeIn(row.text);
          if (dt != null) {
            _date = dt;
            _dateRead = true;
          }
      }
    });
  }

  Future<void> _editAmount() async {
    setState(() => _active = _Field.amount);
    final controller = TextEditingController(
      text:
          _amount == null ? '' : formatRupiah(_amount!).replaceFirst('Rp ', ''),
    );
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nominal'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [RupiahInputFormatter()],
          decoration: const InputDecoration(prefixText: 'Rp '),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    final parsed = parseRupiah(value).round();
    setState(() => _amount = parsed > 0 ? parsed : null);
  }

  Future<void> _editDate() async {
    setState(() => _active = _Field.date);
    final day = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    final t = time ?? TimeOfDay.fromDateTime(_date);
    setState(() {
      _date = DateTime(day.year, day.month, day.day, t.hour, t.minute);
      _dateRead = true;
    });
  }

  Future<void> _editMerchant() async {
    setState(() => _active = _Field.merchant);
    final controller = TextEditingController(text: _merchant ?? '');
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Merchant'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    setState(() => _merchant = value.trim().isEmpty ? null : value.trim());
  }

  Future<void> _pickCategory(List<Category> categories) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: CategorySelector(
          categories: categories,
          selectedId: _categoryId,
          onSelected: (id) => Navigator.pop(ctx, id),
        ),
      ),
    );
    if (picked != null) setState(() => _categoryId = picked);
  }

  void _showItems(List<ReceiptItem> items) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          for (final item in items)
            ListTile(
              dense: true,
              title: Text(item.name),
              trailing: Text(formatRupiah(item.amount)),
            ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final scan = _scan;
    if (scan == null) return;
    if (_amount == null || _amount! <= 0) {
      setState(() {
        _active = _Field.amount;
        _saveError = 'Nominal belum terbaca';
      });
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final items = scan.parsed.items;
    try {
      await ref.read(transactionServiceProvider).createFromReceipt(
            policy: ref.read(accessPolicyProvider),
            date: _date,
            amount: _amount!.toDouble(),
            receiptPath: scan.imagePath,
            categoryId: _categoryId,
            merchant: _merchant,
            note: items.isEmpty
                ? null
                : items
                    .map((i) => '${i.name} ${formatRupiah(i.amount)}')
                    .join('\n'),
            rawText: scan.ocr.fullText,
          );
      ref.refreshMoneyProviders();
      if (!mounted) return;
      Navigator.of(context).pop(ReceiptScanOutcome.saved);
    } on AccessDenied catch (e) {
      setState(() {
        _saving = false;
        _saveError = e.reason;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasil baca nota'),
        actions: [
          IconButton(
            tooltip: 'Foto ulang',
            onPressed: _saving ? null : _retake,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _body(context),
      bottomNavigationBar: _scan == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Simpan'),
                ),
              ),
            ),
    );
  }

  Widget _body(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Nota tidak bisa dibaca'),
              const SizedBox(height: 12),
              FilledButton.tonal(
                  onPressed: _retake, child: const Text('Foto ulang')),
              const SizedBox(height: 8),
              OutlinedButton(
                // D-43: dua aksi — foto ulang atau isi manual. Layar ini
                // dibuka dari Catat, jadi "isi manual" = kembali ke Catat.
                onPressed: _manual,
                child: const Text('Isi manual'),
              ),
            ],
          ),
        ),
      );
    }
    final scan = _scan;
    if (scan == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Membaca nota…'),
          ],
        ),
      );
    }
    final categories = ref.watch(categoriesProvider);
    final parsed = scan.parsed;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _photo(context, scan),
        const SizedBox(height: 16),
        Card(
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                _fieldTile(
                  context,
                  label: 'Nominal',
                  value: _amount == null ? null : formatRupiah(_amount!),
                  missingText: 'tidak terbaca',
                  active: _active == _Field.amount,
                  bold: true,
                  onTap: _editAmount,
                ),
                _fieldTile(
                  context,
                  label: 'Tanggal',
                  value: _dateRead ? formatTanggalWaktu(_date) : null,
                  missingText: 'tidak terbaca',
                  active: _active == _Field.date,
                  onTap: _editDate,
                ),
                _fieldTile(
                  context,
                  label: 'Merchant',
                  value: _merchant,
                  missingText: 'tidak terbaca',
                  active: _active == _Field.merchant,
                  onTap: _editMerchant,
                ),
                categories.when(
                  data: (list) {
                    final outs = list
                        .where((c) => c.type == 'out' && c.isActive)
                        .toList();
                    final name = outs
                        .where((c) => c.id == _categoryId)
                        .map((c) => c.name)
                        .firstOrNull;
                    return _fieldTile(
                      context,
                      label: 'Kategori',
                      value: name,
                      missingText: 'belum dipilih',
                      active: false,
                      trailingIcon: Icons.arrow_drop_down,
                      onTap: () => _pickCategory(outs),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Kategori gagal dimuat: $e'),
                ),
                if (parsed.items.isNotEmpty)
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    title: Text('${parsed.items.length} item terbaca'),
                    trailing: const Text('Lihat ›'),
                    onTap: () => _showItems(parsed.items),
                  ),
                if (_saveError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _saveError!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _fieldTile(
    BuildContext context, {
    required String label,
    required String? value,
    required String missingText,
    required bool active,
    required VoidCallback onTap,
    bool bold = false,
    IconData? trailingIcon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final missing = value == null;
    final textStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: bold || missing ? FontWeight.w700 : FontWeight.w400,
          color: missing ? _amberText : null,
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: missing ? _amberBg : scheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: active
              ? BorderSide(color: scheme.primary, width: 2)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Row(
              children: [
                if (missing)
                  const Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: Text('▲',
                        style: TextStyle(color: _amberText, fontSize: 12)),
                  ),
                Text(
                  label,
                  style: TextStyle(color: missing ? _amberText : null),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value ?? missingText,
                    textAlign: TextAlign.end,
                    style: textStyle,
                  ),
                ),
                if (trailingIcon != null)
                  Icon(trailingIcon, color: missing ? _amberText : null),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _photo(BuildContext context, ReceiptScan scan) {
    final scheme = Theme.of(context).colorScheme;
    final parsed = scan.parsed;
    final highlighted = {parsed.amountRow, parsed.dateRow, parsed.merchantRow};
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 220,
        color: const Color(0xFF2A2B33),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final img = _imageSize;
            final children = <Widget>[
              Positioned.fill(
                child: Image.file(File(scan.imagePath), fit: BoxFit.contain),
              ),
            ];
            if (img != null && img.width > 0 && img.height > 0) {
              final scale = math.min(
                constraints.maxWidth / img.width,
                constraints.maxHeight / img.height,
              );
              final dx = (constraints.maxWidth - img.width * scale) / 2;
              final dy = (constraints.maxHeight - img.height * scale) / 2;
              for (final row in parsed.rows) {
                final isKey = highlighted.contains(row);
                final r = row.box;
                children.add(
                  Positioned(
                    left: dx + r.left * scale - 2,
                    top: dy + r.top * scale - 2,
                    width: math.max(12, r.width * scale + 4),
                    height: math.max(12, r.height * scale + 4),
                    child: Semantics(
                      button: true,
                      label: 'Pakai teks ${row.text}',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _useRow(row),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isKey
                                  ? scheme.primary
                                  : Colors.white.withValues(alpha: 0.25),
                              width: isKey ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }
            }
            return Stack(children: children);
          },
        ),
      ),
    );
  }
}
