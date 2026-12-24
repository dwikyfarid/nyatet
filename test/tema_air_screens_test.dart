// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/goals_screen.dart';
import 'package:nyatet/ui/screens/transactions_screen.dart';
import 'package:nyatet/ui/widgets/wish_jar.dart';

import 'helpers/screen_harness.dart';

const _admin = AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
const _bapak = Session(email: 'bapak@example.com', role: 'admin');

/// Tangkapan PNG hanya bila diminta:
/// `flutter test --dart-define=WRITE_SCREENSHOTS=true test/tema_air_screens_test.dart`.
const _writeScreenshots = bool.fromEnvironment('WRITE_SCREENSHOTS');

Future<void> _snapshot(WidgetTester t, String name, {Finder? of}) async {
  if (!_writeScreenshots) return;
  final boundary = t.renderObject<RenderRepaintBoundary>(
    of == null
        ? find.byType(RepaintBoundary).first
        : find.ancestor(of: of, matching: find.byType(RepaintBoundary)).last,
  );
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/mnt/project-files/tema-air');
    try {
      dir.createSync(recursive: true);
      File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    } on FileSystemException {
      // Folder proyek tidak ada di CI: tangkapan hanya untuk laporan.
    }
  });
}

/// Kantong aktif: tiap alokasi bulan uji diisi 80%, sisanya Belum dibagi.
Future<void> _pockets(AppDatabase db) async {
  final repo = PocketRepository(db, FamilySettingsRepository(db));
  await repo.startCutover(openingBalance: 49800000, at: DateTime(2026, 11, 1));
  final budgets = await (db.select(db.budgets)
        ..where((b) => b.month.equals(kHarnessMonth)))
      .get();
  if (budgets.isEmpty) {
    final cats = await (db.select(db.categories)
          ..where((c) => c.type.equals('out')))
        .get();
    for (final (i, c) in cats.take(8).indexed) {
      await db.into(db.budgets).insert(BudgetsCompanion.insert(
            id: '${c.id}-$kHarnessMonth',
            month: kHarnessMonth,
            categoryId: c.id,
            type: const Value(BudgetType.allocation),
            allocatedAmount: Value(500000.0 * (i + 1)),
          ));
    }
  }
  final all = await (db.select(db.budgets)
        ..where((b) => b.month.equals(kHarnessMonth)))
      .get();
  await repo.moveMany(_admin, {
    for (final b in all.skip(1))
      CategoryPocket(b.categoryId): b.allocatedAmount * 0.8,
  });
}

