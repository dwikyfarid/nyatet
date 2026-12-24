// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/domain/transaction_service.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/cockpit_screen.dart';
import 'package:nyatet/ui/screens/draft_queue_screen.dart';
import 'package:nyatet/ui/screens/pocket_detail_screen.dart';
import 'package:nyatet/ui/screens/quick_add_screen.dart';
import 'package:nyatet/ui/widgets/quick_record.dart';

import 'helpers/screen_harness.dart';

const _admin = AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
const _anak = Session(email: 'anak@example.com', role: 'member', name: 'Anak');

Future<void> _seed(AppDatabase db) async {
  await db.delete(db.categories).go();
  for (final (id, name) in [('makan', 'Makan'), ('trans', 'Transport')]) {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(id: id, name: name, type: 'out'),
        );
    await db.into(db.budgets).insert(BudgetsCompanion.insert(
          id: '$id-2026-11',
          month: '2026-11',
          categoryId: id,
          type: const Value(BudgetType.allocation),
          allocatedAmount: const Value(500000),
        ));
  }
  final repo = PocketRepository(db, FamilySettingsRepository(db));
  await repo.startCutover(openingBalance: 1000000, at: DateTime(2026, 11, 25));
  await repo.moveMany(_admin, {const CategoryPocket('makan'): 400000});
}

Future<void> _history(AppDatabase db,
    {String who = 'bapak@example.com'}) async {
  for (var i = 0; i < 2; i++) {
    final at = DateTime(2026, 11, 10 + i);
    await db.into(db.transactions).insert(TransactionsCompanion.insert(
          id: 'h$i',
          date: at,
          type: 'out',
          amount: 5000,
          categoryId: const Value('trans'),
          merchant: const Value('Parkir'),
          memberEmail: who,
          source: 'manual',
          createdAt: at,
          updatedAt: at,
        ));
  }
}

Future<void> _draft(
  AppDatabase db, {
  String id = 'd1',
  String? cat = 'makan',
  String merchant = 'Kopi Kenangan',
}) =>
    db.into(db.transactionDrafts).insert(TransactionDraftsCompanion.insert(
          id: id,
          bankGroup: 'gopay',
          packageName: 'com.gojek.app',
          amount: 24000,
          type: 'out',
          merchant: Value(merchant),
          categoryId: Value(cat),
          occurredAt: DateTime(2026, 11, 28, 9, 42),
          receivedAt: DateTime(2026, 11, 28, 9, 42),
        ));

Future<void> _hold(WidgetTester t, HarnessHandle h, Finder f) async {
  final g = await t.startGesture(t.getCenter(f));
  for (var i = 0; i < 40; i++) {
    await t.pump(const Duration(milliseconds: 20));
  }
  await g.up();
  await settleScreen(t, h);
}

Future<List<Transaction>> _new(HarnessHandle h) async => [
      for (final r in await h.db.select(h.db.transactions).get())
        if (!r.isDeleted && !r.id.startsWith('h')) r,
    ];

