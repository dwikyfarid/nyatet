// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/wishlist_math.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/date_field.dart';
import '../v2/tetes_style.dart';
import '../widgets/quick_record.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';

/// Impian baru atau ubah impian dalam satu layar. Sekali timba dan bulan
/// tercapai saling menghitung.
class WishFormScreen extends ConsumerStatefulWidget {
  const WishFormScreen({super.key, this.goal, this.name});

  /// Null = impian baru.
  final Goal? goal;

  /// Nama awal untuk impian baru.
  final String? name;

  @override
  ConsumerState<WishFormScreen> createState() => _WishFormScreenState();
}

class _WishFormScreenState extends ConsumerState<WishFormScreen> {
  static const _ideas = ['Umroh', 'Sekolah', 'Dana darurat', 'Rumah'];

  late final Goal? _goal = widget.goal;
  late final _name =
      TextEditingController(text: _goal?.name ?? widget.name ?? '');
  late final _price = TextEditingController(text: _digits(_goal?.targetAmount));
  late final _each = TextEditingController(
    text: _digits(switch (_goal) {
      final g? => g.rhythmAmount > 0 ? g.rhythmAmount : g.monthlyAllocation,
      null => null,
    }),
  );
  late TimbaRhythm _rhythm = TimbaRhythm.parse(_goal?.rhythm);

  /// Bulan yang dipilih sendiri; null = dihitung dari sekali timba.
  late DateTime? _due = _goal?.dueDate?.toLocal();
  bool _saving = false;

