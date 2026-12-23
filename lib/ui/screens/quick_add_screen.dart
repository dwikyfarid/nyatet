// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:image_picker/image_picker.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/transaction_service.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/date_field.dart';
import '../v2/state_views.dart';
import 'receipt_scan_screen.dart';
import 'split_screen.dart';

/// U3 — Catat (D-18/D-66): keypad sendiri, grid kategori 4×2, area field
/// bisa digulir, keypad + Simpan freeze. Target ketuk ≥48dp.
class QuickAddScreen extends ConsumerStatefulWidget {
  const QuickAddScreen({super.key, this.initialCategoryId});

  /// Kategori keluar yang langsung terpilih (dibuka dari gelas).
  final String? initialCategoryId;

  @override
  ConsumerState<QuickAddScreen> createState() => _QuickAddScreenState();
}

class _QuickAddScreenState extends ConsumerState<QuickAddScreen> {
  String _amount = '';
  String _type = TransactionType.outFlow;
  late String? _categoryId = widget.initialCategoryId;
  bool _fromGoal = false;
  String? _goalId;
  DateTime _date = DateTime.now();
  String _memberEmail = '';
  final _noteController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  double get _value {
    if (_amount.isEmpty) return 0;
    final normalized = _amount.replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(normalized) ?? 0;
  }