void main() {
  setUpScreenHarness();

  testWidgetsScaled('draf: tahan di Beranda = tercatat, Batal = kembali',
      (t, s) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        textScale: s, seed: false, seedExtra: (db) async {
      await _seed(db);
      await _draft(db);
    });
    expect(find.text('Rp 24.000'), findsOneWidget);
    await _hold(t, h, find.byKey(const Key('draf-tahan')));
    final saved = (await _new(h)).single;
    expect((saved.amount, saved.categoryId, saved.source),
        (24000, 'makan', 'notif'));
    expect(find.byKey(const Key('draf-tahan')), findsNothing);

    await t.tap(find.text('Batal'));
    await settleScreen(t, h);
    expect(await _new(h), isEmpty);
    expect(find.byKey(const Key('draf-tahan')), findsOneWidget);
  });

  testWidgets('draf: ketukan cepat tidak mencatat', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(), seed: false,
        seedExtra: (db) async {
      await _seed(db);
      await _draft(db);
    });
    await t.tap(find.byKey(const Key('draf-tahan')));
    await settleScreen(t, h);
    expect(await _new(h), isEmpty);
    expect(find.text('Tahan sebentar untuk mencatat'), findsOneWidget);
  });

  testWidgets('draf tanpa gelas: tahan → pilih gelas → tercatat', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(), seed: false,
        seedExtra: (db) async {
      await _seed(db);
      await _draft(db, cat: null);
    });
    await _hold(t, h, find.byKey(const Key('draf-tahan')));
    expect(await _new(h), isEmpty);
    await t.tap(find.descendant(
        of: find.byType(BottomSheet), matching: find.text('Transport')));
    await settleScreen(t, h);
    expect((await _new(h)).single.categoryId, 'trans');
  });

  testWidgets('draf tanpa gelas menebak dari tempat yang sama', (t) async {
    await pumpScreen(t, const CockpitScreen(), seed: false,
        seedExtra: (db) async {
      await _seed(db);
      await _history(db);
      await _draft(db, cat: null, merchant: 'Parkir');
    });
    expect(
        find.descendant(
            of: find.byType(DraftBubble), matching: find.text('Transport')),
        findsOneWidget);
  });

  testWidgets('jumlah draf membuka antrean lengkap', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(), seed: false,
        seedExtra: (db) async {
      await _seed(db);
      await _draft(db);
      await _draft(db, id: 'd2');
    });
    await t.tap(find.text('1 draf lagi ›'));
    await settleScreen(t, h);
    expect(find.byType(DraftQueueScreen), findsOneWidget);
  });

  testWidgetsScaled('sering dicatat: tahan mencatat nominal yang sama',
      (t, s) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        textScale: s, seed: false, seedExtra: (db) async {
      await _seed(db);
      await _history(db);
    });
    await _hold(t, h, find.text('Parkir'));
    final r = (await _new(h)).single;
    expect((r.amount, r.categoryId, r.merchant), (5000, 'trans', 'Parkir'));
    expect(r.date, kHarnessNow);
  });

  testWidgetsScaled('gelas → nominal = tercatat 2 ketuk, Batal mengembalikan',
      (t, s) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        textScale: s, seed: false, seedExtra: _seed);
    await t.tap(find.text('Makan'));
    await settleScreen(t, h);
    expect(find.text('Rp 400.000'), findsOneWidget);
    await t.tap(find.text('25 rb'));
    await settleScreen(t, h);
    expect(find.byType(BottomSheet), findsNothing);
    final r = (await _new(h)).single;
    expect((r.amount, r.categoryId), (25000, 'makan'));
    expect(find.textContaining('375 rb'), findsWidgets);
    await t.tap(find.text('Batal'));
    await settleScreen(t, h);
    expect(await _new(h), isEmpty);
    expect(find.textContaining('400 rb'), findsWidgets);
  });

  testWidgets('ketuk ganda di gelas tidak ikut menekan nominal', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        seed: false, seedExtra: _seed);
    await t.tap(find.text('Makan'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('25 rb'), warnIfMissed: false);
    await settleScreen(t, h);
    expect(await _new(h), isEmpty);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('tahan tuang memindah 100 rb dari Belum dibagi', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        seed: false, seedExtra: _seed);
    await t.tap(find.text('Makan'));
    await settleScreen(t, h);
    await _hold(t, h, find.text('Tahan untuk tuang 100 rb'));
    final b = await h.container.read(pocketRepositoryProvider).balances(_admin);
    expect(b.byPocket[const CategoryPocket('makan')], 500000);
    expect(b.unallocated, 500000);
    await t.tap(find.text('Batal'));
    await settleScreen(t, h);
    final c = await h.container.read(pocketRepositoryProvider).balances(_admin);
    expect(c.unallocated, 600000);
  });

  testWidgets('Lain membuka Catat dengan gelas terpilih', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        seed: false, seedExtra: _seed);
    await t.tap(find.text('Makan'));
    await settleScreen(t, h);
    await t.tap(find.text('Lain'));
    await settleScreen(t, h);
    final s = t.widget<QuickAddScreen>(find.byType(QuickAddScreen));
    expect(s.initialCategoryId, 'makan');
  });

  testWidgets('Riwayat membuka rincian gelas', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        seed: false, seedExtra: _seed);
    await t.tap(find.text('Makan'));
    await settleScreen(t, h);
    await t.tap(find.text('Riwayat'));
    await settleScreen(t, h);
    expect(find.byType(PocketDetailScreen), findsOneWidget);
  });

  testWidgets('anggota bisa mencatat cepat dan membatalkannya', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        seed: false, session: _anak, seedExtra: (db) async {
      await _seed(db);
      await _history(db, who: 'anak@example.com');
    });
    await _hold(t, h, find.text('Parkir'));
    expect((await _new(h)).single.memberEmail, 'anak@example.com');
    await t.tap(find.text('Batal'));
    await settleScreen(t, h);
    expect(await _new(h), isEmpty);
    // Belum terkirim: server tidak perlu tahu sama sekali.
    final queue = await h.db.pendingSyncBatch();
    expect(queue.where((q) => q.targetTable == 'transactions'), isEmpty);
  });

  testWidgets('anggota tak bisa membatalkan yang sudah terkirim', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        seed: false, session: _anak, seedExtra: _seed);
    final service = h.container.read(transactionServiceProvider);
    final policy = h.container.read(accessPolicyProvider);
    final id = await service.createManual(
        policy: policy, date: kHarnessNow, type: 'out', amount: 1000);
    for (final q in await h.db.pendingSyncBatch()) {
      await h.db.markSynced(q.id);
    }
    await expectLater(service.undoCreate(policy: policy, id: id),
        throwsA(isA<AccessDenied>()));
    expect(await _new(h), hasLength(1));
  });
}
