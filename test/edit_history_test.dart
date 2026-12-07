// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/delete_reason.dart';
import 'package:nyatet/domain/edit_history.dart';
import 'package:nyatet/ui/widgets/transaction_detail.dart';

import 'helpers/screen_harness.dart';

String _j(Map<String, Object?> m) => jsonEncode({
      'amount': 50000.0,
      'type': 'out',
      'category_id': null,
      'date': '2026-12-07',
      'merchant': 'Warung',
      'note': null,
      'account': 'BCA',
      'goal_id': null,
      'updated_at': '2026-12-07T08:00:00Z',
      'is_deleted': false,
      ...m,
    });

void main() {
  setUpScreenHarness();

  group('diff', () {
    test('diff shows only changed fields', () {
      final d = diffTransactionJson(
        _j({}),
        _j({
          'merchant': 'Toko',
          'updated_at': '2026-12-08T08:00:00Z',
          'is_deleted': true,
        }),
      );
      expect(d, hasLength(1));
      expect(d.single.field, 'merchant');
      expect(d.single.label, 'Merchant');
      expect(d.single.before, 'Warung');
      expect(d.single.after, 'Toko');
    });

    test('amount formatted as rupiah', () {
      final d = diffTransactionJson(_j({}), _j({'amount': 1250000.0}));
      expect(d.single.label, 'Nominal');
      expect(d.single.before, 'Rp 50.000');
      expect(d.single.after, 'Rp 1.250.000');
    });

    test('names resolve for category and goal; empty becomes null', () {
      final d = diffTransactionJson(
        _j({'category_id': 'c1'}),
        _j({'category_id': 'c2', 'note': 'baru'}),
        categoryNames: {'c1': 'Makan', 'c2': 'Transport'},
      );
      expect(d.map((c) => c.label), ['Kategori', 'Catatan']);
      expect(d[0].before, 'Makan');
      expect(d[0].after, 'Transport');
      expect(d[1].before, isNull);
    });
  });

  group('historyFor', () {
    late AppDatabase db;
    late TransactionRepository repo;
    setUp(() {
      db = AppDatabase.memory();
      repo = TransactionRepository(db);
    });
    tearDown(() => db.close());

    Future<String> make() => repo.create(
          date: DateTime(2026, 12, 7),
          type: TransactionType.outFlow,
          amount: 50000,
          memberEmail: 'anak@example.com',
          source: 'manual',
        );

    Future<void> audit(
      String id,
      String action,
      Duration offset, {
      String? before,
      String? after,
    }) =>
        db.into(db.auditLogs).insert(AuditLogsCompanion.insert(
              id: 'a-$action-${offset.inMinutes}',
              ts: DateTime.utc(2026, 12, 7, 8).add(offset),
              memberEmail: 'anak@example.com',
              action: action,
              txnId: Value(id),
              beforeJson: Value(before),
              afterJson: Value(after),
            ));

    test('create entry has no changes', () async {
      final id = await make();
      await audit(id, 'create', Duration.zero, after: _j({}));
      final h = await EditHistory(db).historyFor(id);
      expect(h.single.action, 'create');
      expect(h.single.changes, isEmpty);
    });

    test('update entry lists changes, newest first', () async {
      final id = await make();
      await audit(id, 'create', Duration.zero, after: _j({}));
      await audit(id, 'update', const Duration(hours: 1),
          before: _j({}), after: _j({'amount': 75000.0}));
      final h = await EditHistory(db).historyFor(id);
      expect(h.map((e) => e.action), ['update', 'create']);
      expect(h.first.changes.single.after, 'Rp 75.000');
    });

    test('delete entry carries reason label', () async {
      final id = await make();
      final txn = (await db.transactionById(id))!;
      await repo.softDelete(
        txn.id,
        'bapak@example.com',
        reasonCode: DeleteReason.duplicate.code,
      );
      final h = await EditHistory(db).historyFor(id);
      final del = h.firstWhere((e) => e.action == 'delete');
      expect(del.deleteReasonLabel, 'Dobel');
      expect(del.changes, isEmpty);
    });

    test('member cannot read history of someone else\'s transaction', () async {
      final id = await make();
      await audit(id, 'create', Duration.zero, after: _j({}));
      const other = AccessPolicy(email: 'adik@example.com', role: 'member');
      const owner = AccessPolicy(email: 'anak@example.com', role: 'member');
      expect(await EditHistory(db).historyFor(id, policy: other), isEmpty);
      expect(await EditHistory(db).historyFor(id, policy: owner), isNotEmpty);
    });
  });

  testWidgetsScaled('old value has lineThrough decoration',
      (tester, scale) async {
    await pumpScreen(
      tester,
      HistoryList(
        entries: [
          HistoryEntry(
            ts: DateTime(2026, 12, 7, 15, 3),
            memberEmail: 'bapak@example.com',
            action: 'update',
            changes: const [
              FieldChange(
                field: 'amount',
                label: 'Nominal',
                before: 'Rp 50.000',
                after: 'Rp 75.000',
              ),
            ],
          ),
        ],
        memberNames: const {'bapak@example.com': 'Bapak'},
      ),
      textScale: scale,
      seed: false,
      wrapInScaffold: true,
    );
    expect(find.text('7 Des 2026 15:03 · Bapak'), findsOneWidget);
    final rich = tester.widget<RichText>(find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().startsWith('Nominal')));
    final spans = <TextSpan>[];
    rich.text.visitChildren((s) {
      if (s is TextSpan) spans.add(s);
      return true;
    });
    final old = spans.firstWhere((s) => s.text == 'Rp 50.000');
    expect(old.style?.decoration, TextDecoration.lineThrough);
    final neu = spans.firstWhere((s) => s.text == 'Rp 75.000');
    expect(neu.style?.decoration, isNull);
  });
}
