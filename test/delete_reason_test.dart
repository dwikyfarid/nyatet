// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/delete_reason.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/domain/transaction_service.dart';
import 'package:nyatet/ui/screens/delete_reasons_screen.dart';
import 'package:nyatet/ui/screens/settings_screen.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/widgets/transaction_detail.dart';

import 'helpers/screen_harness.dart';

void main() {
  setUpScreenHarness();

  final admin =
      AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);

  group('service', () {
    late AppDatabase db;
    late TransactionRepository repo;
    late TransactionService service;

    setUp(() {
      db = AppDatabase.memory();
      repo = TransactionRepository(db);
      service = TransactionService(
        db,
        repo,
        PocketRepository(db, FamilySettingsRepository(db)),
      );
    });
    tearDown(() => db.close());

    Future<Transaction> make({String source = 'manual'}) async {
      final id = await repo.create(
        date: DateTime.utc(2026, 11, 25),
        type: TransactionType.outFlow,
        amount: 5000,
        memberEmail: admin.email,
        source: source,
      );
      return (await db.transactionById(id))!;
    }

    test('delete stores reason', () async {
      final txn = await make();
      await service.delete(
        policy: admin,
        txn: txn,
        reason: DeleteReason.cancelled,
        note: ' refund ',
      );
      final after = (await db.transactionById(txn.id))!;
      expect(after.isDeleted, isTrue);
      expect(after.deleteReason, 'cancelled');
      expect(after.deleteNote, 'refund');
      final audit = await db.select(db.auditLogs).get();
      final deleteLog = audit.singleWhere((a) => a.action == 'delete');
      final json = jsonDecode(deleteLog.afterJson!) as Map<String, dynamic>;
      expect(json['delete_reason'], 'cancelled');
    });

    test('other requires note', () async {
      final txn = await make();
      expect(
        () =>
            service.delete(policy: admin, txn: txn, reason: DeleteReason.other),
        throwsArgumentError,
      );
      expect(
        () => service.delete(
            policy: admin, txn: txn, reason: DeleteReason.other, note: '   '),
        throwsArgumentError,
      );
      expect((await db.transactionById(txn.id))!.isDeleted, isFalse);
      await service.delete(
          policy: admin,
          txn: txn,
          reason: DeleteReason.other,
          note: 'salah orang');
      expect((await db.transactionById(txn.id))!.deleteNote, 'salah orang');
    });

    test('counts grouped by reason and source', () async {
      final a = await make(source: 'notif');
      final b = await make(source: 'notif');
      final c = await make(source: 'manual');
      await make(); // tidak dihapus
      for (final t in [a, b]) {
        await service.delete(
            policy: admin, txn: t, reason: DeleteReason.duplicate);
      }
      await service.delete(
          policy: admin, txn: c, reason: DeleteReason.inputError);

      final counts = await service.deleteReasonCounts();
      expect(counts, {
        (DeleteReason.duplicate, 'notif'): 2,
        (DeleteReason.inputError, 'manual'): 1,
      });
    });
  });

  testWidgetsScaled(
      'delete sheet lists 7 reasons and Simpan disabled until chosen',
      (tester, scale) async {
    DeleteChoice? result;
    await pumpScreen(
      tester,
      Builder(
        builder: (ctx) => Center(
          child: ElevatedButton(
            onPressed: () async => result = await showDeleteReasonSheet(ctx),
            child: const Text('buka'),
          ),
        ),
      ),
      textScale: scale,
      wrapInScaffold: true,
    );
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();

    for (final r in DeleteReason.values) {
      expect(find.text(r.label), findsOneWidget, reason: r.code);
    }
    FilledButton simpan() =>
        tester.widget(find.widgetWithText(FilledButton, 'Simpan'));
    expect(simpan().onPressed, isNull);

    await tester.tap(find.text(DeleteReason.duplicate.label));
    await tester.pumpAndSettle();
    expect(simpan().onPressed, isNotNull);

    // "Lainnya" tanpa catatan: tetap mati.
    await tester.ensureVisible(find.text(DeleteReason.other.label));
    await tester.tap(find.text(DeleteReason.other.label));
    await tester.pumpAndSettle();
    expect(simpan().onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'salah orang');
    await tester.pumpAndSettle();
    expect(simpan().onPressed, isNotNull);

    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();
    expect(result?.reason, DeleteReason.other);
    expect(result?.note, 'salah orang');
  });

  testWidgetsScaled('rekap alasan hapus tampil per sumber',
      (tester, scale) async {
    final h = await pumpScreen(
      tester,
      const DeleteReasonsScreen(),
      textScale: scale,
      seed: false,
      seedExtra: (db) async {
        final repo = TransactionRepository(db);
        for (final s in ['notif', 'notif', 'manual']) {
          final id = await repo.create(
            date: DateTime.utc(2026, 11, 25),
            type: TransactionType.outFlow,
            amount: 1000,
            memberEmail: 'bapak@example.com',
            source: s,
          );
          await repo.softDelete(id, 'bapak@example.com',
              reasonCode: DeleteReason.duplicate.code);
        }
      },
    );
    expect(find.text('Dobel'), findsOneWidget);
    expect(find.text('Notifikasi: 2'), findsOneWidget);
    expect(find.text('Manual: 1'), findsOneWidget);
    h.expectNoErrors();
  });

  testWidgetsScaled('baris Alasan hapus tampil untuk admin',
      (tester, scale) async {
    await pumpScreen(tester, const SettingsScreen(), textScale: scale);
    expect(find.text('Alasan hapus'), findsOneWidget);
  });

  testWidgetsScaled('baris Alasan hapus tersembunyi untuk anggota',
      (tester, scale) async {
    await pumpScreen(
      tester,
      const SettingsScreen(),
      textScale: scale,
      session: const Session(
          email: 'anak@example.com', role: MemberRole.member, name: 'Anak'),
    );
    expect(find.text('Alasan hapus'), findsNothing);
  });
}
