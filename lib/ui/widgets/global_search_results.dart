// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/pocket/pocket_id.dart';
import '../../domain/search_service.dart';
import '../format.dart';
import '../providers.dart';
import '../screens/budget_screen.dart';
import '../screens/goals_screen.dart';
import '../screens/pocket_detail_screen.dart';
import '../v2/tetes_style.dart';
import '../v2/tx_avatar.dart';
import 'pocket_glass.dart' show glassAmount;
import 'tetes.dart';
import 'tetes_controls.dart';
import 'transaction_detail.dart';
import 'vessel.dart';

/// Hasil cari global (F15/L15), dikelompokkan per jenis. Ketuk = sumbernya.
class GlobalSearchResults extends ConsumerWidget {
  const GlobalSearchResults({
    super.key,
    required this.result,
    required this.onClear,
  });

  final GlobalSearchResult result;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (result.isEmpty) {
      return TetesMessage(
        title: 'Tidak ketemu "${result.query}"',
        text: 'Coba kata lain.',
        mood: TetesMood.cemas,
        actions: [
          FilledButton(
              onPressed: onClear, child: const Text('Hapus kata cari')),
        ],
      );
    }

    void open(Widget screen) =>
        Navigator.of(context).push(tetesRoute<void>(context, screen));
    final looks = ref.watch(glassLooksProvider);
    // Anak hanya melihat isi gelas bila admin mengizinkannya.
    final balances = ref.watch(allocationVisibleProvider)
        ? ref.watch(pocketBalancesProvider).value?.byPocket
        : null;
    final goals = {
      for (final p in ref.watch(goalsProvider).value ?? const [])
        p.goal.id: p.collected,
    };
    final members = ref.watch(memberNamesProvider).value ?? const {};
    final names = {
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        c.id: c.name,
    };
    final spent = result.transactions
        .where((t) => t.type == TransactionType.outFlow)
        .fold(0.0, (sum, t) => sum + t.amount);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        _group('Gelas', [
          for (final c in result.categories)
            if (c.type == TransactionType.outFlow)
              _Row(
                icon: VesselIcon.look(looks.glass(c.name), size: 46),
                title: c.name,
                subtitle: c.isActive ? null : 'Nonaktif',
                amount: switch (balances?[CategoryPocket(c.id)]) {
                  final v? => glassAmount(v),
                  null => null,
                },
                onTap: () => open(
                    PocketDetailScreen(id: CategoryPocket(c.id), name: c.name)),
              ),
        ]),
        _group('Wishlist', [
          for (final g in result.goals)
            _Row(
              icon: VesselIcon.look(GlassLooks.wish(g.name), size: 46),
              title: g.name,
              subtitle: g.dueDate == null ? null : formatTanggal(g.dueDate!),
              amount: goals[g.id] == null
                  ? null
                  : glassAmount(goals[g.id] as double),
              onTap: () => open(GoalDetailScreen(goalId: g.id)),
            ),
        ]),
        _group('${result.transactions.length} transaksi', [
          for (final t in result.transactions)
            _Row(
              icon: TxnIcon(type: t.type, category: names[t.categoryId]),
              title: t.merchant ?? txnPlace(t.type, names[t.categoryId]),
              subtitle: [
                formatTanggalWaktu(t.date),
                memberLabel(members, t.memberEmail),
                if (t.refNo case final no? when no.isNotEmpty) 'Ref $no',
              ].join(', '),
              amount: signedAmount(t.type, t.amount),
              amountColor: amountColor(t.type),
              onTap: () => showTransactionDetail(context, ref, t),
            ),
          if (spent > 0)
            Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.fromLTRB(16, 12, 18, 12),
              decoration: BoxDecoration(
                color: TetesStyle.cream,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                children: [
                  const Tetes(mood: TetesMood.senang, width: 44),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'Keluar ${formatRupiah(spent)}\ndari daftar di atas',
                      style: TetesStyle.title(17),
                    ),
                  ),
                ],
              ),
            ),
        ]),
        _group('Sumber masuk', [
          for (final c in result.categories)
            if (c.type != TransactionType.outFlow)
              _Row(
                icon: VesselIcon.look(looks.txn(c.type, c.name), size: 46),
                title: c.name,
                subtitle: c.isActive ? null : 'Nonaktif',
                onTap: () => open(const BudgetScreen()),
              ),
        ]),
        _group('Anggota', [
          for (final m in result.members)
            _Row(
              icon: const CircleAvatar(
                radius: 20,
                backgroundColor: kTetesSoft,
                child: Icon(Icons.person_rounded, color: TetesStyle.ink),
              ),
              title: m.name,
              subtitle: m.email,
              onTap: () {
                ref.read(txMemberFilterProvider.notifier).state = m.email;
                ref.read(homeTabProvider.notifier).state = 1;
                // Hasil cari dibuka sebagai layar push (L20): kembali ke shell.
                Navigator.of(context).maybePop();
              },
            ),
        ]),
      ],
    );
  }

  Widget _group(String title, List<Widget> children) => children.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: TetesStyle.title(18)),
              ...children,
            ],
          ),
        );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.amount,
    this.amountColor,
  });

  final Widget icon;
  final String title;
  final String? subtitle;
  final String? amount;
  final Color? amountColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border:
                Border(bottom: BorderSide(color: TetesStyle.line, width: 2)),
          ),
          child: Row(
            children: [
              ExcludeSemantics(child: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TetesStyle.body(16, heavy: true)),
                    if (subtitle case final text?)
                      Text(text,
                          style: TetesStyle.body(14, color: TetesStyle.grey)),
                  ],
                ),
              ),
              if (amount case final text?) ...[
                const SizedBox(width: 8),
                Text(text, style: TetesStyle.title(17, color: amountColor)),
              ],
            ],
          ),
        ),
      );
}
