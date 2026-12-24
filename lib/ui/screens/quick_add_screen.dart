// ignore_for_file: deprecated_member_use
import 'dart:async';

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
import '../v2/tetes_style.dart';
import '../widgets/hold_button.dart';
import '../widgets/pocket_glass.dart' show glassAmount;
import '../widgets/quick_record.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';
import 'receipt_scan_screen.dart';
import 'split_screen.dart';

/// U3 — Catat (D-18/D-66): keypad sendiri, gelas digeser menyamping, area
/// isian bisa digulir, keypad + simpan tetap di bawah. Ditutup dengan
/// [SavedEntry] bila ada yang tercatat.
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
  late DateTime _date = ref.read(nowProvider)();
  String _memberEmail = '';
  final _noteController = TextEditingController();
  bool _saving = false;
  String? _error;

  /// Sudah tercatat: layar "Glek!" tampil sebentar, lalu layar ini ditutup.
  SavedEntry? _done;
  Timer? _leaving;

  static const Duration _doneFor = Duration(milliseconds: 1300);

  @override
  void dispose() {
    _leaving?.cancel();
    _noteController.dispose();
    super.dispose();
  }

  double get _value => double.tryParse(_amount) ?? 0;

  void _tapKey(String key) {
    setState(() {
      _error = null;
      if (key == _backspace) {
        if (_amount.isNotEmpty) {
          _amount = _amount.substring(0, _amount.length - 1);
        }
        return;
      }
      final next = (_amount + key).replaceFirst(RegExp('^0+'), '');
      if (next.length <= 11) _amount = next;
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
      final id = await ref.read(transactionServiceProvider).createManual(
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
      final text = '$_entryName ${glassAmount(_value)} tercatat';
      // Admin yang mencatat pemasukan langsung diajak membagi uangnya, kecuali
      // kantong belum dimulai (cutover belum diset). Transaksi sudah tersimpan:
      // kegagalan langkah bagi tidak boleh membuka Simpan lagi (duplikat).
      final navigator = Navigator.of(context);
      var openSplitAfter = false;
      try {
        openSplitAfter = _type == TransactionType.inFlow &&
            policy.canManagePockets &&
            await ref.read(familySettingsProvider).cutover() != null;
        if (mounted && openSplitAfter) {
          await openSplit(context, ref);
        }
      } catch (_) {
        // Abaikan: pembagian bisa dibuka lagi dari Kantong.
      }
      if (!mounted) return;
      // Uangnya sudah dibagi ke gelas: "Batal" sesaat tidak lagi aman.
      if (openSplitAfter) return navigator.pop(SavedEntry(text));
      setState(() => _done = SavedEntry(text, id: id));
      _leaving = Timer(_doneFor, _leave);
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

  void _leave() {
    _leaving?.cancel();
    if (mounted) Navigator.of(context).pop(_done);
  }

  /// Nama catatan ini di kabar "tercatat": gelasnya, atau jenisnya.
  String get _entryName =>
      ref
          .read(categoriesProvider)
          .value
          ?.where((c) => c.id == _categoryId)
          .firstOrNull
          ?.name ??
      labelTipe(_type);

  /// Spec UI v2 §6.1: pilih Kamera/Galeri → layar "Hasil baca nota".
  /// Foto ulang = pilih lagi; Simpan = Catat ikut tertutup; Isi manual =
  /// tetap di Catat.
  Future<void> _scanReceipt(BuildContext themed) async {
    while (mounted) {
      if (!themed.mounted) return;
      final source = await showModalBottomSheet<ImageSource>(
        context: themed,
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
      if (source == null || !mounted || !themed.mounted) return;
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
      if (outcome == ReceiptScanOutcome.saved) {
        Navigator.of(context).pop(const SavedEntry('Nota tercatat'));
      }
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          key: const Key('catat-dari-tujuan'),
          contentPadding: const EdgeInsetsDirectional.only(start: 4),
          dense: true,
          title: Text('Dari wishlist', style: TetesStyle.body(14, heavy: true)),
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
            decoration: tetesInput('Pilih wishlist'),
            items: [
              for (final p in goals)
                DropdownMenuItem(
                  value: p.goal.id,
                  child: Text(
                    '${p.goal.name} · ${formatRupiah(p.collected)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _goalId = v),
          ),
      ],
    );
  }

  /// "Dari wishlist": hanya admin, Keluar, dan kantong sudah dimulai.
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
    // Papan ketik sistem terbuka (catatan): keypad angka memberi tempat.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final done = _done;

    return PopScope(
      canPop: done == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: TetesPage(
        top: done == null ? Colors.white : null,
        body: done != null
            ? _Glek(text: done.text, onTap: _leave)
            : Builder(
                builder: (context) => Column(
                  children: [
                    _bar(context),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: ConstrainedBox(
                            constraints:
                                BoxConstraints(minHeight: box.maxHeight),
                            child: IntrinsicHeight(child: _fields()),
                          ),
                        ),
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!typing) _Keypad(onKey: _tapKey),
                            const SizedBox(height: 8),
                            _saveButton(context),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _bar(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, end: 12),
          child: Row(
            children: [
              const BackButton(),
              Expanded(
                child: Text('Catat', style: TetesStyle.title(24)),
              ),
              FilledButton.icon(
                key: const Key('catat-foto-nota'),
                style: FilledButton.styleFrom(
                  backgroundColor: TetesStyle.cream,
                  minimumSize: const Size(48, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  textStyle: TetesStyle.body(14, heavy: true),
                ),
                onPressed: () => _scanReceipt(context),
                icon: const Icon(Icons.photo_camera_outlined, size: 20),
                label: const Text('Foto nota'),
              ),
            ],
          ),
        ),
      );

  Widget _fields() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TetesSegments<String>(
            keyPrefix: 'catat-jenis',
            items: const [
              (TransactionType.outFlow, 'Keluar'),
              (TransactionType.inFlow, 'Masuk'),
              (TransactionType.transfer, 'Pindah'),
            ],
            value: _type,
            onChanged: (v) => setState(() {
              if (v == _type) return;
              _type = v;
              _error = null;
              // Kategori jenis lain tidak berlaku lagi.
              _categoryId = null;
              _fromGoal = false;
              _goalId = null;
            }),
          ),
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: _short ? 60 : 92),
              child: _amountRow(),
            ),
          ),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                error,
                textAlign: TextAlign.center,
                style: TetesStyle.body(
                  15,
                  heavy: true,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          // Pindah antar-rekening sendiri tidak berkategori.
          if (_type != TransactionType.transfer)
            ref.watch(categoriesProvider).when(
                  loading: () => const NyatetSkeletonCard(height: 88),
                  error: (e, _) => NyatetErrorSection(
                    message: 'Gelas gagal dimuat',
                    onRetry: () => ref.invalidate(categoriesProvider),
                  ),
                  data: (list) => _GlassStrip(
                    // Hanya kategori sesuai jenis (Gaji tidak di Keluar).
                    categories: _mostUsedFirst([
                      for (final c in list)
                        if (c.type == _type) c,
                    ]),
                    selected: _categoryId,
                    onSelected: (id) => setState(() => _categoryId = id),
                  ),
                ),
          if (_showGoalPocket) _goalPocketSection(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                NyatetDateField(
                  label: 'Tanggal transaksi',
                  value: _date,
                  onPicked: (picked) => setState(() {
                    // Hari ini tetap memakai jam sekarang.
                    final now = ref.read(nowProvider)();
                    _date = DateUtils.isSameDay(picked, now) ? now : picked;
                  }),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F3FB),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Text(
                      DateUtils.isSameDay(_date, ref.read(nowProvider)())
                          ? 'Hari ini'
                          : NyatetDateField.display(_date),
                      style: TetesStyle.body(14, heavy: true),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _noteController,
                    style: TetesStyle.body(16),
                    decoration: tetesInput('Catatan'),
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  /// Yang paling sering dicatat di depan; sisanya urutan semula.
  List<Category> _mostUsedFirst(List<Category> list) {
    final uses = <String, int>{};
    for (final t in ref.watch(recordHistoryProvider).value ?? const []) {
      if (t.categoryId case final String id) uses[id] = (uses[id] ?? 0) + 1;
    }
    int count(Category c) => uses[c.id] ?? 0;
    return [
      for (final (_, c) in list.indexed.toList()
        ..sort((a, b) {
          final byUse = count(b.$2).compareTo(count(a.$2));
          return byUse != 0 ? byUse : a.$1.compareTo(b.$1);
        }))
        c,
    ];
  }

  /// HP pendek: jarak dirapatkan supaya gelas tetap terlihat.
  bool get _short => MediaQuery.sizeOf(context).height < 700;

  Widget _amountRow() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Tetes(
            mood: _error != null
                ? TetesMood.cemas
                : _value > 0
                    ? TetesMood.senang
                    : TetesMood.tidur,
            width: _short ? 48 : 70,
          ),
          const SizedBox(width: 12),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatRupiah(_value),
                key: const Key('quick-add-amount'),
                maxLines: 1,
                softWrap: false,
                style: TetesStyle.title(42),
              ),
            ),
          ),
        ],
      );

  Widget _saveButton(BuildContext context) => AnimatedOpacity(
        opacity: _value > 0 ? 1 : 0.45,
        duration: const Duration(milliseconds: 150),
        child: HoldButton(
          key: const Key('catat-simpan'),
          semanticLabel: 'Simpan ${labelTipe(_type)} ${formatRupiah(_value)}',
          color: TetesStyle.gold,
          fillColor: TetesStyle.goldDeep,
          radius: 28,
          minHeight: 56,
          onHeld: () async {
            if (!_saving) await _save();
          },
          child: Text(
            'Tahan untuk simpan',
            style: TetesStyle.title(18, color: TetesStyle.ink),
          ),
        ),
      );
}

/// Gelas berjajar, digeser menyamping; yang terpilih dibawa ke pandangan.
class _GlassStrip extends ConsumerStatefulWidget {
  const _GlassStrip({
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<Category> categories;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  ConsumerState<_GlassStrip> createState() => _GlassStripState();
}

class _GlassStripState extends ConsumerState<_GlassStrip> {
  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Dibuka dari gelas: gelas itu bisa berada di luar layar.
    if (widget.selected == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selectedKey.currentContext;
      if (target != null) Scrollable.ensureVisible(target, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);
    final looks = ref.watch(glassLooksProvider);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          for (final c in widget.categories)
            KeyedSubtree(
              key: c.id == widget.selected ? _selectedKey : ValueKey(c.id),
              child: _GlassChoice(
                name: c.name,
                vessel: looks.txn(c.type, c.name),
                width: 88 * scale,
                selected: c.id == widget.selected,
                onTap: () => widget.onSelected(c.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _GlassChoice extends StatelessWidget {
  const _GlassChoice({
    required this.name,
    required this.vessel,
    required this.width,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final GlassLook vessel;
  final double width;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Gelas $name${selected ? ', terpilih' : ''}',
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? vessel.soft : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: selected
              ? BorderSide(color: vessel.dark, width: 3)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: width,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 7),
              child: Column(
                children: [
                  VesselIcon.look(vessel,
                      size: 50, level: selected ? 0.75 : 0.45),
                  const SizedBox(height: 3),
                  Text(
                    // Nama gabungan boleh patah di garis miringnya.
                    name.replaceAll('/', '/\u200B'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TetesStyle.body(13, heavy: selected),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const String _backspace = '⌫';

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey});

  final ValueChanged<String> onKey;

  @override
  Widget build(BuildContext context) {
    // HP pendek: tombol sedikit lebih rendah, tetap ≥48dp.
    final height = MediaQuery.sizeOf(context).height < 700 ? 48.0 : 54.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['000', '0', _backspace],
        ])
          Row(
            spacing: 8,
            children: [
              for (final k in row)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: k == _backspace ? 'Hapus angka' : k,
                    excludeSemantics: true,
                    onTap: () => onKey(k),
                    child: Material(
                      key: Key('angka-$k'),
                      color: const Color(0xFFF1F3FB),
                      borderRadius: BorderRadius.circular(20),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onKey(k),
                        child: SizedBox(
                          height: height,
                          child: Center(
                            child: k == _backspace
                                ? const Icon(Icons.backspace_outlined)
                                : Text(k, style: TetesStyle.title(24)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Selesai mencatat: Tetes menelan catatannya. Ketuk = langsung lanjut.
class _Glek extends StatelessWidget {
  const _Glek({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        button: true,
        label: text,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          key: const Key('glek'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ColoredBox(
            color: SkyColors.of(context).sky,
            child: SizedBox.expand(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.6, end: 1),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 600),
                      curve: Curves.elasticOut,
                      builder: (context, v, child) =>
                          Transform.scale(scale: v, child: child),
                      child: const CustomPaint(
                        size: Size(180, 206),
                        painter: TetesPainter(TetesMood.girang),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('Glek!',
                        style: TetesStyle.title(34, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: TetesStyle.body(17, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
