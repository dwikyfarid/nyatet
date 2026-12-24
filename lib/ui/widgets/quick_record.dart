// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/pocket/pocket_id.dart';
import '../../domain/quick_entry.dart';
import '../format.dart';
import '../onboarding/record_gate.dart';
import '../providers.dart';
import '../screens/draft_queue_screen.dart';
import '../screens/pocket_detail_screen.dart';
import '../screens/transactions_screen.dart';
import '../v2/tokens.dart';
import 'hold_button.dart';
import 'pocket_glass.dart';

/// Nominal sekali tuang dari lembar gelas.
const double _pourAmount = 100000;

/// Lama lembar gelas mengabaikan ketukan nominal setelah terbuka, supaya
/// ketuk ganda di gelas tidak ikut mencatat.
const Duration _tapGuard = Duration(milliseconds: 450);

/// Catat cepat dari Beranda. Memegang container dan messenger, bukan konteks
/// lembar, supaya "Batal" tetap bekerja setelah lembarnya ditutup.
class QuickRecorder {
  QuickRecorder.of(BuildContext context)
      : _container = ProviderScope.containerOf(context, listen: false),
        _messenger = ScaffoldMessenger.of(context),
        _undoColor = NyatetTokens.of(context).gold;

  final ProviderContainer _container;
  final ScaffoldMessengerState _messenger;
  final Color _undoColor;

  Future<void> spend({
    required String name,
    required String categoryId,
    required double amount,
    String? merchant,
    String? note,
  }) =>
      _run(() async {
        final policy = _container.read(accessPolicyProvider);
        final service = _container.read(transactionServiceProvider);
        final id = await service.createManual(
          policy: policy,
          date: _container.read(nowProvider)(),
          type: TransactionType.outFlow,
          amount: amount,
          categoryId: categoryId,
          merchant: merchant,
          note: note,
        );
        _done('$name ${glassAmount(amount)} tercatat',
            undo: () => service.undoCreate(policy: policy, id: id));
      });

  Future<void> saveDraft(TransactionDraft draft, {String? categoryId}) =>
      _run(() async {
        final policy = _container.read(accessPolicyProvider);
        final drafts = _container.read(draftRepositoryProvider);
        final service = _container.read(transactionServiceProvider);
        final id = await drafts.save(
          draft.id,
          memberEmail: policy.email,
          categoryId: categoryId,
        );
        if (id == null) {
          hint('Draf tidak bisa disimpan');
          return;
        }
        final name = draft.merchant ?? labelTipe(draft.type);
        _done('$name ${glassAmount(draft.amount)} tercatat', undo: () async {
          await service.undoCreate(policy: policy, id: id);
          await drafts.undoSave(draft.id);
        });
      });

  Future<void> pour(PocketEntry glass, double amount) => _run(() async {
        final policy = _container.read(accessPolicyProvider);
        final pockets = _container.read(pocketRepositoryProvider);
        Future<void> move(PocketId from, PocketId to) =>
            pockets.move(policy: policy, from: from, to: to, amount: amount);
        await move(const Unallocated(), glass.id);
        _done('${glass.name} +${glassAmount(amount)}',
            undo: () => move(glass.id, const Unallocated()));
      });

  void hint(String text) => _messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 2),
    ));

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      hint('Gagal: $e');
    }
    _container.refreshMoneyProviders();
  }

  void _done(String text, {required Future<void> Function() undo}) => _messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 5),
      // Hilang sendiri walau punya tombol.
      persist: false,
      action: SnackBarAction(
        label: 'Batal',
        textColor: _undoColor,
        onPressed: () => unawaited(_run(undo)),
      ),
    ));
}

void _holdHint(BuildContext context) =>
    QuickRecorder.of(context).hint('Tahan sebentar untuk mencatat');

TextStyle _caption(BuildContext context) =>
    TextStyle(fontSize: 12, color: NyatetTokens.of(context).label);

/// Draf notifikasi terbaru: tahan = tercatat. Sisanya lewat antrean.
class DraftSection extends ConsumerWidget {
  const DraftSection({super.key, required this.drafts});

