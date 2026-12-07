// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/pocket/pocket_id.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/state_views.dart';
import '../v2/tokens.dart';

/// Membuka layar Bagi. [from] null = bagi dari Belum dibagi; selain itu mode
/// pindah antar-kantong dari [from]. Selesai saat layar ditutup.
Future<void> openSplit(
  BuildContext context,
  WidgetRef ref, {
  PocketId? from,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => SplitScreen(from: from)),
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
        _sourceName = names[from] ?? 'Kantong';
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
      if (key == '⌫') {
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

  Future<void> _save() async {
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
      if (widget.from == null) {
        await repo.moveMany(policy, targets);
      } else {
        for (final e in targets.entries) {
          await repo.move(
            policy: policy,
            from: _from,
            to: e.key,
            amount: e.value,
          );
        }
      }
      ref.refreshMoneyProviders();
      if (!mounted) return;
      Navigator.of(context).pop();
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
    final t = NyatetTokens.of(context);
    final isAdmin = ref.watch(sessionProvider).isAdmin;
    final rows = _rows;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.from == null ? 'Bagi uang' : 'Pindah uang'),
      ),
      body: !isAdmin
          ? const Center(child: Text('Hanya admin yang boleh membagi uang'))
          : _loadError != null
              ? NyatetErrorSection(
                  message: 'Kantong gagal dimuat',
                  onRetry: () {
                    setState(() => _loadError = null);
                    _load();
                  },
                )
              : rows == null
                  ? const NyatetSkeletonCard(height: 160)
                  : Column(
                      children: [
                        _Header(
                          label: widget.from == null
                              ? 'Sisa Belum dibagi'
                              : 'Sisa di $_sourceName',
                          remaining: _remaining,
                          tokens: t,
                        ),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            children: [
                              for (final r in rows)
                                _PocketRow(
                                  key: Key('split-row-${r.id.encode()}'),
                                  name: r.name,
                                  amount: _amounts[r.id] ?? 0,
                                  selected: _selected == r.id,
                                  onTap: () => setState(() => _selected = r.id),
                                ),
                              if (_error != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    _error!,
                                    style: TextStyle(color: t.redText),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _SplitKeypad(
                          onKey: _tapKey,
                          onSave: _canSave ? _save : null,
                        ),
                      ],
                    ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.label,
    required this.remaining,
    required this.tokens,
  });

  final String label;
  final double remaining;
  final NyatetTokens tokens;

  @override
  Widget build(BuildContext context) {
    final over = remaining < 0;
    return Container(
      key: const Key('split-remaining'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: over ? tokens.redBg : tokens.divider,
        borderRadius: BorderRadius.circular(tokens.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: tokens.label)),
          Text(
            formatRupiah(remaining),
            style: TextStyle(
              fontSize: tokens.heroSize,
              fontWeight: FontWeight.w700,
              color: over ? tokens.redText : null,
            ),
          ),
          if (over)
            Text('Melebihi saldo', style: TextStyle(color: tokens.redText)),
        ],
      ),
    );
  }
}

class _PocketRow extends StatelessWidget {
  const _PocketRow({
    super.key,
    required this.name,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final int amount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Kantong $name, ${formatRupiah(amount)}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(t.radius),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(t.radius),
            border: Border.all(
              color: selected ? t.primary : t.divider,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(child: Text(name)),
              const SizedBox(width: 8),
              Text(
                formatRupiah(amount),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SplitKeypad extends StatelessWidget {
  const _SplitKeypad({required this.onKey, required this.onSave});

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
                height: 48,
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
              ['0'],
            ])
              Row(
                children: [
                  for (final k in row) key(k),
                  for (var i = row.length; i < 4; i++)
                    const Expanded(child: SizedBox()),
                ],
              ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: onSave,
                child: const Text('Simpan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
