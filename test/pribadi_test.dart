// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/domain/transaction_service.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/providers.dart';

import 'helpers/screen_harness.dart';

const _bapak = Session(email: 'bapak@example.com', role: 'admin');
const _admin = AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);

const _writeScreenshots = bool.fromEnvironment('WRITE_SCREENSHOTS');

Future<void> snapshotIfAsked(WidgetTester t, String name) async {
  if (!_writeScreenshots) return;
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    try {
      final dir = Directory('/mnt/project-files/tema-air')
        ..createSync(recursive: true);
      File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    } on FileSystemException {
      // Folder proyek tidak ada di CI.
    }
  });
}

void main() {
  setUpScreenHarness();

  group('dompet terpisah', () {
    late AppDatabase db;
    late PocketRepository family;
    late PocketRepository private;
    late TransactionService service;

    setUp(() async {
      db = AppDatabase.memory();
      await db.seedDefaultCategories();
      family = PocketRepository(db, FamilySettingsRepository(db));
      private =
          PocketRepository(db, FamilySettingsRepository(db, isPrivate: true));
      service = TransactionService(db, TransactionRepository(db), family);
    });
    tearDown(() => db.close());

    test('saldo, tuang, dan transaksi tidak saling bocor', () async {
      final start = DateTime(2026, 12, 1);
      await family.startCutover(openingBalance: 1000000, at: start);
      await private.startCutover(openingBalance: 200000, at: start);
      final cat = (await (db.select(db.categories)
                ..where((c) => c.type.equals('out')))
              .get())
          .first;
      final me = _admin.forWallet(private: true);
      await service.createManual(
        policy: me,
        date: DateTime(2026, 12, 2),
        type: TransactionType.outFlow,
        amount: 50000,
        categoryId: cat.id,
      );
      await private.move(
        policy: me,
        from: const Unallocated(),
        to: CategoryPocket(cat.id),
        amount: 80000,
      );

      final fam = await family.balances(_admin);
      final mine = await private.balances(me);
      expect(fam.totalKas, 1000000);
      expect(fam.byPocket, isEmpty);
      expect(mine.totalKas, 150000);
      expect(mine.unallocated, 120000);
      expect(mine.byPocket[CategoryPocket(cat.id)], 30000);

      final familyList = await service.listVisible(_admin);
      final privateList = await service.listVisible(me);
      expect(familyList, isEmpty);
      expect(privateList.single.isPrivate, isTrue);
      expect((await db.select(db.pocketMoves).get()).single.isPrivate, isTrue);
    });

    test('pribadi orang lain tak terlihat, admin pun tidak', () async {
      final now = DateTime(2026, 12, 2);
      final t = Transaction(
        id: 'p',
        date: now,
        type: TransactionType.outFlow,
        amount: 1,
        account: '',
        memberEmail: 'adik@example.com',
        source: TransactionSource.manual,
        isPrivate: true,
        createdAt: now,
        updatedAt: now,
        isDeleted: false,
      );
      expect(_admin.canView(t).allowed, isFalse);
      expect(_admin.forWallet(private: true).canView(t).allowed, isFalse);
      expect(_admin.forWallet(private: true).canEdit(t).allowed, isFalse);
      const adik =
          AccessPolicy(email: 'adik@example.com', role: MemberRole.member);
      final adikPrivate = adik.forWallet(private: true);
      expect(adikPrivate.canView(t).allowed, isTrue);
      expect(adikPrivate.canDelete(t).allowed, isTrue);
      expect(adikPrivate.canManagePockets, isTrue);
      expect(adik.canManagePockets, isFalse);
    });
  });

  testWidgetsScaled('Beranda: pindah ke Pribadi, mulai, uang saku',
      (t, scale) async {
    final h = await pumpScreen(t, const HomeShell(),
        textScale: scale, session: _bapak, seed: false);
    expect(find.byKey(const Key('wallet-switch')), findsOneWidget);
    await t.tap(find.text('Pribadi'));
    await settleScreen(t, h);
    expect(h.container.read(privateWalletProvider), isTrue);
    expect(find.byKey(const Key('private-start')), findsOneWidget);
    await t.enterText(find.byKey(const Key('private-opening')), '500000');
    await t.tap(find.byKey(const Key('private-start-button')));
    await settleScreen(t, h);
    expect(find.byKey(const Key('belum-dibagi-amount')), findsOneWidget);
    expect(find.text('Rp 500.000'), findsWidgets);
    if (scale == 1.0) await snapshotIfAsked(t, 'pribadi.png');

    await t.scrollUntilVisible(
      find.byKey(const Key('uang-saku')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byKey(const Key('uang-saku')));
    await settleScreen(t, h);
    await t.enterText(find.byKey(const Key('uang-saku-amount')), '100000');
    await t.tap(find.byKey(const Key('uang-saku-simpan')));
    await settleScreen(t, h);
    final rows = await h.db.select(h.db.transactions).get();
    expect(rows, hasLength(2));
    expect(
      rows.where((r) => r.isPrivate && r.type == TransactionType.inFlow),
      hasLength(1),
    );
    expect(
      rows.where((r) => !r.isPrivate && r.type == TransactionType.outFlow),
      hasLength(1),
    );

    await t.scrollUntilVisible(
      find.byKey(const Key('wallet-switch')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Keluarga'));
    await t.pump();
    await t.tap(find.text('Keluarga'));
    await settleScreen(t, h);
    expect(h.container.read(privateWalletProvider), isFalse);
    expect(find.byKey(const Key('private-start')), findsNothing);
  });
}