  final List<TransactionDraft> drafts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (drafts.isEmpty) return const SizedBox.shrink();
    final t = NyatetTokens.of(context);
    final draft = drafts.first;
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final guess = ref.watch(draftCategoryProvider(draft)).value;
    final category = categories.where((c) => c.id == guess).firstOrNull;
    final transfer = draft.type == TransactionType.transfer;
    final name = draft.merchant ?? 'Tanpa nama';
    final now = ref.watch(nowProvider)();

    Future<void> save({bool choose = false}) async {
      if (!await ensureReadyToRecord(context) || !context.mounted) return;
      final recorder = QuickRecorder.of(context);
      var id = category?.id;
      if (!transfer && (choose || id == null)) {
        id = await _pickGlass(context, ref, draft.type);
        if (id == null) return;
      }
      await recorder.saveDraft(draft, categoryId: id);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DraftQueueScreen(),
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Dari notifikasi', style: _caption(context)),
                  ),
                  Text('${drafts.length} belum dicatat ›',
                      style: _caption(context)),
                ],
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 300),
            child: Card(
              key: ValueKey(draft.id),
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            draft.type == TransactionType.inFlow
                                ? '▲ ${formatRupiah(draft.amount)}'
                                : formatRupiah(draft.amount),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            '$name, ${_shortWhen(draft.occurredAt, now)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _caption(context),
                          ),
                        ],
                      ),
                    ),
                    if (transfer)
                      Text('Transfer', style: _caption(context))
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 104),
                        child: TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => unawaited(save(choose: true)),
                          child: Text(
                            '${category?.name ?? 'Pilih'} ▾',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    const SizedBox(width: 4),
                    HoldButton(
                      key: const Key('draf-tahan'),
                      semanticLabel:
                          'Catat $name ${formatRupiah(draft.amount)}',
                      fillColor: t.deepWater,
                      onShortTap: () => _holdHint(context),
                      onHeld: save,
                      child: const Text(
                        'Tahan',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Jam bila hari ini, selain itu tanggal pendek.
String _shortWhen(DateTime at, DateTime now) {
  final d = at.toLocal();
  final today = DateUtils.isSameDay(d, now);
  final full = formatTanggalWaktu(d);
  return today
      ? full.substring(full.length - 5)
      : '${d.day} ${kBulanPendek[d.month - 1]}';
}

/// Pilih gelas untuk satu draf; langsung mencatat begitu dipilih.
Future<String?> _pickGlass(
  BuildContext context,
  WidgetRef ref,
  String type,
) async {
  final categories = await ref.read(categoriesProvider.future);
  if (!context.mounted) return null;
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final c in categories)
            if (c.type == type)
              ListTile(
                title: Text(c.name),
                onTap: () => Navigator.of(sheet).pop(c.id),
              ),
        ],
      ),
    ),
  );
}