void main() {
  setUpScreenHarness();

  testWidgets('Wishlist kosong menjelaskan fungsinya', (t) async {
    await pumpScreen(t, const GoalsScreen(), seed: false, session: _bapak);
    expect(find.text('Sumurmu masih kosong'), findsOneWidget);
    await _snapshot(t, 'wishlist-kosong.png');
  });

  testWidgetsScaled('Transaksi: tab Tuang = riwayat tuang antar-gelas',
      (t, s) async {
    final h = await pumpScreen(t, const TransactionsScreen(),
        textScale: s, session: _bapak, seedExtra: (db) async {
      final cat = (await (db.select(db.categories)
                ..where((c) => c.type.equals('out')))
              .get())
          .first;
      for (final (i, (from, to, amount)) in [
        ('unallocated', 'cat:${cat.id}', 750000.0),
        ('cat:${cat.id}', 'unallocated', 50000.0),
      ].indexed) {
        final d = DateTime(2026, 11, 20 + i);
        await db.into(db.pocketMoves).insert(PocketMovesCompanion.insert(
              id: 'm$i',
              date: d,
              amount: amount,
              fromPocket: from,
              toPocket: to,
              memberEmail: 'bapak@example.com',
              createdAt: d,
              updatedAt: d,
            ));
      }
    });
    await t.tap(find.byKey(const Key('tx-tab-Tuang')));
    await settleScreen(t, h);
    expect(h.container.read(txTuangTabProvider), isTrue);
    expect(find.byKey(const Key('tuang-list')), findsOneWidget);
    expect(find.textContaining('ke Belum dibagi'), findsOneWidget);
    expect(find.text('1 kali tuang'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('tuang-total')),
        matching: find.text('Rp 750.000'),
        matchRoot: true,
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('tx-filter')), findsNothing);
    if (s == 1.0) await _snapshot(t, 'transaksi-tuang.png');
    await t.tap(find.byKey(const Key('tx-tab-Keluar')));
    await settleScreen(t, h);
    expect(h.container.read(txTuangTabProvider), isFalse);
    expect(find.byKey(const Key('tuang-list')), findsNothing);
  });

  testWidgetsScaled('Transaksi: anggota tanpa akses kantong tidak lihat Tuang',
      (t, s) async {
    await pumpScreen(t, const TransactionsScreen(),
        textScale: s,
        session: const Session(email: 'adik@example.com', role: 'member'));
    expect(find.byKey(const Key('tx-tab-Tuang')), findsNothing);
  });

  testWidgetsScaled('Transaksi: tab Keluar/Masuk = filter jenis', (t, s) async {
    final h = await pumpScreen(t, const TransactionsScreen(), textScale: s);
    await t.tap(find.byKey(const Key('tx-tab-Keluar')));
    await settleScreen(t, h);
    expect(h.container.read(txTypeFilterProvider), TransactionType.outFlow);
    expect(find.textContaining('+Rp'), findsNothing);
    await t.tap(find.byKey(const Key('tx-tab-Masuk')));
    await settleScreen(t, h);
    expect(h.container.read(txTypeFilterProvider), TransactionType.inFlow);
    expect(find.textContaining('+Rp'), findsWidgets);
    await t.tap(find.byKey(const Key('tx-tab-Semua')));
    await settleScreen(t, h);
    expect(h.container.read(txTypeFilterProvider), isNull);
  });

  testWidgets('tema air: Beranda, Laporan, Wishlist, Atur di 360dp', (t) async {
    final h = await pumpScreen(t, const HomeShell(),
        session: _bapak,
        seedExtra: _pockets,
        overrides: [devToolsEnabledProvider.overrideWithValue(false)]);
    expect(find.byKey(const Key('misi-bulanan')), findsOneWidget);
    expect(find.byKey(const Key('level-keluarga')), findsOneWidget);
    await _snapshot(t, 'beranda.png');
    for (final (label, file) in const [
      ('Transaksi', 'transaksi.png'),
      ('Laporan', 'laporan.png'),
      ('Wishlist', 'wishlist.png'),
    ]) {
      await t.tap(find.descendant(
          of: find.byType(NavigationBar), matching: find.text(label)));
      await settleScreen(t, h);
      await _snapshot(t, file);
    }
    // Detail wishlist: tempayan + kalender timba.
    await t.tap(find.byType(WishJar).first);
    await settleScreen(t, h);
    expect(find.byKey(const Key('wish-calendar')), findsOneWidget);
    await _snapshot(t, 'wishlist-detail.png');
    await t.pageBack();
    await settleScreen(t, h);
    // Form impian langkah 2: ritme mingguan.
    await t.tap(find.byTooltip('Tambah impian'));
    await settleScreen(t, h);
    await t.enterText(find.byType(TextField).at(0), 'Sepeda');
    await t.enterText(find.byType(TextField).at(1), '6000000');
    await t.tap(find.text('Lanjut'));
    await settleScreen(t, h);
    await t.tap(find.text('Mingguan'));
    await t.enterText(find.byKey(const Key('wish-rhythm-amount')), '100000');
    await settleScreen(t, h);
    expect(find.byKey(const Key('wish-rhythm-hint')), findsOneWidget);
    await _snapshot(t, 'wishlist-ritme.png',
        of: find.byKey(const Key('wish-rhythm')));
    await t.tapAt(const Offset(180, 40));
    await settleScreen(t, h);
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Beranda')));
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('atur-gelas')));
    await settleScreen(t, h);
    expect(find.text('Atur gelas'), findsOneWidget);
    await _snapshot(t, 'atur.png');
  });
}
