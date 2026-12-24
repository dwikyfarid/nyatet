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
import '../v2/tetes_style.dart';
import '../v2/tokens.dart';
import '../widgets/amount_dialog.dart';
import '../widgets/quick_record.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';

/// Hasil dari [ReceiptScanScreen] untuk layar pemanggil.
enum ReceiptScanOutcome { saved, retake, manual }

/// Field yang sedang aktif: ketuk kotak teks di foto = isi field ini.
enum _Field { amount, date, merchant }

/// Layar 7, "Ini isinya" (spec UI v2 §6.2). OCR on-device: PP-OCR,
/// cadangan ML Kit. Field yang tidak terbaca ditandai kuning.
class ReceiptScanScreen extends ConsumerStatefulWidget {
  const ReceiptScanScreen({super.key, required this.sourcePath});

  /// Foto dari kamera/galeri (sudah dikompres ≤1600px oleh pemilih foto).
  final String sourcePath;

  @override
  ConsumerState<ReceiptScanScreen> createState() => _ReceiptScanScreenState();
}

class _ReceiptScanScreenState extends ConsumerState<ReceiptScanScreen> {
  static const Color _amberText = Color(0xFF9A6700);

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

  Future<void> _editAmount(BuildContext context) async {
    setState(() => _active = _Field.amount);
    final value = await askAmount(context,
        title: 'Nominal', initial: (_amount ?? 0).toDouble());
    if (value == null || !mounted) return;
    setState(() => _amount = value > 0 ? value.round() : null);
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

  Future<void> _editMerchant(BuildContext context) async {
    setState(() => _active = _Field.merchant);
    final theme = Theme.of(context);
    final controller = TextEditingController(text: _merchant ?? '');
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => Theme(
        data: theme,
        child: AlertDialog(
          title: Text('Tempat', style: TetesStyle.title(21)),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: TetesStyle.body(16, heavy: true),
            decoration: tetesInput('Nama tempat'),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Pakai'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    setState(() => _merchant = value.trim().isEmpty ? null : value.trim());
  }

  Future<void> _pickCategory() async {
    final picked = await pickGlass(context, ref, TransactionType.outFlow);
    if (picked != null && mounted) setState(() => _categoryId = picked);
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
              title: Text(item.name, style: TetesStyle.body(15)),
              trailing:
                  Text(formatRupiah(item.amount), style: TetesStyle.title(16)),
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
    final scan = _scan;
    return TetesPage(
      top: TetesStyle.night,
      bottom: scan == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton(
                style: tetesPill(TetesStyle.gold, TetesStyle.ink),
                onPressed: _saving ? null : _save,
                child: const Text('Simpan'),
              ),
            ),
      body: Column(
        children: [
          ColoredBox(
            color: TetesStyle.night,
            child: Column(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 60),
                  child: Row(
                    children: [
                      const BackButton(color: Colors.white),
                      Expanded(
                        child: SkyHeader.heading(
                            scan == null ? 'Foto nota' : 'Ini isinya'),
                      ),
                      if (scan != null)
                        IconButton(
                          tooltip: 'Foto ulang',
                          color: Colors.white,
                          onPressed: _saving ? null : _retake,
                          icon: const Icon(Icons.photo_camera_outlined),
                        ),
                    ],
                  ),
                ),
                if (scan != null) _photo(context, scan),
                const SizedBox(height: 22, child: WaveEdge()),
              ],
            ),
          ),
          Expanded(
            child: _error != null
                ? TetesMessage(
                    title: 'Nota tidak terbaca',
                    mood: TetesMood.cemas,
                    actions: [
                      FilledButton(
                          onPressed: _retake, child: const Text('Foto ulang')),
                      // D-43: "isi manual" = kembali ke Catat.
                      TextButton(
                          onPressed: _manual, child: const Text('Isi manual')),
                    ],
                  )
                : scan == null
                    ? const TetesMessage(title: 'Tetes sedang membaca')
                    : Builder(
                        builder: (context) => _fields(context, scan.parsed),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _fields(BuildContext context, ParsedReceipt parsed) {
    final outs = [
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        if (c.type == TransactionType.outFlow && c.isActive) c,
    ];
    final glass = outs.where((c) => c.id == _categoryId).firstOrNull?.name;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      children: [
        if (_saveError case final error?)
          Text(
            error,
            style: TetesStyle.body(15,
                heavy: true, color: NyatetTokens.of(context).redText),
          ),
        _fieldRow('Nominal', _amount == null ? null : formatRupiah(_amount!),
            active: _active == _Field.amount,
            onTap: () => _editAmount(context)),
        _fieldRow('Tempat', _merchant,
            active: _active == _Field.merchant,
            onTap: () => _editMerchant(context)),
        _fieldRow('Tanggal', _dateRead ? formatTanggalWaktu(_date) : null,
            active: _active == _Field.date, onTap: _editDate),
        _fieldRow(
          'Gelas',
          glass,
          missing: 'Pilih gelas',
          leading: glass == null
              ? null
              : VesselIcon.look(ref.watch(glassLooksProvider).glass(glass),
                  size: 32),
          onTap: _pickCategory,
        ),
        if (parsed.items.isNotEmpty)
          TetesRow(
            strong: true,
            label: 'Barang',
            value: '${parsed.items.length} terbaca',
            onTap: () => _showItems(parsed.items),
          ),
      ],
    );
  }

  /// Satu isian nota; yang belum terbaca ditandai tanda seru dan warna kuning.
  Widget _fieldRow(
    String label,
    String? value, {
    required VoidCallback onTap,
    String missing = 'Belum terbaca',
    bool active = false,
    Widget? leading,
  }) =>
      Semantics(
        selected: active,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: active
                ? const Border(
                    bottom: BorderSide(color: TetesStyle.gold, width: 4))
                : null,
          ),
          child: TetesRow(
            strong: true,
            label: label,
            leading: value == null
                ? const Icon(Icons.error_outline_rounded,
                    size: 20, color: _amberText)
                : leading,
            value: value ?? missing,
            valueColor: value == null ? _amberText : null,
            onTap: onTap,
          ),
        ),
      );

  Widget _photo(BuildContext context, ReceiptScan scan) {
    final parsed = scan.parsed;
    final highlighted = {parsed.amountRow, parsed.dateRow, parsed.merchantRow};
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 220,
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
                                  ? TetesStyle.gold
                                  : Colors.white.withValues(alpha: 0.25),
                              width: isKey ? 3 : 1,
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
