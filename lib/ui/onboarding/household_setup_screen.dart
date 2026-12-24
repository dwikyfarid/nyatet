// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
import '../v2/tokens.dart';
import '../widgets/amount_dialog.dart';
import '../widgets/glass_picker.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';
import '../../domain/onboarding/onboarding_step.dart';
import 'step_screens.dart';

Future<bool> _hasActiveGoal(AppDatabase db) async =>
    (await (db.select(db.goals)
          ..where(
            (g) => g.isDeleted.equals(false) & g.status.equals('active'),
          )
          ..limit(1))
        .getSingleOrNull()) !=
    null;

final _hasGoalProvider = FutureProvider.autoDispose<bool>(
    (ref) => _hasActiveGoal(ref.watch(databaseProvider)));

/// Langkah "Impian & gelas" di gerbang onboarding (admin saja), dua halaman:
/// uang dan satu impian, lalu gelas pertama dengan jatah dan bentuknya.
/// Simpan memulai pemakaian kantong; gerbang lanjut sendiri setelah refresh.
class HouseholdSetupScreen extends ConsumerStatefulWidget {
  /// Membuat layar setup.
  const HouseholdSetupScreen({super.key});

  @override
  ConsumerState<HouseholdSetupScreen> createState() =>
      _HouseholdSetupScreenState();
}

class _HouseholdSetupScreenState extends ConsumerState<HouseholdSetupScreen> {
  final _income = TextEditingController();
  final _opening = TextEditingController();
  final _goalName = TextEditingController();
  final _goalTarget = TextEditingController();
  final _goalMonthly = TextEditingController();

  /// Isi halaman gelas; null = kategori belum termuat.
  List<_Glass>? _glasses;

  /// Gelas bawaan yang dibuang: dinonaktifkan saat disimpan.
  final _dropped = <String>{};
  bool _picking = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _income,
      _opening,
      _goalName,
      _goalTarget,
      _goalMonthly,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Keluarga lama yang sudah punya impian aktif tidak ditanya lagi.
  bool get _needGoal => !(ref.read(_hasGoalProvider).value ?? false);

  List<_Glass> _glassesFrom(List<Category>? categories) {
    if (_glasses == null && categories != null) {
      _glasses = [
        for (final c in categories)
          if (c.type == TransactionType.outFlow && c.isActive)
            _Glass(id: c.id, name: c.name, look: GlassLook.decode(c.icon)),
      ];
    }
    return _glasses ?? const [];
  }

