// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart' show TransactionType;
import '../../domain/pocket/pocket_id.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../v2/tokens.dart';
import '../widgets/number_keypad.dart';
import '../widgets/quick_record.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';

/// Membuka layar Bagi. [from] null = bagi dari Belum dibagi; selain itu mode
/// pindah antar-kantong dari [from]. Selesai saat layar ditutup.
Future<void> openSplit(
  BuildContext context,
  WidgetRef ref, {
  PocketId? from,
}) {
  return Navigator.of(context).push<void>(
    tetesRoute(context, SplitScreen(from: from)),
  );
}

class _Row {
  _Row(this.id, this.name);
  final PocketId id;
  final String name;
}

/// Layar Bagi: satu baris per kantong, nominal lewat keypad, sisa sumber di
/// atas. Hanya admin.
class SplitScreen extends ConsumerStatefulWidget {
  const SplitScreen({super.key, this.from});

  /// Sumber uang; null = Belum dibagi.
  final PocketId? from;

  @override
  ConsumerState<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends ConsumerState<SplitScreen> {
  List<_Row>? _rows;
  final Map<PocketId, int> _amounts = {};
  double _available = 0;
  String _sourceName = 'Belum dibagi';
  PocketId? _selected;
  bool _saving = false;
  String? _error;
  Object? _loadError;

  PocketId get _from => widget.from ?? const Unallocated();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final db = ref.read(databaseProvider);
      final repo = ref.read(pocketRepositoryProvider);
      final policy = ref.read(accessPolicyProvider);
      final cats = await db.select(db.categories).get();
      final goals = await db.select(db.goals).get();
      final names = <PocketId, String>{
        for (final c in cats)
          if (c.type == 'out' && c.isActive) CategoryPocket(c.id): c.name,
        for (final g in goals)
          if (!g.isDeleted && g.status == 'active') GoalPocket(g.id): g.name,
      };
      final balances = await repo.balances(policy);
      final from = _from;
      final rows = <_Row>[
        if (from is! Unallocated) _Row(const Unallocated(), 'Belum dibagi'),
        for (final e in names.entries)
          if (e.key != from) _Row(e.key, e.value),
      ];
      var available = balances.unallocated;
      if (from is! Unallocated) {
        available = balances.byPocket[from] ?? 0;
        _sourceName = names[from] ?? 'Gelas';
      }
      if (widget.from == null) {
        final suggested = await repo.suggestedSplit(ref.read(nowProvider)());
        suggested.forEach((id, v) {
          final whole = v.floor();
          if (whole > 0) _amounts[id] = whole;
        });
      }
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _available = available < 0 ? 0 : available;
        _selected = rows.isEmpty ? null : rows.first.id;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e);
    }
  }

  int get _total => _amounts.values.fold(0, (a, b) => a + b);
  double get _remaining => _available - _total;
  bool get _canSave => !_saving && _total > 0 && _total <= _available + 0.005;

  void _tapKey(String key) {
    final id = _selected;
    if (id == null) return;
    setState(() {
      _error = null;
      var text = (_amounts[id] ?? 0) == 0 ? '' : '${_amounts[id]}';
      if (key == kBackspace) {
        text = text.isEmpty ? '' : text.substring(0, text.length - 1);
      } else {
        if (text.isEmpty && key.startsWith('0')) return;
        if (text.length + key.length > 11) return;
        text += key;
      }
      final v = int.tryParse(text) ?? 0;
      if (v == 0) {
        _amounts.remove(id);
      } else {
        _amounts[id] = v;
      }
    });
  }

  Future<void> _save(BuildContext context) async {
    final recorder = QuickRecorder.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final policy = ref.read(accessPolicyProvider);
      final repo = ref.read(pocketRepositoryProvider);
      final targets = {
        for (final e in _amounts.entries) e.key: e.value.toDouble(),
      };
      await repo.moveManyFrom(policy, _from, targets);
      ref.refreshMoneyProviders();
      if (!mounted) return;
      recorder.hint('${formatRupiah(_total)} '
          '${widget.from == null ? 'masuk ke gelas' : 'dipindah'}');
      navigator.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is Exception || e is Error ? '$e' : 'Gagal menyimpan';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(canManagePocketsProvider);
    final rows = _rows;
    final over = _remaining < 0;
    return TetesPage(
      bottom: rows == null || !isAdmin
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NumberKeypad(onKey: _tapKey),
                  const SizedBox(height: 8),
                  Builder(
                    builder: (context) => FilledButton(
                      style: tetesPill(TetesStyle.gold, TetesStyle.ink),
                      onPressed: _canSave ? () => _save(context) : null,
                      child: const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ),
      body: Column(
        children: [
          SkyHeader(
            title:
                SkyHeader.heading(widget.from == null ? 'Bagi uang' : 'Pindah'),
            mascot: false,
            child: rows == null || !isAdmin
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(children: [
                      Expanded(
                          child: Column(
                        key: const Key('split-remaining'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.from == null
                                ? 'Sisa Belum dibagi'
                                : 'Sisa di $_sourceName',
                            style: TetesStyle.body(15, color: Colors.white),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formatRupiah(_remaining),
                              style: TetesStyle.title(30, color: Colors.white),
                            ),
                          ),
                          if (over)
                            Text(
                              'Melebihi saldo',
                              style: TetesStyle.body(15,
                                  heavy: true, color: TetesStyle.cream),
                            ),
                        ],
                      )),
                      Tetes(
                          mood: over ? TetesMood.cemas : TetesMood.senang,
                          width: 60)
                    ])),
          ),
          Expanded(
            child: !isAdmin
                ? const TetesMessage(
                    title: 'Hanya admin yang boleh membagi uang',
                    mood: TetesMood.cemas,
                  )
                : _loadError != null
                    ? TetesMessage(
                        title: 'Gelas gagal dimuat',
                        mood: TetesMood.cemas,
                        actions: [
                          FilledButton(
                            onPressed: () {
                              setState(() => _loadError = null);
                              _load();
                            },
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      )
                    : rows == null
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: NyatetSkeletonCard(height: 160),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                            children: [
                              if (_error case final error?)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    error,
                                    style: TetesStyle.body(14,
                                        color:
                                            NyatetTokens.of(context).redText),
                                  ),
                                ),
                              for (final r in rows)
                                _PocketRow(
                                  key: Key('split-row-${r.id.encode()}'),
                                  id: r.id,
                                  name: r.name,
                                  amount: _amounts[r.id] ?? 0,
                                  selected: _selected == r.id,
                                  onTap: () => setState(() => _selected = r.id),
                                ),
                            ],
                          ),
          ),
        ],
      ),
    );
  }
}

class _PocketRow extends ConsumerWidget {
  const _PocketRow({
    super.key,
    required this.id,
    required this.name,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  final PocketId id;
  final String name;
  final int amount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final looks = ref.watch(glassLooksProvider);
    final look = switch (id) {
      GoalPocket() => GlassLooks.wish(name),
      CategoryPocket() => looks.glass(name),
      _ => looks.txn(TransactionType.inFlow, null),
    };
    return Semantics(
      button: true,
      selected: selected,
      label: 'Gelas $name, ${formatRupiah(amount)}',
      excludeSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: selected ? look.soft : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: selected
                ? BorderSide(color: look.dark, width: 3)
                : const BorderSide(color: TetesStyle.line, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 58),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    VesselIcon.look(look,
                        size: 40, level: amount > 0 ? 0.75 : 0.2),
                    const SizedBox(width: 12),
                    Expanded(
                      child:
                          Text(name, style: TetesStyle.body(16, heavy: true)),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatRupiah(amount),
                      style: TetesStyle.title(17,
                          color: amount > 0 ? null : TetesStyle.grey),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
