// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
import '../widgets/amount_dialog.dart';
import '../widgets/glass_picker.dart';
import '../widgets/quick_record.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';

Future<void> openGlassForm(
  BuildContext context, {
  Category? category,
  String type = TransactionType.outFlow,
}) =>
    Navigator.of(context).push<void>(
      tetesRoute(context, GlassFormScreen(category: category, type: type)),
    );

/// Gelas baru atau ubah gelas: nama, bentuk, warna, dan jatah bulan ini.
/// Sumber uang masuk hanya punya nama.
class GlassFormScreen extends ConsumerStatefulWidget {
  const GlassFormScreen({
    super.key,
    this.category,
    this.type = TransactionType.outFlow,
  });

  /// Null = baru, dengan jenis [type].
  final Category? category;
  final String type;

  @override
  ConsumerState<GlassFormScreen> createState() => _GlassFormScreenState();
}

class _GlassFormScreenState extends ConsumerState<GlassFormScreen> {
  late final Category? _category = widget.category;
  late final _name = TextEditingController(text: _category?.name ?? '');
  late final bool _spends =
      (_category?.type ?? widget.type) == TransactionType.outFlow;

  /// null = belum dipilih, bentuk mengikuti namanya.
  late GlassLook? _chosen = GlassLook.decode(_category?.icon ?? '');

  /// null = belum diubah.
  double? _limit;
  int _cheers = 0;
  bool _saving = false;

  GlassLook get _look => _chosen ?? GlassLook.of(Vessel.forName(_name.text));

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _pick(GlassLook look) => setState(() {
        final wallet = _chosen?.vessel.tag;
        final typed = _name.text.trim();
        // Dompet dan bank sekaligus menjadi nama selama belum diketik.
        if (look.vessel.tag case final tag? when typed.isEmpty) {
          _name.text = tag;
        } else if (wallet != null && typed == wallet) {
          _name.text = look.vessel.tag ?? '';
        }
        _chosen = look;
        _cheers++;
      });

  Future<void> _save(BuildContext context) async {
    final recorder = QuickRecorder.of(context);
    final navigator = Navigator.of(context);
    final repo = ref.read(budgetRepositoryProvider);
    final policy = ref.read(accessPolicyProvider);
    final name = _name.text.trim();
    final icon = _spends ? _chosen?.encode() : null;
    setState(() => _saving = true);
    var saved = false;
    try {
      final String id;
      if (_category case final c?) {
        id = c.id;
        await repo.updateCategory(
            policy: policy, id: id, name: name, icon: icon);
      } else {
        id = await repo.createCategory(
          policy: policy,
          name: name,
          type: widget.type,
          icon: icon ?? '',
        );
      }
      saved = true;
      if (_limit case final limit? when _spends) {
        await ref.read(allocationRepositoryProvider).setAllocation(
              policy: policy,
              monthKey: ref.read(selectedMonthProvider),
              categoryId: id,
              amount: limit,
            );
      }
      recorder.hint('$name disimpan');
    } on AllocationRuleViolation catch (e) {
      recorder.warn(
          saved ? '$name disimpan, jatahnya belum: ${e.message}' : e.message);
      if (!saved) {
        if (mounted) setState(() => _saving = false);
        return;
      }
    }
    _refresh();
    navigator.pop();
  }

  void _refresh() {
    ref
      ..invalidate(categoriesProvider)
      ..refreshMoneyProviders();
  }

  Future<void> _toggleActive(BuildContext context, Category c) async {
    final recorder = QuickRecorder.of(context);
    final navigator = Navigator.of(context);
    final repo = ref.read(budgetRepositoryProvider);
    final policy = ref.read(accessPolicyProvider);
    if (c.isActive) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text('Nonaktifkan ${c.name}?', style: TetesStyle.title(21)),
          content: Text(_spends
              ? 'Isinya kembali ke Belum dibagi. Riwayatnya tetap ada.'
              : 'Riwayatnya tetap ada.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: const Text('Nonaktifkan'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    try {
      if (c.isActive) {
        await repo.deactivateCategory(policy: policy, id: c.id);
      } else {
        await repo.updateCategory(policy: policy, id: c.id, isActive: true);
      }
    } on AllocationRuleViolation catch (e) {
      recorder.warn(e.message);
      return;
    }
    _refresh();
    navigator.pop();
    recorder.hint('${c.name} ${c.isActive ? 'dinonaktifkan' : 'aktif lagi'}');
  }