  Future<void> _save() async {
    final db = ref.read(databaseProvider);
    final policy = ref.read(accessPolicyProvider);
    final repo = ref.read(allocationRepositoryProvider);
    final settings = ref.read(familySettingsProvider);
    final pockets = ref.read(pocketRepositoryProvider);
    final now = ref.read(nowProvider)();
    final budgets = ref.read(budgetRepositoryProvider);
    final glasses = _glasses ?? const <_Glass>[];
    if (!glasses.any((g) => g.limit > 0)) {
      return _fail('Isi jatah minimal satu gelas.');
    }
    final needGoal = !await _hasActiveGoal(db);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // Tiap langkah aman diulang; cutover paling akhir = penanda selesai.
      if (needGoal) {
        await repo.createGoal(
          policy: policy,
          name: _goalName.text.trim(),
          targetAmount: parseRupiah(_goalTarget.text),
          monthlyAllocation: parseRupiah(_goalMonthly.text),
        );
      }
      final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      for (final id in _dropped) {
        await budgets.deactivateCategory(policy: policy, id: id);
      }
      for (final g in glasses) {
        if (g.id case final id?) {
          if (g.touched) {
            await budgets.updateCategory(
                policy: policy, id: id, name: g.name, icon: g.look?.encode());
          }
        } else {
          // Id disimpan supaya coba lagi tidak menggandakan gelasnya.
          g.id = await budgets.createCategory(
            policy: policy,
            name: g.name,
            type: TransactionType.outFlow,
            icon: g.look?.encode() ?? '',
          );
        }
        if (g.limit > 0) {
          await repo.setAllocation(
            policy: policy,
            monthKey: month,
            categoryId: g.id!,
            amount: g.limit,
          );
        }
      }
      await settings.save(incomeEstimate: parseRupiah(_income.text));
      if (await settings.cutover() == null) {
        await pockets.startCutover(
            openingBalance: parseRupiah(_opening.text), at: now);
      }
      if (!mounted) return;
      ref
        ..invalidate(categoriesProvider)
        ..refreshMoneyProviders();
      await ref.read(onboardingStatusProvider.notifier).refresh();
    } on AllocationRuleViolation catch (e) {
      _fail(e.message);
    } on StateError catch (e) {
      _fail(e.message);
    } catch (e, st) {
      debugPrint('Setup rumah tangga gagal: $e\n$st');
      _fail('Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  /// Isian halaman pertama; null = sudah lengkap.
  String? _firstPageProblem() {
    if (parseRupiah(_income.text) <= 0) return 'Isi uang masuk per bulan.';
    if (_opening.text.trim().isEmpty) {
      return 'Isi uang yang ada sekarang (boleh Rp 0).';
    }
    if (_needGoal) {
      if (_goalName.text.trim().isEmpty) return 'Isi nama impian.';
      if (parseRupiah(_goalTarget.text) <= 0) return 'Isi harga impian.';
    }
    return null;
  }

  void _next() {
    FocusManager.instance.primaryFocus?.unfocus();
    final problem = _firstPageProblem();
    setState(() {
      _error = problem;
      _picking = problem == null;
    });
  }

  void _back() => setState(() {
        _picking = false;
        _error = null;
      });

  Widget _money(String key, String label, TextEditingController c) =>
      TetesField(
        label: label,
        child: TextField(
          key: Key(key),
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            RupiahInputFormatter(),
          ],
          style: TetesStyle.title(18),
          decoration: tetesInput('0').copyWith(
            prefixText: 'Rp ',
            prefixStyle: TetesStyle.title(18, color: TetesStyle.ink),
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final glasses = _glassesFrom(ref.watch(categoriesProvider).value);
    ref.watch(_hasGoalProvider);
    return PopScope(
      canPop: !_picking,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _back();
      },
      child: TetesPage(
        bottom: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error case final error?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    error,
                    textAlign: TextAlign.center,
                    style: TetesStyle.body(15,
                        heavy: true, color: NyatetTokens.of(context).redText),
                  ),
                ),
              FilledButton(
                key: const Key('setup-lanjut'),
                style: tetesPill(TetesStyle.gold, TetesStyle.ink),
                onPressed: _saving
                    ? null
                    : _picking
                        ? _save
                        : _next,
                child: Text(_picking ? 'Simpan' : 'Lanjut'),
              ),
            ],
          ),
        ),
        body: _picking ? _pickPage(glasses) : _moneyPage(),
      ),
    );
  }

  Widget _moneyPage() {
    final carried = ref.watch(carriedGoalSavingsProvider).value ?? 0;
    return ListView(
      key: const PageStorageKey('setup-uang'),
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        SkyHeader(
          title: SkyHeader.heading('Mulai dari sini'),
          actions: const [StepDrops(OnboardingStep.householdSetup)],
          child: Text(
            'Kira-kira saja dulu.',
            style: TetesStyle.body(16, heavy: true, color: Colors.white),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _money('setup-income', 'Uang masuk per bulan', _income),
              _money('setup-opening', 'Uang yang ada sekarang, semua rekening',
                  _opening),
              if (carried > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    '${formatRupiah(carried)} di antaranya sudah untuk impian',
                    style: TetesStyle.body(14, color: TetesStyle.grey),
                  ),
                ),
              if (_needGoal) ...[
                const SizedBox(height: 6),
                Text('Satu impian', style: TetesStyle.title(19)),
                const SizedBox(height: 10),
                TetesField(
                  label: 'Nama',
                  child: TextField(
                    key: const Key('setup-goal-name'),
                    controller: _goalName,
                    textCapitalization: TextCapitalization.sentences,
                    style: TetesStyle.body(16, heavy: true),
                    decoration: tetesInput('Dana sekolah'),
                  ),
                ),
                _money('setup-goal-target', 'Harga', _goalTarget),
                _money('setup-goal-monthly',
                    'Sisihkan per bulan (boleh kosong)', _goalMonthly),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _pickPage(List<_Glass> glasses) {
    final left = parseRupiah(_income.text) -
        glasses.fold(0.0, (sum, g) => sum + g.limit) -
        (_needGoal ? parseRupiah(_goalMonthly.text) : 0);
    // Kepala tidak ikut menggulir: sisanya selalu terlihat saat mengisi.
    return Column(
      children: [
        SkyHeader(
          onBack: _saving ? () {} : _back,
          title: SkyHeader.heading('Pilih gelasmu'),
          actions: const [StepDrops(OnboardingStep.householdSetup)],
          mood: left < 0 ? TetesMood.cemas : TetesMood.senang,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Belum dijatah',
                  style: TetesStyle.body(15, color: Colors.white)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatRupiah(left),
                  key: const Key('setup-sisa'),
                  style: TetesStyle.title(30, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        Expanded(
            child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Ketuk gelas untuk mengisi jatah dan ganti bentuknya',
                  style: TetesStyle.body(15)),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, box) {
                  // Huruf besar: dua per baris supaya nama tidak patah.
                  final columns =
                      MediaQuery.textScalerOf(context).scale(1) > 1.15 ? 2 : 3;
                  final width = (box.maxWidth - 10 * (columns - 1)) / columns;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final g in glasses)
                        SizedBox(
                          width: width,
                          child: _GlassCard(
                            glass: g,
                            onTap: () => _edit(context, g, glasses),
                          ),
                        ),
                      SizedBox(
                        width: width,
                        child: _GlassCard(
                          onTap: () => _edit(context, null, glasses),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        )),
      ],
    );
  }

  Future<void> _edit(
      BuildContext context, _Glass? glass, List<_Glass> all) async {
    final draft = glass?.copy() ?? _Glass(name: '');
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _GlassSheet(
        glass: draft,
        isNew: glass == null,
        taken: {
          for (final g in all)
            if (g != glass) g.name.toLowerCase(),
        },
      ),
    );
    if (done == null || !mounted) return;
    setState(() {
      _error = null;
      if (glass == null) {
        if (done) _glasses!.add(draft);
      } else if (done) {
        _glasses![_glasses!.indexOf(glass)] = draft..touched = true;
      } else {
        // Yang sudah tersimpan dinonaktifkan saat "Simpan", tidak dihapus.
        _glasses!.remove(glass);
        if (glass.id case final id?) _dropped.add(id);
      }
    });
  }
}

/// Satu gelas yang sedang disiapkan; belum disimpan sampai "Simpan".
class _Glass {
  _Glass({this.id, required this.name, this.look, this.limit = 0});

  /// null = gelas baru yang belum tersimpan.
  String? id;
  String name;

  /// null = bentuk mengikuti namanya.
  GlassLook? look;
  double limit;
  bool touched = false;

  GlassLook get shown => look ?? GlassLook.of(Vessel.forName(name));

  _Glass copy() => _Glass(id: id, name: name, look: look, limit: limit);
}

/// Kartu satu gelas; tanpa [glass] = tombol tambah.
class _GlassCard extends StatelessWidget {
  const _GlassCard({this.glass, required this.onTap});

  final _Glass? glass;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = glass;
    return Semantics(
      button: true,
      label: g == null
          ? 'Tambah gelas'
          : '${g.name}, jatah ${formatRupiah(g.limit)}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        key: Key('setup-gelas-${g?.id ?? g?.name ?? 'baru'}'),
        color: g?.shown.soft ?? kTetesSoft,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 142),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
              child: g == null
                  ? const Icon(Icons.add_rounded, size: 36)
                  : Column(
                      children: [
                        VesselIcon.look(
                          g.shown,
                          size: 60,
                          level: g.limit > 0 ? 0.65 : 0.12,
                          face: g.limit > 0
                              ? VesselFace.senang
                              : VesselFace.tidur,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          // Boleh patah di garis miring: Listrik/Air/Internet.
                          g.name.replaceAll('/', '/\u200B'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TetesStyle.body(14, heavy: true),
                        ),
                        Text(
                          g.limit > 0 ? limitAmount(g.limit) : 'Belum ada',
                          style: g.limit > 0
                              ? TetesStyle.title(16)
                              : TetesStyle.body(14, color: TetesStyle.grey),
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

/// Nama, jatah, dan bentuk satu gelas. Menutup dengan `true` = pakai,
/// `false` = buang, null = batal.
class _GlassSheet extends StatefulWidget {
  const _GlassSheet({
    required this.glass,
    required this.isNew,
    required this.taken,
  });

  /// Salinan yang langsung diubah lembar ini.
  final _Glass glass;
  final bool isNew;
  final Set<String> taken;

  @override
  State<_GlassSheet> createState() => _GlassSheetState();
}

class _GlassSheetState extends State<_GlassSheet> {
  late final _name = TextEditingController(text: widget.glass.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _pick(GlassLook look) => setState(() {
        final g = widget.glass;
        // Dompet dan bank sekaligus menjadi nama selama belum diketik.
        if (g.name.trim().isEmpty || g.name == g.look?.vessel.tag) {
          g.name = look.vessel.tag ?? '';
          _name.text = g.name;
        }
        g.look = look;
      });

  @override
  Widget build(BuildContext context) {
    final g = widget.glass;
    final look = g.shown;
    final name = g.name.trim();
    final taken = widget.taken.contains(name.toLowerCase());
    void setLimit(double v) => setState(() => g.limit = v);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
            bottom: 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: VesselIcon.look(look,
                        size: 92, level: 0.65, face: VesselFace.senang),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      children: [
                        TextField(
                          key: const Key('setup-gelas-nama'),
                          controller: _name,
                          textCapitalization: TextCapitalization.sentences,
                          style: TetesStyle.title(18),
                          decoration: tetesInput('Nama gelas'),
                          onChanged: (v) => setState(() => g.name = v),
                        ),
                        const SizedBox(height: 8),
                        AmountStepper(
                          name: name,
                          text: limitAmount(g.limit),
                          color: look.soft,
                          onMinus: g.limit <= 0
                              ? null
                              : () => setLimit(
                                  AmountStepper.next(g.limit, up: false)),
                          onPlus: () =>
                              setLimit(AmountStepper.next(g.limit, up: true)),
                          onType: () async {
                            final v = await askAmount(context,
                                title: 'Jatah sebulan', initial: g.limit);
                            if (v != null && mounted) setLimit(v);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (taken)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Text(
                  'Nama ini sudah dipakai',
                  style: TetesStyle.body(14,
                      color: NyatetTokens.of(context).redText),
                ),
              ),
            GlassPicker(look: look, onChanged: _pick),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Row(
                spacing: 10,
                children: [
                  if (!widget.isNew)
                    FilledButton(
                      style: tetesPill(
                          const Color(0xFFFFDEDB), const Color(0xFF9C2A23)),
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Buang'),
                    ),
                  Expanded(
                    child: FilledButton(
                      style: tetesPill(TetesStyle.gold, TetesStyle.ink),
                      onPressed: name.isEmpty || taken
                          ? null
                          : () {
                              g.name = name;
                              Navigator.of(context).pop(true);
                            },
                      child: const Text('Selesai'),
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
