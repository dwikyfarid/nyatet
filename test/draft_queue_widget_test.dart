// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/ui/onboarding/onboarding_flow.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/draft_queue_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.memory();
    await db.seedDefaultCategories();
  });

  tearDown(() => db.close());

  Widget wrap(Widget child) {
    return ProviderScope(
      overrides: [
        // Gerbang tol diuji di record_gate_test.
        onboardingGateEnabledProvider.overrideWithValue(false),
        databaseProvider.overrideWithValue(db),
      ],
      child: MaterialApp(home: child),
    );
  }

  testWidgets('antrean kosong menampilkan penjelasan + aksi', (tester) async {
    await tester.pumpWidget(wrap(const DraftQueueScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada draf'), findsOneWidget);
    expect(find.text('Muat draf contoh (uji F4)'), findsOneWidget);
  });

  testWidgets('antrean menampilkan progres dan draf bisa disimpan',
      (tester) async {
    await tester.runAsync(() async {
      final makan = (await (db.select(db.categories)
                ..where((c) => c.name.equals('Makan')))
              .getSingle())
          .id;
      await db.into(db.transactionDrafts).insert(
            TransactionDraftsCompanion.insert(
              id: 'd1',
              bankGroup: 'gopay',
              packageName: 'com.gojek.app',
              amount: 25000,
              type: TransactionType.outFlow,
              merchant: const Value('GoFood'),
              categoryId: Value(makan),
              occurredAt: DateTime.now().toUtc(),
              receivedAt: DateTime.now().toUtc(),
            ),
          );
      await db.into(db.transactionDrafts).insert(
            TransactionDraftsCompanion.insert(
              id: 'd2',
              bankGroup: 'bca',
              packageName: 'com.bca',
              amount: 45800,
              type: TransactionType.outFlow,
              merchant: const Value('Transportation'),
              occurredAt: DateTime.now().toUtc(),
              receivedAt: DateTime.now().toUtc(),
            ),
          );
    });

    await tester.pumpWidget(wrap(const DraftQueueScreen()));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    expect(find.text('2 belum dicatat'), findsOneWidget);
    expect(find.text('GoFood'), findsOneWidget);
    expect(find.text('Tahan'), findsNWidgets(2));

    // Ketuk biasa tidak mencatat, tahan mencatat.
    final hold = find.byKey(const Key('draf-tahan-d1'));
    await tester.tap(hold);
    await tester.pumpAndSettle();
    expect(find.text('2 belum dicatat'), findsOneWidget);
    final press = await tester.startGesture(tester.getCenter(hold));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 600));
    await press.up();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pumpAndSettle();

    expect(find.text('1 belum dicatat'), findsOneWidget);
    expect(find.text('Sudah tercatat'), findsOneWidget);

    await tester.runAsync(() async {
      final txs = await db.select(db.transactions).get();
      expect(txs, hasLength(1));
      expect(txs.single.source, TransactionSource.notif);
    });
  });
}
