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
import '../v2/tetes_style.dart';
import '../v2/tokens.dart';
import '../v2/tx_avatar.dart';
import 'hold_button.dart';
import 'pocket_glass.dart';
import 'tetes.dart';
import 'vessel.dart';

/// Nominal sekali tuang dari lembar gelas.
const double _pourAmount = 100000;

/// Lama lembar gelas mengabaikan ketukan nominal setelah terbuka, supaya
/// ketuk ganda di gelas tidak ikut mencatat.
const Duration _tapGuard = Duration(milliseconds: 450);

/// Hasil layar Catat. [id] null = tanpa tombol Batal.
class SavedEntry {
  const SavedEntry(this.text, {this.id});

  final String text;
  final String? id;
}

/// Catat cepat dari Beranda. Memegang container dan messenger, bukan konteks
/// lembar, supaya "Batal" tetap bekerja setelah lembarnya ditutup.
class QuickRecorder {
  QuickRecorder.of(BuildContext context)
      : _container = ProviderScope.containerOf(context, listen: false),
        _messenger = ScaffoldMessenger.of(context);

  final ProviderContainer _container;
  final ScaffoldMessengerState _messenger;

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

  Future<void> ignoreDraft(TransactionDraft draft) => _run(() async {
        final drafts = _container.read(draftRepositoryProvider);
        await drafts.ignore(draft.id);
        _done('Diabaikan', undo: () => drafts.undoSave(draft.id));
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

  /// Kabar setelah layar Catat ditutup.
  void saved(SavedEntry entry) {
    final id = entry.id;
    if (id == null) return hint(entry.text);
    _done(
      entry.text,
      undo: () => _container
          .read(transactionServiceProvider)
          .undoCreate(policy: _container.read(accessPolicyProvider), id: id),
    );
  }

  /// Kabar gagal dari Tetes.
  void warn(String text) =>
      _show(text, TetesMood.cemas, const Duration(seconds: 4));

  void hint(String text) =>
      _show(text, TetesMood.senang, const Duration(seconds: 2));

  void _show(
    String text,
    TetesMood mood,
    Duration duration, {
    SnackBarAction? action,
  }) =>
      _messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Row(
            children: [
              ExcludeSemantics(
                child: CustomPaint(
                  size: const Size(32, 37),
                  painter: TetesPainter(mood),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child:
                    Text(text, style: TetesStyle.body(15, color: Colors.white)),
              ),
            ],
          ),
          backgroundColor: TetesStyle.ink,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          duration: duration,
          // Hilang sendiri walau punya tombol.
          persist: false,
          action: action,
        ));

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      _show('Gagal: $e', TetesMood.cemas, const Duration(seconds: 4));
    }
    _container.refreshMoneyProviders();
  }

  void _done(String text, {required Future<void> Function() undo}) => _show(
        text,
        TetesMood.girang,
        const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Batal',
          textColor: TetesStyle.gold,
          onPressed: () => unawaited(_run(undo)),
        ),
      );
}

void holdHint(BuildContext context) =>
    QuickRecorder.of(context).hint('Tahan sebentar untuk mencatat');

/// Draf notifikasi terbaru di balon ucapan Tetes: tahan = tercatat.
class DraftBubble extends ConsumerWidget {
  const DraftBubble({super.key, required this.draft});

  final TransactionDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final guess = ref.watch(draftCategoryProvider(draft)).value;
    final category = categories.where((c) => c.id == guess).firstOrNull;
    final transfer = draft.type == TransactionType.transfer;
    final income = draft.type == TransactionType.inFlow;
    final name = draft.merchant ?? 'Tanpa nama';

    Future<void> save({bool choose = false}) async {
      if (!await ensureReadyToRecord(context) || !context.mounted) return;
      final recorder = QuickRecorder.of(context);
      var id = category?.id;
      if (!transfer && (choose || id == null)) {
        id = await pickGlass(context, ref, draft.type);
        if (id == null) return;
      }
      await recorder.saveDraft(draft, categoryId: id);
    }

    final what = InkWell(
      onTap: () => openDraftQueue(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (income)
                    const Icon(Icons.arrow_drop_up_rounded,
                        semanticLabel: 'Masuk'),
                  Text(formatRupiah(draft.amount), style: TetesStyle.title(21)),
                ],
              ),
            ),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TetesStyle.body(14, color: TetesStyle.grey),
            ),
          ],
        ),
      ),
    );
    final glass = transfer
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text('Pindah', style: TetesStyle.body(14, heavy: true)),
          )
        : Tooltip(
            message: 'Ganti gelas',
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => unawaited(save(choose: true)),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (category != null) ...[
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ref
                              .watch(glassLooksProvider)
                              .glass(category.name)
                              .fill,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        category?.name ?? 'Pilih gelas',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TetesStyle.body(14, heavy: true),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
    final hold = HoldButton(
      key: const Key('draf-tahan'),
      semanticLabel: 'Catat $name ${formatRupiah(draft.amount)}',
      color: TetesStyle.gold,
      fillColor: TetesStyle.goldDeep,
      radius: 25,
      minHeight: 50,
      onShortTap: () => holdHint(context),
      onHeld: save,
      child: Text('Tahan', style: TetesStyle.title(17, color: TetesStyle.ink)),
    );
    // Teks besar: dua baris, supaya nominal dan nama tidak terjepit.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.15;
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      child: KeyedSubtree(
        key: ValueKey(draft.id),
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  what,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [Flexible(child: glass), hold],
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(child: what),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 104),
                    child: glass,
                  ),
                  hold,
                ],
              ),
      ),
    );
  }
}