  @override
  Widget build(BuildContext context) {
    final rows = ref.watch(allocationRowsProvider).value ?? const <Budget>[];
    final limit = _limit ??
        rows
            .where((b) => b.categoryId == _category?.id)
            .map((b) => b.allocatedAmount)
            .firstOrNull ??
        0;
    final name = _name.text.trim();
    final type = _category?.type ?? widget.type;
    final taken = (ref.watch(categoriesProvider).value ?? const <Category>[])
        .any((c) =>
            c.id != _category?.id &&
            c.type == type &&
            c.name.toLowerCase() == name.toLowerCase());
    final look = _spends ? _look : GlassLook.of(Vessel.lumbung);
    final still = MediaQuery.disableAnimationsOf(context);
    final title = switch ((_category == null, _spends)) {
      (true, true) => 'Gelas baru',
      (false, true) => 'Ubah gelas',
      (true, false) => 'Sumber baru',
      (false, false) => 'Ubah sumber',
    };
    void setLimit(double v) => setState(() => _limit = v);

    return TetesPage(
      top: look.soft,
      bottom: Builder(
        builder: (context) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              key: const Key('gelas-simpan'),
              style: tetesPill(TetesStyle.gold, TetesStyle.ink),
              onPressed: _saving || name.isEmpty || taken
                  ? null
                  : () => _save(context),
              child: const Text('Simpan'),
            ),
          ),
        ),
      ),
      body: Builder(
        builder: (context) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            ColoredBox(
              color: look.soft,
              child: Stack(
                children: [
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: -1,
                    height: 22,
                    child: WaveEdge(),
                  ),
                  Column(
                    children: [
                      SizedBox(
                        height: 60,
                        child: Row(
                          children: [
                            const SizedBox(width: 4),
                            const BackButton(),
                            Text(title, style: TetesStyle.title(24)),
                          ],
                        ),
                      ),
                      // Melompat tiap kali rupanya diganti.
                      TweenAnimationBuilder<double>(
                        key: ValueKey(_cheers),
                        tween: Tween(
                            begin: _cheers == 0 || still ? 1 : 0.7, end: 1),
                        duration: still
                            ? Duration.zero
                            : const Duration(milliseconds: 500),
                        curve: Curves.easeOutBack,
                        builder: (_, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: VesselIcon.look(
                          look,
                          size: 140,
                          level: 0.65,
                          face: _cheers == 0
                              ? VesselFace.biasa
                              : VesselFace.senang,
                        ),
                      ),
                      const SizedBox(height: 36),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: TextField(
                key: const Key('gelas-nama'),
                controller: _name,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.sentences,
                style: TetesStyle.title(21),
                decoration: tetesInput(_spends ? 'Nama gelas' : 'Nama sumber'),
                onChanged: (_) => setState(() {}),
              ),
            ),
            if (taken)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Text(
                  'Nama ini sudah dipakai',
                  textAlign: TextAlign.center,
                  style: TetesStyle.body(14, color: const Color(0xFFBA1A1A)),
                ),
              ),
            if (_spends) ...[
              GlassPicker(look: look, onChanged: _pick),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    Expanded(
                      child:
                          Text('Jatah bulan ini', style: TetesStyle.title(17)),
                    ),
                    AmountStepper(
                      name: name,
                      text: limitAmount(limit),
                      color: look.soft,
                      onMinus: limit <= 0
                          ? null
                          : () =>
                              setLimit(AmountStepper.next(limit, up: false)),
                      onPlus: () =>
                          setLimit(AmountStepper.next(limit, up: true)),
                      onType: () async {
                        final v = await askAmount(context,
                            title: 'Jatah bulan ini', initial: limit);
                        if (v != null && mounted) setLimit(v);
                      },
                    ),
                  ],
                ),
              ),
            ],
            if (_category case final c?)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: FilledButton(
                  key: const Key('gelas-aktif'),
                  style: c.isActive
                      ? tetesPill(
                          const Color(0xFFFFDEDB), const Color(0xFF9C2A23))
                      : tetesPill(kTetesSoft, SkyColors.of(context).deep),
                  onPressed: () => _toggleActive(context, c),
                  child: Text(c.isActive ? 'Nonaktifkan' : 'Aktifkan lagi'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
