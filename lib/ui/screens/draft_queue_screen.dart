// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../format.dart';
import '../onboarding/record_gate.dart';
import '../providers.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../v2/tx_avatar.dart';
import '../widgets/hold_button.dart';
import '../widgets/quick_record.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';

/// Pilihan "Pindah dana" di lembar gelas (bukan id kategori).
const String _asTransfer = 'pindah-dana';

/// Draf yang sudah diputuskan hanya tampil secukupnya.
const int _decidedShown = 10;

String _bank(String group) => switch (group.toLowerCase()) {
      'gopay' => 'GoPay',
      'mandiri' => 'Mandiri',
      _ => group.toUpperCase(),
    };

/// L7, antrean draf dari notifikasi (F4). Draf hidup lokal, jadi layar ini
/// tetap jalan tanpa jaringan.
class DraftQueueScreen extends ConsumerWidget {
  const DraftQueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drafts = ref.watch(draftQueueProvider);
    final list = drafts.value ?? const <TransactionDraft>[];
    final pending = [
      for (final d in list)
        if (d.status == DraftStatus.pending) d,
    ];
    final decided = [
      for (final d in list)
        if (d.status != DraftStatus.pending) d,
    ].take(_decidedShown);

    return TetesPage(
      body: Column(
        children: [
          SkyHeader(
            title: SkyHeader.heading('Dari notifikasi'),
            mood: pending.isEmpty ? TetesMood.girang : TetesMood.senang,
            child: Text(
              switch (drafts) {
                AsyncData() when list.isEmpty => '',
                AsyncData() when pending.isEmpty => 'Beres semua!',
                AsyncData() => '${pending.length} belum dicatat',
                _ => '',
              },
              style: TetesStyle.title(26, color: Colors.white),
            ),
          ),
          Expanded(
            child: drafts.when(
              skipLoadingOnReload: true,
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: NyatetSkeletonCard(height: 150),
                ),
              ),
              error: (_, __) => TetesMessage(
                title: 'Draf tidak bisa dibuka',
                mood: TetesMood.cemas,
                actions: [
                  FilledButton(
                    onPressed: () => ref.invalidate(draftQueueProvider),
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
              data: (_) => list.isEmpty
                  ? const _Empty()
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        for (final d in pending)
                          _DraftCard(key: ValueKey(d.id), draft: d),
                        if (decided.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('Sudah diputuskan', style: TetesStyle.title(18)),
                          for (final d in decided)
                            _DecidedRow(key: ValueKey(d.id), draft: d),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu draf: ganti gelasnya, abaikan, atau tahan untuk mencatat.
class _DraftCard extends ConsumerWidget {
  const _DraftCard({super.key, required this.draft});

  final TransactionDraft draft;

  Future<void> _record(
      BuildContext context, WidgetRef ref, Category? category) async {
    if (!await ensureReadyToRecord(context) || !context.mounted) return;
    final recorder = QuickRecorder.of(context);
    var id = category?.id;
    if (id == null && draft.type != TransactionType.transfer) {
      id = await pickGlass(context, ref, draft.type);
      if (id == null) return;
    }
    await recorder.saveDraft(draft, categoryId: id);
  }

  Future<void> _change(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(draftRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final picked = await pickGlass(context, ref, draft.type,
        extra: (_asTransfer, 'Pindah dana'));
    if (picked == null) return;
    if (picked == _asTransfer) {
      await repo.markAsTransfer(draft.id);
    } else {
      await repo.setCategory(draft.id, picked);
    }
    container.refreshMoneyProviders();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guess = ref.watch(draftCategoryProvider(draft)).value;
    final category = ref
        .watch(categoriesProvider)
        .value
        ?.where((c) => c.id == guess && c.type == draft.type)
        .firstOrNull;
    final transfer = draft.type == TransactionType.transfer;
    final income = draft.type == TransactionType.inFlow;
    final look = ref.watch(glassLooksProvider).txn(draft.type, category?.name);
    final name = draft.merchant ?? 'Tanpa nama';
    final raw = draft.rawText;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: transfer ? kTetesSoft : look.soft,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TxnIcon(type: draft.type, category: category?.name, size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${income ? '+' : ''}${formatRupiah(draft.amount)}',
                        style: TetesStyle.title(24),
                      ),
                    ),
                    Text(name, style: TetesStyle.body(15, heavy: true)),
                    Text(
                      transfer
                          ? 'Pindah dana, total uangmu tetap'
                          : '${formatTanggalWaktu(draft.occurredAt)}, '
                              '${_bank(draft.bankGroup)}'
                              '${draft.last4 == null ? '' : ' ${draft.last4}'}',
                      style: TetesStyle.body(14, color: TetesStyle.grey),
                    ),
                    if (draft.merchant == null && raw != null)
                      Text(raw, style: TetesStyle.body(14)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 8,
            children: [
              if (!transfer)
                Tooltip(
                  message: 'Ganti gelas',
                  child: FilledButton(
                    key: Key('draf-gelas-${draft.id}'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      textStyle: TetesStyle.body(14, heavy: true),
                    ),
                    onPressed: () => unawaited(_change(context, ref)),
                    child: Text(category?.name ??
                        (income ? 'Dari mana' : 'Pilih gelas')),
                  ),
                ),
              TextButton(
                key: Key('draf-abaikan-${draft.id}'),
                style: TextButton.styleFrom(
                  foregroundColor: TetesStyle.ink,
                  textStyle: TetesStyle.body(14, heavy: true),
                ),
                onPressed: () =>
                    unawaited(QuickRecorder.of(context).ignoreDraft(draft)),
                child: const Text('Abaikan'),
              ),
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(104),
                child: HoldButton(
                  key: Key('draf-tahan-${draft.id}'),
                  semanticLabel: 'Catat $name ${formatRupiah(draft.amount)}',
                  color: TetesStyle.gold,
                  fillColor: TetesStyle.goldDeep,
                  radius: 25,
                  minHeight: 50,
                  onShortTap: () => holdHint(context),
                  onHeld: () => _record(context, ref, category),
                  child: Text('Tahan',
                      style: TetesStyle.title(17, color: TetesStyle.ink)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DecidedRow extends ConsumerWidget {
  const _DecidedRow({super.key, required this.draft});

  final TransactionDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = switch (draft.status) {
      DraftStatus.saved => 'Sudah tercatat',
      DraftStatus.duplicate => 'Dobel, diabaikan otomatis',
      _ => 'Diabaikan',
    };
    Future<void> restore() async {
      final container = ProviderScope.containerOf(context, listen: false);
      final repo = ref.read(draftRepositoryProvider);
      await (draft.status == DraftStatus.duplicate
          ? repo.restoreDuplicate(draft.id)
          : repo.undoSave(draft.id));
      container.refreshMoneyProviders();
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: TetesStyle.line, width: 2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${draft.merchant ?? 'Tanpa nama'}, '
                  '${formatRupiah(draft.amount)}',
                  style: TetesStyle.body(15, heavy: true),
                ),
                Text(status,
                    style: TetesStyle.body(14, color: TetesStyle.grey)),
              ],
            ),
          ),
          if (draft.status != DraftStatus.saved)
            TextButton(
              onPressed: () => unawaited(restore()),
              child: const Text('Kembalikan'),
            ),
        ],
      ),
    );
  }
}

class _Empty extends ConsumerWidget {
  const _Empty();

  @override
  Widget build(BuildContext context, WidgetRef ref) => TetesMessage(
        title: 'Belum ada draf',
        text: 'Muncul sendiri dari notifikasi bank.',
        actions: [
          // D-47: tombol data contoh hanya di build pengembangan.
          if (ref.watch(devToolsEnabledProvider))
            TextButton(
              onPressed: () async {
                await ref.read(draftRepositoryProvider).seedDummyDrafts();
                ref
                  ..invalidate(draftQueueProvider)
                  ..invalidate(pendingDraftsProvider);
              },
              child: const Text('Muat draf contoh (uji F4)'),
            ),
        ],
      );
}