/// Antrean lengkap draf notifikasi.
void openDraftQueue(BuildContext context) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const DraftQueueScreen()),
    );

/// Pilih gelas (atau sumber uang masuk) menurut [type]; hasilnya id kategori.
/// [extra] = pilihan tambahan di atas daftar.
Future<String?> pickGlass(
  BuildContext context,
  WidgetRef ref,
  String type, {
  (String id, String label)? extra,
}) async {
  final categories = await ref.read(categoriesProvider.future);
  if (!context.mounted) return null;
  final looks = ref.read(glassLooksProvider);
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          if (extra case (final id, final label))
            ListTile(
              leading: const TxnIcon(type: TransactionType.transfer, size: 36),
              title: Text(label, style: TetesStyle.body(16, heavy: true)),
              onTap: () => Navigator.of(sheet).pop(id),
            ),
          for (final c in categories)
            if (c.type == type)
              ListTile(
                leading: VesselIcon.look(
                    type == TransactionType.inFlow
                        ? looks.txn(type, c.name)
                        : looks.glass(c.name),
                    size: 36,
                    level: 0.6),
                title: Text(c.name, style: TetesStyle.body(16, heavy: true)),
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
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        spacing: 8,
        children: [
          for (var i = 0; i < 4; i++)
            Expanded(
              child: i < entries.length
                  ? _FrequentChip(
                      entry: entries[i],
                      name: entries[i].label ??
                          names[entries[i].categoryId] ??
                          'Keluar',
                      vessel: ref
                          .watch(glassLooksProvider)
                          .glass(names[entries[i].categoryId] ?? ''),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}

class _FrequentChip extends StatelessWidget {
  const _FrequentChip({
    required this.entry,
    required this.name,
    required this.vessel,
  });

  final GlassLook vessel;
  final FrequentEntry entry;
  final String name;

  @override
  Widget build(BuildContext context) {
    return HoldButton(
      semanticLabel: 'Tahan untuk mencatat $name ${formatRupiah(entry.amount)}',
      color: vessel.soft,
      fillColor: vessel.fill.withValues(alpha: 0.55),
      radius: 18,
      minHeight: 56,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      onShortTap: () => holdHint(context),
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
            style: TetesStyle.body(13, color: TetesStyle.ink),
          ),
          Text(
            glassAmount(entry.amount),
            maxLines: 1,
            style: TetesStyle.title(17, color: TetesStyle.ink),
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

    final vessel = ref.watch(glassLooksProvider).glass(glass.name);
    final sky = SkyColors.of(context);

    Widget cell(String label, _SheetExit exit, {Color? color}) => Expanded(
          child: Material(
            color: color ?? vessel.soft,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _exit(exit),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Center(
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TetesStyle.title(19, color: TetesStyle.ink),
                  ),
                ),
              ),
            ),
          ),
        );
    final cells = [
      for (final a in amounts) cell(glassAmount(a), _Spend(a)),
      cell('Lain', const _OtherAmount(), color: TetesStyle.line),
    ];
    final minus = glass.balance < -0.005;
    final level = glassLevel(
      balance: glass.balance,
      monthAllocation: glass.monthAllocation,
      spent: 0,
    );
    final state = glassState(
      id: glass.id,
      balance: glass.balance,
      monthAllocation: glass.monthAllocation,
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: VesselIcon.look(
                    vessel,
                    size: 64,
                    level: level,
                    face: vesselFace(state, level),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(glass.name, style: TetesStyle.body(16)),
                      Text(
                        formatRupiah(glass.balance),
                        style: TetesStyle.title(28,
                            color: minus ? t.redText : null),
                      ),
                      if (glass.monthAllocation > 0)
                        Text(
                          'sisa dari ${formatRupiah(glass.monthAllocation)}',
                          style: TetesStyle.body(14, color: TetesStyle.grey),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < cells.length; i += 4) ...[
              Row(spacing: 8, children: cells.sublist(i, i + 4)),
              const SizedBox(height: 8),
            ],
            if (canPour) ...[
              const SizedBox(height: 4),
              HoldButton(
                semanticLabel: 'Tuang ${formatRupiah(pour)} ke ${glass.name}',
                color: sky.deep,
                fillColor: sky.back,
                radius: 27,
                minHeight: 54,
                onHeld: () async => _exit(_Pour(pour)),
                child: Text(
                  'Tahan untuk tuang ${glassAmount(pour)}',
                  style: TetesStyle.title(17, color: Colors.white),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Belum dibagi ${formatRupiah(free)}',
                textAlign: TextAlign.center,
                style: TetesStyle.body(14, color: TetesStyle.grey),
              ),
            ],
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Riwayat', style: TetesStyle.body(16, heavy: true)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _exit(const _History()),
            ),
          ],
        ),
      ),
    );
  }
}
