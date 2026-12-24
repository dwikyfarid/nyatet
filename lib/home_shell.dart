// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/database/app_database.dart';
import 'data/seed/dev_seeder.dart';
import 'ui/providers.dart';
import 'ui/screens/cockpit_screen.dart';
import 'ui/screens/laporan_screen.dart';
import 'ui/screens/goals_screen.dart';
import 'ui/screens/transactions_screen.dart';
import 'ui/v2/tetes_style.dart';
import 'ui/v2/tokens.dart';
import 'ui/v2/water_icons.dart';

/// 4 tujuan navigasi (tema air, 11 Des 2026): Beranda · Transaksi ·
/// Laporan · Wishlist. Alokasi digabung ke Beranda sebagai mode "Atur".
/// Tombol Catat (D-18) emas di tengah menu. Antrean draf dibuka dari balon
/// ucapan di Beranda, bukan tab.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Dompet Pribadi: tema yang sama dengan palet pilihan pengguna.
    if (!ref.watch(privateWalletProvider)) return const _ShellBody();
    return Theme(
      data: NyatetTheme.private(ref.watch(walletPaletteProvider)),
      child: const _ShellBody(),
    );
  }
}

class _ShellBody extends ConsumerWidget {
  const _ShellBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(homeTabProvider).clamp(0, 3);
    final pending = ref.watch(pendingDraftsProvider);
    final pendingCount = pending.maybeWhen(
      data: (list) => list.length,
      orElse: () => 0,
    );
    final deep = SkyColors.of(context).deep;

    NavigationDestination tab(WaterGlyph g, String label) =>
        NavigationDestination(
          icon: Badge(
            isLabelVisible: g == WaterGlyph.beranda && pendingCount > 0,
            label: Text('$pendingCount'),
            child: WaterIcon(g, size: 24),
          ),
          label: label,
        );
    // Slot tengah menu = tombol Catat, bukan tab.
    const recordSlot = 2;

    return Scaffold(
      body: IndexedStack(
        index: index,
        children: const [
          CockpitScreen(),
          TransactionsScreen(),
          LaporanScreen(),
          GoalsScreen(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: TetesStyle.line, width: 2)),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: Colors.white,
            indicatorColor: Colors.transparent,
            labelTextStyle: WidgetStateProperty.resolveWith((s) {
              final on = s.contains(WidgetState.selected);
              return TetesStyle.body(12,
                  color: on ? deep : TetesStyle.grey, heavy: on);
            }),
            iconTheme: WidgetStateProperty.resolveWith(
              (s) => IconThemeData(
                color:
                    s.contains(WidgetState.selected) ? deep : TetesStyle.grey,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: index < recordSlot ? index : index + 1,
            onDestinationSelected: (i) => ref
                .read(homeTabProvider.notifier)
                .state = i < recordSlot ? i : i - 1,
            destinations: [
              tab(WaterGlyph.beranda, 'Beranda'),
              tab(WaterGlyph.transaksi, 'Transaksi'),
              const _RecordButton(),
              tab(WaterGlyph.laporan, 'Laporan'),
              tab(WaterGlyph.wishlist, 'Wishlist'),
            ],
          ),
        ),
      ),
    );
  }
}

/// D-18: aksi utama "Catat", satu ketukan dari tab mana pun.
class _RecordButton extends StatelessWidget {
  const _RecordButton();

  @override
  Widget build(BuildContext context) => Center(
        child: IconButton(
          tooltip: 'Catat',
          style: IconButton.styleFrom(
            backgroundColor: TetesStyle.gold,
            foregroundColor: TetesStyle.ink,
            fixedSize: const Size.square(60),
          ),
          onPressed: () => openQuickAdd(context),
          icon: const Icon(Icons.add_rounded, size: 34),
        ),
      );
}

/// Menu pengujian: ganti sesi admin/anggota dan muat 200 transaksi (Q-07).
class DevMenu extends ConsumerWidget {
  const DevMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return PopupMenuButton<String>(
      tooltip: 'Menu pengujian',
      onSelected: (value) async {
        switch (value) {
          case 'admin':
          case 'member':
            ref.read(sessionProvider.notifier).state = value == MemberRole.admin
                ? const Session(
                    email: 'bapak@example.com',
                    role: MemberRole.admin,
                    name: 'Bapak',
                  )
                : const Session(
                    email: 'anak@example.com',
                    role: MemberRole.member,
                    name: 'Anak',
                  );
            ref.invalidate(visibleTransactionsProvider);
            ref.invalidate(cashSummaryProvider);
            ref.invalidate(goalsProvider);
            ref.invalidate(allocationRowsProvider);
          case 'seed':
            final db = ref.read(databaseProvider);
            final created = await DevSeeder(db).seedTransactions();
            ref.invalidate(visibleTransactionsProvider);
            ref.invalidate(cashSummaryProvider);
            ref.invalidate(unallocatedProvider);
            ref.invalidate(allocationRowsProvider);
            ref.invalidate(goalsProvider);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    created == 0
                        ? 'Seed dilewati — database sudah berisi transaksi'
                        : '$created transaksi uji dimuat (2 bulan, 3 anggota, '
                            '3 tujuan)',
                  ),
                ),
              );
            }
        }
      },
      itemBuilder: (ctx) => [
        PopupMenuItem(
          value: 'admin',
          child: Text('Sesi admin${session.isAdmin ? ' ✓' : ''}'),
        ),
        PopupMenuItem(
          value: 'member',
          child: Text('Sesi anggota${session.isAdmin ? '' : ' ✓'}'),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'seed',
          child: Text('Muat data uji (200 transaksi)'),
        ),
      ],
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: Icon(Icons.more_vert),
      ),
    );
  }
}