/// "Sering dicatat": empat pengeluaran berulang, tahan untuk mencatat lagi.
class FrequentSection extends ConsumerWidget {
  const FrequentSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(frequentEntriesProvider).value ?? const [];
    if (entries.isEmpty) return const SizedBox.shrink();
    final names = {
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        c.id: c.name,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sering dicatat, tahan untuk mencatat',
              style: _caption(context)),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: i < entries.length
                      ? _FrequentChip(
                          entry: entries[i],
                          name: entries[i].label ??
                              names[entries[i].categoryId] ??
                              'Keluar',
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _FrequentChip extends StatelessWidget {
  const _FrequentChip({required this.entry, required this.name});

  final FrequentEntry entry;
  final String name;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    return HoldButton(
      semanticLabel: 'Catat $name ${formatRupiah(entry.amount)}',
      color: t.water,
      fillColor: t.waterMid,
      radius: 14,
      minHeight: 52,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      onShortTap: () => _holdHint(context),
      onHeld: () async {
        if (!await ensureReadyToRecord(context) || !context.mounted) return;
        await QuickRecorder.of(context).spend(
          name: name,
          categoryId: entry.categoryId,
          amount: entry.amount,
          merchant: entry.merchant,
          note: entry.note,
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: t.deepWater),
          ),
          Text(
            glassAmount(entry.amount),
            maxLines: 1,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: t.deepWater,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ketuk gelas: gelas kategori aktif membuka lembar nominal, selain itu
/// (wishlist, kategori nonaktif) langsung ke riwayatnya.
Future<void> openGlass(BuildContext context, PocketEntry glass) async {
  final id = glass.id;
  if (id is! CategoryPocket || !glass.isActive) {
    return _openHistory(context, glass);
  }
  final next = await showModalBottomSheet<_SheetExit>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _GlassSheet(glass: glass, categoryId: id.categoryId),
  );
  if (next == null || !context.mounted) return;
  switch (next) {
    case _OtherAmount():
      await openQuickAdd(context, categoryId: id.categoryId);
    case _History():
      await _openHistory(context, glass);
    case _Spend(:final amount):
      if (!await ensureReadyToRecord(context) || !context.mounted) return;
      await QuickRecorder.of(context).spend(
        name: glass.name,
        categoryId: id.categoryId,
        amount: amount,
      );
    case _Pour(:final amount):
      await QuickRecorder.of(context).pour(glass, amount);
  }
}

Future<void> _openHistory(BuildContext context, PocketEntry glass) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PocketDetailScreen(id: glass.id, name: glass.name),
      ),
    );

/// Pilihan di lembar gelas; dijalankan setelah lembar tertutup supaya
/// animasi gelasnya terlihat.
sealed class _SheetExit {
  const _SheetExit();
}

class _OtherAmount extends _SheetExit {
  const _OtherAmount();
}

class _History extends _SheetExit {
  const _History();
}

class _Spend extends _SheetExit {
  const _Spend(this.amount);
  final double amount;
}

class _Pour extends _SheetExit {
  const _Pour(this.amount);
  final double amount;
}

class _GlassSheet extends ConsumerStatefulWidget {
  const _GlassSheet({required this.glass, required this.categoryId});

  final PocketEntry glass;
  final String categoryId;

  @override
  ConsumerState<_GlassSheet> createState() => _GlassSheetState();
}

class _GlassSheetState extends ConsumerState<_GlassSheet> {
  bool _ready = false;
  late final Timer _guard;

  @override
  void initState() {
    super.initState();
    _guard = Timer(_tapGuard, () => _ready = true);
  }

  @override
  void dispose() {
    _guard.cancel();
    super.dispose();
  }

  void _exit(_SheetExit result) {
    if (_ready) Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final glass = widget.glass;
    final amounts = quickAmounts(
      ref.watch(recordHistoryProvider).value ?? const [],
      widget.categoryId,
    );
    final free = ref.watch(pocketBalancesProvider).value?.unallocated ?? 0;
    final pour = free < _pourAmount ? free : _pourAmount;
    final canPour = ref.watch(canManagePocketsProvider) && free > 0.005;

    Widget cell(String label, _SheetExit exit, {Color? color}) => Expanded(
          child: Material(
            color: color ?? t.water,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _exit(exit),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Center(
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: t.deepWater,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    final cells = [
      for (final a in amounts) cell(glassAmount(a), _Spend(a)),
      cell('Lain', const _OtherAmount(), color: t.navBg),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(glass.name, style: Theme.of(context).textTheme.titleMedium),
            Text(
              formatRupiah(glass.balance),
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: glass.balance < -0.005 ? t.redText : null,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text('sisa di gelas', style: _caption(context)),
            const SizedBox(height: 12),
            for (var i = 0; i < cells.length; i += 4) ...[
              Row(spacing: 8, children: cells.sublist(i, i + 4)),
              const SizedBox(height: 8),
            ],
            if (canPour) ...[
              const SizedBox(height: 4),
              HoldButton(
                semanticLabel: 'Tuang ${formatRupiah(pour)} ke ${glass.name}',
                color: t.surface,
                fillColor: t.waterMid,
                border: BorderSide(color: t.primary, width: 1.5),
                radius: 24,
                onHeld: () async => _exit(_Pour(pour)),
                child: Text(
                  'Tahan untuk tuang ${glassAmount(pour)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: t.deepWater,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Belum dibagi ${formatRupiah(free)}',
                textAlign: TextAlign.center,
                style: _caption(context),
              ),
            ],
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Riwayat'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _exit(const _History()),
            ),
          ],
        ),
      ),
    );
  }
}
