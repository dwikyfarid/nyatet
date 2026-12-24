// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/transaction_service.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
import '../v2/tokens.dart';

/// Pilih dompet di atas Beranda: Keluarga | Pribadi. Pribadi hanya milik
/// pengguna ini (admin pun tidak bisa melihat milik orang lain).
class WalletSwitch extends ConsumerWidget {
  const WalletSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final private = ref.watch(privateWalletProvider);
    final sky = SkyColors.of(context);
    Widget side(bool value, String label, IconData icon) => Semantics(
          button: true,
          selected: private == value,
          child: Tooltip(
            message: label,
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () =>
                  ref.read(privateWalletProvider.notifier).state = value,
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                child: Container(
                  width: 40,
                  height: 38,
                  decoration: private == value
                      ? const ShapeDecoration(
                          color: Colors.white,
                          shape: StadiumBorder(),
                        )
                      : null,
                  child: Icon(
                    icon,
                    size: 20,
                    color: private == value ? sky.deep : Colors.white,
                  ),
                ),
              ),
            ),
          ),
        );
    return Material(
      key: const Key('wallet-switch'),
      color: sky.deep,
      shape: const StadiumBorder(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          side(false, 'Dompet Keluarga', Icons.home_rounded),
          side(true, 'Dompet Pribadi', Icons.lock_rounded),
        ],
      ),
    );
  }
}

/// Dompet Pribadi belum dimulai: ketik uang pribadi sekarang, lalu mulai.
class StartPrivateWallet extends ConsumerStatefulWidget {
  const StartPrivateWallet({super.key});

  @override
  ConsumerState<StartPrivateWallet> createState() => _StartPrivateWalletState();
}

class _StartPrivateWalletState extends ConsumerState<StartPrivateWallet> {
  final _amount = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(pocketRepositoryProvider).startCutover(
            openingBalance: parseRupiah(_amount.text),
            at: DateTime.now(),
          );
      for (final p in moneyProviders) {
        ref.invalidate(p);
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal memulai: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final theme = Theme.of(context);
    return Card(
      key: const Key('private-start'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Dompet pribadimu', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Alurnya sama dengan dompet keluarga: uang masuk, dibagi ke '
              'gelas, lalu dipakai. Hanya kamu yang bisa melihatnya.',
              style: theme.textTheme.bodySmall?.copyWith(color: t.label),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('private-opening'),
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: [RupiahInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Uang pribadi sekarang',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('private-start-button'),
              onPressed: _saving ? null : _start,
              child: const Text('Mulai dompet pribadi'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Uang saku: admin mengambil dari kas keluarga (Keluar, dompet Keluarga)
/// dan sekaligus mencatat Masuk di dompet Pribadinya. Anggota mencatat
/// Masuk pribadinya sendiri (keluarga dicatat admin).
class AllowanceButton extends ConsumerWidget {
  const AllowanceButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(sessionProvider).isAdmin;
    return TextButton.icon(
      key: const Key('uang-saku'),
      style: TextButton.styleFrom(
        backgroundColor: TetesStyle.cream,
        foregroundColor: TetesStyle.ink,
        padding: const EdgeInsets.symmetric(horizontal: 18),
      ),
      onPressed: () => _open(context, ref, isAdmin),
      icon: const Icon(Icons.volunteer_activism_outlined, size: 18),
      label: Text(isAdmin ? 'Ambil uang saku' : 'Catat uang saku'),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, bool isAdmin) async {
    final value = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AllowanceSheet(fromFamily: isAdmin),
    );
    if (value == null || value <= 0 || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await recordAllowance(ref, value, fromFamily: isAdmin);
      for (final p in moneyProviders) {
        ref.invalidate(p);
      }
      messenger.showSnackBar(
        SnackBar(content: Text('Uang saku ${formatRupiah(value)} tercatat')),
      );
    } on AccessDenied catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.reason)));
    }
  }
}

class _AllowanceSheet extends StatefulWidget {
  const _AllowanceSheet({required this.fromFamily});

  final bool fromFamily;

  @override
  State<_AllowanceSheet> createState() => _AllowanceSheetState();
}

class _AllowanceSheetState extends State<_AllowanceSheet> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.fromFamily
                ? 'Keluar dari kas keluarga, masuk ke dompet pribadimu.'
                : 'Masuk ke dompet pribadimu.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('uang-saku-amount'),
            controller: _amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [RupiahInputFormatter()],
            decoration: const InputDecoration(
              labelText: 'Uang saku',
              prefixText: 'Rp ',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('uang-saku-simpan'),
            onPressed: () =>
                Navigator.of(context).pop(parseRupiah(_amount.text)),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }
}

/// Catat uang saku [amount]: Masuk pribadi, dan bila [fromFamily] juga
/// Keluar dari dompet Keluarga (kategori "Uang saku" bila ada), atomik.
Future<void> recordAllowance(
  WidgetRef ref,
  double amount, {
  required bool fromFamily,
}) async {
  final db = ref.read(databaseProvider);
  final service = ref.read(transactionServiceProvider);
  final base = ref.read(sessionProvider).policy;
  final now = DateTime.now();
  await db.transaction(() async {
    if (fromFamily) {
      final cats = await (db.select(db.categories)
            ..where((c) => c.type.equals(TransactionType.outFlow)))
          .get();
      final saku = cats
          .where((c) => c.name.trim().toLowerCase() == 'uang saku')
          .firstOrNull;
      await service.createManual(
        policy: base.forWallet(private: false),
        date: now,
        type: TransactionType.outFlow,
        amount: amount,
        categoryId: saku?.id,
        note: 'Uang saku',
      );
    }
    await service.createManual(
      policy: base.forWallet(private: true),
      date: now,
      type: TransactionType.inFlow,
      amount: amount,
      note: fromFamily ? 'Uang saku dari keluarga' : 'Uang saku',
    );
  });
}