  String get _display {
    if (_amount.isEmpty) return 'Rp 0';
    final parts = _amount.split(',');
    final intPart = parts.first;
    final buffer = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) buffer.write('.');
      buffer.write(intPart[i]);
    }
    return 'Rp ${buffer.toString()}${parts.length > 1 ? ',${parts[1]}' : ''}';
  }

  void _tapKey(String key) {
    setState(() {
      _error = null;
      if (key == '⌫') {
        if (_amount.isNotEmpty) {
          _amount = _amount.substring(0, _amount.length - 1);
        }
      } else if (key == ',') {
        if (!_amount.contains(',')) {
          _amount = _amount.isEmpty ? '0,' : '$_amount,';
        }
      } else {
        final decimal = _amount.contains(',');
        if (decimal) {
          final decimals = _amount.split(',').last;
          if (decimals.length >= 2) return;
        }
        if (_amount.replaceAll('.', '').replaceAll(',', '').length >= 11) {
          return;
        }
        _amount += key;
      }
    });
  }

  Future<void> _save() async {
    if (_value <= 0) {
      setState(() => _error = 'Nominal wajib diisi');
      return;
    }
    if (_showGoalPocket && _fromGoal && _goalId == null) {
      setState(() => _error = 'Pilih tujuan dulu');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final policy = ref.read(accessPolicyProvider);
      await ref.read(transactionServiceProvider).createManual(
            policy: policy,
            date: _date,
            type: _type,
            amount: _value,
            categoryId: _categoryId,
            goalId: _showGoalPocket && _fromGoal ? _goalId : null,
            memberEmail: _memberEmail.isEmpty ? policy.email : _memberEmail,
            note: _noteController.text.trim().isEmpty
                ? null
                : _noteController.text.trim(),
          );
      ref.refreshMoneyProviders();
      if (!mounted) return;
      // Admin yang mencatat pemasukan langsung diajak membagi uangnya, kecuali
      // kantong belum dimulai (cutover belum diset). Transaksi sudah tersimpan:
      // kegagalan langkah bagi tidak boleh membuka Simpan lagi (duplikat).
      final navigator = Navigator.of(context);
      try {
        final openSplitAfter = _type == TransactionType.inFlow &&
            policy.canManagePockets &&
            await ref.read(familySettingsProvider).cutover() != null;
        if (mounted && openSplitAfter) {
          await openSplit(context, ref);
        }
      } catch (_) {
        // Abaikan: pembagian bisa dibuka lagi dari Kantong.
      }
      if (!mounted) return;
      navigator.pop(true);
    } on AccessDenied catch (e) {
      setState(() {
        _error = e.reason;
        _saving = false;
      });
    } on AllocationRuleViolation catch (e) {
      setState(() {
        _error = e.message;
        _saving = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Gagal menyimpan: $e';
        _saving = false;
      });
    }
  }

  /// Spec UI v2 §6.1: pilih Kamera/Galeri → layar "Hasil baca nota".
  /// Foto ulang = pilih lagi; Simpan = Catat ikut tertutup; Isi manual =
  /// tetap di Catat.
  Future<void> _scanReceipt() async {
    while (mounted) {
      final source = await showModalBottomSheet<ImageSource>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Kamera'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Galeri'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      );
      if (source == null || !mounted) return;
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (picked == null || !mounted) return;
      final outcome = await Navigator.of(context).push<ReceiptScanOutcome>(
        MaterialPageRoute(
          builder: (_) => ReceiptScanScreen(sourcePath: picked.path),
        ),
      );
      if (!mounted) return;
      if (outcome == ReceiptScanOutcome.retake) continue;
      if (outcome == ReceiptScanOutcome.saved) Navigator.of(context).pop(true);
      return;
    }
  }

  Widget _goalPocketSection() {
    final goals = [
      for (final p in ref.watch(goalsProvider).value ?? const <GoalProgress>[])
        if (p.goal.status == 'active') p,
    ];
    if (goals.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          key: const Key('catat-dari-tujuan'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Dari kantong tujuan'),
          value: _fromGoal,
          onChanged: (v) => setState(() {
            _fromGoal = v;
            if (!v) _goalId = null;
          }),
        ),
        if (_fromGoal)
          DropdownButtonFormField<String>(
            key: const Key('catat-pilih-tujuan'),
            isExpanded: true,
            initialValue: _goalId,
            decoration: const InputDecoration(
              labelText: 'Pilih tujuan',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final p in goals)
                DropdownMenuItem(
                  value: p.goal.id,
                  child: Text(
                    '${p.goal.name} · ${formatRupiah(p.collected)}',
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _goalId = v),
          ),
      ],
    );
  }

  /// "Dari kantong tujuan": hanya admin, Keluar, dan kantong sudah dimulai.
  bool get _showGoalPocket =>
      _type == TransactionType.outFlow &&
      ref.read(sessionProvider).isAdmin &&
      !ref.read(privateWalletProvider) &&
      ref.read(cutoverProvider).value != null;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    ref.watch(cutoverProvider);
    if (_memberEmail.isEmpty) _memberEmail = session.email;
    final categories = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Catat'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Tooltip(
              message:
                  'Foto nota / kwitansi, OCR mengisi nominal, tanggal, merchant',
              child: ActionChip(
                key: const Key('catat-foto-nota'),
                avatar: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Foto nota'),
                onPressed: _scanReceipt,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              children: [
                Text(
                  _display,
                  key: const Key('quick-add-amount'),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                          value: TransactionType.outFlow,
                          label: Text('▼ Keluar')),
                      ButtonSegment(
                          value: TransactionType.inFlow,
                          label: Text('▲ Masuk')),
                      ButtonSegment(
                          value: TransactionType.transfer,
                          label: Text('⇄ Transfer')),
                    ],
                    selected: {_type},
                    onSelectionChanged: (v) => setState(() {
                      _type = v.first;
                      // Kategori jenis lain tidak berlaku lagi.
                      _categoryId = null;
                      _fromGoal = false;
                      _goalId = null;
                    }),
                  ),
                ),
                if (_showGoalPocket) _goalPocketSection(),
                // Transfer antar-rekening sendiri tidak berkategori.
                if (_type != TransactionType.transfer) ...[
                  const SizedBox(height: 12),
                  Text('Kategori',
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  categories.when(
                    loading: () => const NyatetSkeletonCard(height: 120),
                    error: (e, _) => NyatetErrorSection(
                      message: 'Kategori gagal dimuat',
                      onRetry: () => ref.invalidate(categoriesProvider),
                    ),
                    data: (list) => _CategoryGrid(
                      // Hanya kategori sesuai jenis (Gaji tidak muncul di Keluar).
                      categories: [
                        for (final c in list)
                          if (c.type == _type) c,
                      ],
                      selected: _categoryId,
                      onSelected: (id) => setState(() => _categoryId = id),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                NyatetDateField(
                  label: 'Tanggal transaksi',
                  value: _date,
                  onPicked: (picked) => setState(() => _date = picked),
                ),
                TextField(
                  controller: _noteController,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
              ],
            ),
          ),
          _Keypad(onKey: _tapKey, onSave: _saving ? null : _save),
        ],
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<Category> categories;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final visible = categories.take(7).toList();
    // Pilihan dari "Lainnya" yang tidak ada di grid tetap terlihat terpilih.
    final extra = categories
        .where((c) => c.id == selected && !visible.contains(c))
        .firstOrNull;
    return Column(
      children: [
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.25,
          children: [
            for (final c in visible)
              _CategoryCell(
                label: c.name,
                selected: selected == c.id,
                onTap: () => onSelected(c.id),
              ),
            _CategoryCell(
              label: extra?.name ?? 'Lainnya',
              selected: extra != null,
              onTap: () async {
                final picked = await showModalBottomSheet<Category>(
                  context: context,
                  showDragHandle: true,
                  builder: (_) => ListView(
                    children: [
                      for (final c in categories)
                        ListTile(
                          minVerticalPadding: 16,
                          title: Text(c.name),
                          onTap: () => Navigator.of(ctxOrNull(context)).pop(c),
                        ),
                    ],
                  ),
                );
                if (picked != null) onSelected(picked.id);
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// Helper kecil agar tidak bergantung pada context di dalam builder sheet.
BuildContext ctxOrNull(BuildContext context) => context;

class _CategoryCell extends StatelessWidget {
  const _CategoryCell({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Kategori $label${selected ? ', terpilih' : ''}',
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).dividerColor,
            ),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(4),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey, required this.onSave});

  final ValueChanged<String> onKey;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    Widget key(String k) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Semantics(
              button: true,
              label: 'Tombol $k',
              child: SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: () => onKey(k),
                  child: Text(k),
                ),
              ),
            ),
          ),
        );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Column(
          children: [
            for (final row in const [
              ['1', '2', '3', '⌫'],
              ['4', '5', '6', '000'],
              ['7', '8', '9', '00'],
              [',', '0'],
            ])
              Row(
                children: [
                  for (final k in row) key(k),
                  // baris pendek diisi ruang kosong; jangan menduplikasi tombol
                  for (var i = row.length; i < 4; i++)
                    const Expanded(child: SizedBox()),
                ],
              ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton(
                onPressed: onSave,
                child: const Text('Simpan transaksi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
