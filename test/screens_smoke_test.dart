// ignore_for_file: deprecated_member_use
// Smoke test semua layar utama di 360×760, skala teks 1.0 dan 1.3, dengan
// ~200 transaksi seed. Gagal bila ada overflow/exception (lihat harness).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/draft_repository.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/budget_screen.dart';
import 'package:nyatet/ui/screens/draft_queue_screen.dart';
import 'package:nyatet/ui/screens/quick_add_screen.dart';
import 'package:nyatet/ui/screens/settings_screen.dart';
import 'package:nyatet/ui/widgets/transaction_detail.dart';

import 'helpers/screen_harness.dart';

void main() {
  setUpScreenHarness();

  /// Tab HomeShell: 0 Beranda, 1 Transaksi, 2 Alokasi, 3 Tujuan.
  Future<void> shellTab(WidgetTester t, double scale, int tab) async {
    // Label tab terpilih memastikan layar yang benar yang dirender.
    final h = await pumpScreen(
      t,
      const HomeShell(),
      textScale: scale,
      overrides: [homeTabProvider.overrideWith((ref) => tab)],
    );
    expect(find.byType(NavigationBar), findsOneWidget);
    h.expectNoErrors();
  }

  testWidgetsScaled('Beranda', (t, s) => shellTab(t, s, 0));
  // Skip dibuka oleh task U5/U6/U7 bila layar masih overflow.
  testWidgetsScaled('Transaksi', (t, s) => shellTab(t, s, 1));
  testWidgetsScaled('Alokasi', (t, s) => shellTab(t, s, 2));
  testWidgetsScaled('Tujuan', (t, s) => shellTab(t, s, 3));

  testWidgetsScaled('Catat', (t, s) async {
    await pumpScreen(t, const QuickAddScreen(), textScale: s);
  });

  testWidgetsScaled('Antrean draf (ada draf)', (t, s) async {
    final h = await pumpScreen(
      t,
      const DraftQueueScreen(),
      textScale: s,
      // DevSeeder tidak membuat draf: tanpa ini hanya state kosong yang tampil.
      seedExtra: (db) async {
        final repo = DraftRepository(db, TransactionRepository(db));
        final at = kHarnessNow.toUtc();
        await repo.addRaw(
          bankGroup: 'bca',
          packageName: 'com.bca',
          amount: 1250000,
          type: TransactionType.outFlow,
          merchant: 'Toko Serba Ada Nusantara Jaya Abadi Sentosa Makmur',
          last4: '1234',
          occurredAt: at.subtract(const Duration(minutes: 3)),
          rawText: 'Anda membelanjakan IDR 1.250.000,00 di Toko Serba Ada '
              'Nusantara Jaya Abadi Sentosa Makmur Cabang Tangerang Selatan '
              'dengan kartu debit berakhiran 1234 pada saldo tersedia.',
        );
        await repo.addRaw(
          bankGroup: 'gopay',
          packageName: 'com.gojek.app',
          amount: 25000,
          type: TransactionType.inFlow,
          occurredAt: at.subtract(const Duration(hours: 1)),
          rawText: 'Notifikasi tidak dikenali dengan teks yang sangat panjang '
              'sekali sehingga harus membungkus ke beberapa baris di layar.',
        );
      },
    );
    expect(find.byType(DraftQueueScreen), findsOneWidget);
    expect(find.textContaining('Toko Serba Ada'), findsWidgets,
        reason: 'state berisi draf harus tampil, bukan state kosong');
    h.expectNoErrors();
  });

  testWidgetsScaled('Pengaturan', (t, s) async {
    await pumpScreen(t, const SettingsScreen(), textScale: s);
  });

  testWidgetsScaled('Kategori & budget', (t, s) async {
    await pumpScreen(t, const BudgetScreen(), textScale: s);
  });

  testWidgetsScaled('Detail transaksi', (t, s) async {
    final h = await pumpScreen(
      t,
      Consumer(
        builder: (context, ref, _) => Center(
          child: ElevatedButton(
            onPressed: () async {
              final txn = await (ref
                      .read(databaseProvider)
                      .select(ref.read(databaseProvider).transactions)
                    ..limit(1))
                  .getSingle();
              if (context.mounted) showTransactionDetail(context, ref, txn);
            },
            child: const Text('buka detail'),
          ),
        ),
      ),
      textScale: s,
      wrapInScaffold: true,
    );
    await t.tap(find.text('buka detail'));
    await settleScreen(t, h);
    expect(find.textContaining('No. transaksi'), findsOneWidget);
  });
}