  static String _digits(double? v) =>
      v == null || v == 0 ? '' : formatRupiah(v).replaceFirst('Rp ', '');

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _each.dispose();
    super.dispose();
  }

  double get _remaining {
    final id = _goal?.id;
    final collected = id == null
        ? 0.0
        : ref
                .read(goalsProvider)
                .value
                ?.where((p) => p.goal.id == id)
                .firstOrNull
                ?.collected ??
            0.0;
    final left = parseRupiah(_price.text) - collected;
    return left < 0 ? 0 : left;
  }

  /// Bulan tercapai berubah: hitung ulang sekali timba.
  void _applyDue() {
    final due = _due;
    if (due == null || _remaining <= 0) return;
    _each.text = _digits(timbaAmountFor(
      remaining: _remaining,
      rhythm: _rhythm,
      target: due,
      now: ref.read(nowProvider)(),
    ));
  }

  Future<void> _save(BuildContext context) async {
    setState(() => _saving = true);
    final repo = ref.read(allocationRepositoryProvider);
    final policy = ref.read(accessPolicyProvider);
    final each = parseRupiah(_each.text);
    final name = _name.text.trim();
    final price = parseRupiah(_price.text);
    final recorder = QuickRecorder.of(context);
    final navigator = Navigator.of(context);
    try {
      if (_goal case final goal?) {
        await repo.updateGoal(
          policy: policy,
          id: goal.id,
          name: name,
          targetAmount: price,
          monthlyAllocation: _rhythm.monthlyEquivalent(each),
          rhythm: _rhythm.code,
          rhythmAmount: each,
          dueDate: _due,
        );
      } else {
        await repo.createGoal(
          policy: policy,
          name: name,
          targetAmount: price,
          monthlyAllocation: _rhythm.monthlyEquivalent(each),
          rhythm: _rhythm.code,
          rhythmAmount: each,
          dueDate: _due,
        );
      }
    } on AllocationRuleViolation catch (e) {
      recorder.warn(e.message);
      if (mounted) setState(() => _saving = false);
      return;
    }
    ref.invalidate(goalsProvider);
    navigator.pop();
    recorder.hint('$name disimpan');
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(nowProvider)();
    final countdown = timbaCountdown(
      remaining: _remaining,
      rhythm: _rhythm,
      rhythmAmount: parseRupiah(_each.text),
      monthlyAllocation: 0,
    );
    final finish = _due ?? countdown?.finishMonth(now);
    final ready = !_saving &&
        _name.text.trim().isNotEmpty &&
        parseRupiah(_price.text) > 0;

    return TetesPage(
      bottom: Builder(
        builder: (context) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              key: const Key('wish-save'),
              style: tetesPill(TetesStyle.gold, TetesStyle.ink),
              onPressed: ready ? () => _save(context) : null,
              child: const Text('Simpan'),
            ),
          ),
        ),
      ),
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.zero,
          children: [
            SkyHeader(
              title: SkyHeader.heading(
                  _goal == null ? 'Impian baru' : 'Ubah impian'),
              child: Text('Mau nabung buat apa?',
                  style: TetesStyle.body(17, color: Colors.white)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_goal == null) ...[
                    Row(
                      spacing: 8,
                      children: [
                        for (final idea in _ideas)
                          Expanded(
                            child: _Idea(
                              name: idea,
                              selected: _name.text == idea,
                              onTap: () => setState(() => _name.text = idea),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  _label('Nama'),
                  TextField(
                    key: const Key('wish-name'),
                    controller: _name,
                    textCapitalization: TextCapitalization.sentences,
                    style: TetesStyle.title(18),
                    decoration: tetesInput('Sepeda'),
                    onChanged: (_) => setState(() {}),
                  ),
                  _label('Harga'),
                  _money(const Key('wish-price'), _price, () => _applyDue()),
                  _label('Timba tiap'),
                  TetesSegments<TimbaRhythm>(
                    keyPrefix: 'wish-rhythm',
                    items: const [
                      (TimbaRhythm.daily, 'Hari'),
                      (TimbaRhythm.weekly, 'Minggu'),
                      (TimbaRhythm.monthly, 'Bulan'),
                    ],
                    value: _rhythm,
                    onChanged: (r) => setState(() {
                      _rhythm = r;
                      _applyDue();
                    }),
                  ),
                  _label('Sekali timba'),
                  _money(const Key('wish-rhythm-amount'), _each,
                      () => _due = null),
                  const SizedBox(height: 16),
                  NyatetDateField(
                    label: 'Tercapai',
                    value: finish ?? DateTime(now.year, now.month + 6),
                    monthOnly: true,
                    onPicked: (d) => setState(() {
                      _due = DateTime(d.year, d.month);
                      _applyDue();
                    }),
                    child: _Finish(
                      month: finish,
                      countdown: countdown,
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

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(text, style: TetesStyle.body(15)),
      );

  Widget _money(
    Key key,
    TextEditingController controller,
    VoidCallback after,
  ) =>
      TextField(
        key: key,
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [RupiahInputFormatter()],
        style: TetesStyle.title(18),
        decoration: tetesInput('0').copyWith(
          prefixText: 'Rp ',
          prefixStyle: TetesStyle.title(18, color: TetesStyle.ink),
          floatingLabelBehavior: FloatingLabelBehavior.always,
        ),
        onChanged: (_) => setState(after),
      );
}

/// Contoh impian: satu ketukan mengisi namanya.
class _Idea extends StatelessWidget {
  const _Idea({
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = Vessel.forName(name, wish: true);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? v.soft : kTetesSoft,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AspectRatio(
            aspectRatio: 1,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: FittedBox(
                child: VesselIcon(
                  v,
                  size: 64,
                  face: selected ? VesselFace.senang : VesselFace.biasa,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bulan tercapai; ketuk untuk memilih bulannya dan menghitung balik.
class _Finish extends StatelessWidget {
  const _Finish({required this.month, required this.countdown});

  final DateTime? month;
  final TimbaCountdown? countdown;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('wish-finish'),
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
        decoration: BoxDecoration(
          color: TetesStyle.cream,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tercapai', style: TetesStyle.body(15)),
                  if (countdown case final c?)
                    Text(
                      c.text,
                      key: const Key('wish-rhythm-hint'),
                      style: TetesStyle.body(14, color: TetesStyle.grey),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              switch (month) {
                final m? => NyatetDateField.monthLabel(m),
                null => 'Pilih bulan',
              },
              style: TetesStyle.title(18),
            ),
            const Icon(Icons.arrow_drop_down_rounded),
          ],
        ),
      );
}
