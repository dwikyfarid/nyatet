import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/allocation_repository.dart';
import 'package:nyatet/domain/budget_repository.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/domain/report_service.dart';
import 'package:nyatet/domain/transaction_service.dart';

const makan = CategoryPocket('makan');
const g1 = GoalPocket('g1');
const un = Unallocated();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FamilySettingsRepository settings;
  late PocketRepository pockets;
  late TransactionRepository txns;
  const admin =
      AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
  const member =
      AccessPolicy(email: 'ibu@example.com', role: MemberRole.member);

  Future<void> addCategory(String id) => db.into(db.categories).insert(
        CategoriesCompanion.insert(id: id, name: id, type: 'out'),
      );

  Future<void> addGoal(String id, {double monthly = 0}) =>
      db.into(db.goals).insert(
            GoalsCompanion.insert(
              id: id,
              name: id,
              targetAmount: 10000000,
              monthlyAllocation: monthly,
              updatedAt: DateTime.now().toUtc(),
            ),
          );

  Future<void> setAllocation(String cat, String month, double amount) =>
      db.into(db.budgets).insert(
            BudgetsCompanion.insert(
              id: '$cat-$month',
              month: month,
              categoryId: cat,
              type: const Value(BudgetType.allocation),
              allocatedAmount: Value(amount),
            ),
          );

  Future<void> start(double opening) =>
      pockets.startCutover(openingBalance: opening, at: DateTime(2020));

  setUp(() {
    db = AppDatabase.memory();
    settings = FamilySettingsRepository(db);
    pockets = PocketRepository(db, settings);
    txns = TransactionRepository(db);
  });

  tearDown(() async => db.close());

  test('balances is all zero before cutover', () async {
    final b = await pockets.balances(admin);
    expect(b.totalKas, 0);
    expect(b.unallocated, 0);
    expect(b.byPocket, isEmpty);
  });

  test('member cannot move', () async {
    await start(1000000);
    expect(
      () => pockets.move(
        policy: member,
        from: un,
        to: makan,
        amount: 1000,
      ),
      throwsA(isA<AccessDenied>()),
    );
  });

  test('move validates amount and identical pockets', () async {
    await start(1000000);
    expect(
      () => pockets.move(policy: admin, from: un, to: makan, amount: 0),
      throwsA(isA<AllocationRuleViolation>()),
    );
    expect(
      () => pockets.move(policy: admin, from: un, to: un, amount: 10),
      throwsA(isA<AllocationRuleViolation>()),
    );
  });

  test('move writes atomically with sync and audit', () async {
    await start(1000000);
    await pockets.move(
      policy: admin,
      from: un,
      to: makan,
      amount: 250000,
      note: 'jatah',
    );
    final b = await pockets.balances(admin);
    expect(b.unallocated, 750000);
    expect(b.byPocket[makan], 250000);
    final queue = await db.pendingSyncBatch();
    expect(queue.where((q) => q.targetTable == 'pocket_moves'), hasLength(1));
    expect(queue.where((q) => q.targetTable == 'family_settings'), isNotEmpty);
    final audit = await db.select(db.auditLogs).get();
    expect(audit.where((a) => a.action == 'pocket_move'), hasLength(1));
  });

  test('goal pocket cannot go below zero on move', () async {
    await start(1000000);
    await pockets.move(policy: admin, from: un, to: g1, amount: 100000);
    expect(
      () => pockets.move(policy: admin, from: g1, to: makan, amount: 100001),
      throwsA(
        isA<AllocationRuleViolation>()
            .having((e) => e.message, 'message', 'Saldo tujuan tidak cukup'),
      ),
    );
    await pockets.move(policy: admin, from: g1, to: makan, amount: 100000);
    expect((await pockets.balances(admin)).byPocket[g1], 0);
  });

  test('moveMany is all-or-nothing', () async {
    await start(1000000);
    await expectLater(
      pockets.moveMany(admin, {makan: 100000, g1: -5}),
      throwsA(isA<AllocationRuleViolation>()),
    );
    expect((await pockets.balances(admin)).unallocated, 1000000);
    await pockets.moveMany(admin, {makan: 100000, g1: 200000});
    final b = await pockets.balances(admin);
    expect(b.unallocated, 700000);
    expect(b.byPocket[g1], 200000);
  });

  test('moveManyFrom in move mode rolls back all moves on a failing target',
      () async {
    await start(1000000);
    await pockets.moveMany(admin, {makan: 300000});
    await expectLater(
      pockets.moveManyFrom(admin, makan, {g1: 100000, un: -5}),
      throwsA(isA<AllocationRuleViolation>()),
    );
    final b = await pockets.balances(admin);
    expect(b.byPocket[makan], 300000);
    expect(b.byPocket[g1] ?? 0, 0);
  });

  test('allocation carries forward', () async {
    await setAllocation('makan', '2026-11', 2000000);
    expect(
      await pockets.allocationFor('makan', DateTime(2026, 12, 5)),
      2000000,
    );
    expect(await pockets.allocationFor('makan', DateTime(2026, 10, 5)), 0);
    await setAllocation('makan', '2026-12', 2500000);
    expect(
      await pockets.allocationFor('makan', DateTime(2026, 12, 5)),
      2500000,
    );
  });

  test('suggestedSplit second income', () async {
    await addCategory('makan');
    await setAllocation(
        'makan', ReportService.monthKey(DateTime.now()), 2000000);
    await start(5000000);
    var s = await pockets.suggestedSplit(DateTime.now());
    expect(s[makan], 2000000);
    await pockets.move(policy: admin, from: un, to: makan, amount: 2000000);
    s = await pockets.suggestedSplit(DateTime.now());
    expect(s[makan] ?? 0, 0);
  });

  test('suggestedSplit scales down when unallocated short', () async {
    await addCategory('makan');
    await addCategory('listrik');
    await addGoal('g1', monthly: 1000000);
    final key = ReportService.monthKey(DateTime.now());
    await setAllocation('makan', key, 1500000);
    await setAllocation('listrik', key, 500000);
    await start(1500000);
    final s = await pockets.suggestedSplit(DateTime.now());
    expect(s[makan], 750000);
    expect(s[const CategoryPocket('listrik')], 250000);
    expect(s[g1], 500000);
  });

  test('closePocket returns balance', () async {
    await start(1000000);
    await pockets.move(policy: admin, from: un, to: makan, amount: 300000);
    await pockets.closePocket(admin, makan);
    final b = await pockets.balances(admin);
    expect(b.byPocket[makan], 0);
    expect(b.unallocated, 1000000);
  });

  test('closePocket covers a negative pocket from Belum dibagi', () async {
    await start(1000000);
    await txns.create(
      date: DateTime.now(),
      type: TransactionType.outFlow,
      amount: 200000,
      memberEmail: admin.email,
      source: TransactionSource.manual,
      categoryId: 'makan',
    );
    await pockets.closePocket(admin, makan);
    final b = await pockets.balances(admin);
    expect(b.byPocket[makan], 0);
    expect(b.unallocated, 800000);
  });

  test('deactivating a category closes its pocket', () async {
    await addCategory('makan');
    await start(1000000);
    await pockets.move(policy: admin, from: un, to: makan, amount: 300000);
    final budgets = BudgetRepository(db, ReportService(db), pockets);
    await budgets.deactivateCategory(policy: admin, id: 'makan');
    final b = await pockets.balances(admin);
    expect(b.byPocket[makan], 0);
    expect(b.unallocated, 1000000);
  });

  test('startCutover keeps old goal progress', () async {
    await addGoal('g1');
    await txns.create(
      date: DateTime(2026, 10, 1),
      type: TransactionType.goalDeposit,
      amount: 1000000,
      memberEmail: admin.email,
      source: TransactionSource.manual,
      goalId: 'g1',
    );
    await pockets.startCutover(
      openingBalance: 5000000,
      at: DateTime(2026, 12, 1),
    );
    // Spec: saldo pembuka = Total kas yang diketik; setoran lama dibawa
    // dari Belum dibagi ke kantong tujuan.
    final b = await pockets.balances(admin);
    expect(b.byPocket[g1], 1000000);
    expect(b.unallocated, 4000000);
    expect(b.totalKas, 5000000);
    expect(await settings.openingBalance(), 5000000);
  });

  test('startCutover carries deposits of done goals too', () async {
    await addGoal('g1');
    await (db.update(db.goals)..where((g) => g.id.equals('g1')))
        .write(const GoalsCompanion(status: Value('done')));
    await txns.create(
      date: DateTime(2026, 10, 1),
      type: TransactionType.goalDeposit,
      amount: 1000000,
      memberEmail: admin.email,
      source: TransactionSource.manual,
      goalId: 'g1',
    );
    await pockets.startCutover(
      openingBalance: 5000000,
      at: DateTime(2026, 12, 1),
    );
    final b = await pockets.balances(admin);
    expect(b.byPocket[g1], 1000000);
    expect(b.unallocated, 4000000);
  });

  test(
      'carry moves use deterministic ids so a second device does not '
      'duplicate them', () async {
    await addGoal('g1');
    await txns.create(
      date: DateTime(2026, 10, 1),
      type: TransactionType.goalDeposit,
      amount: 1000000,
      memberEmail: admin.email,
      source: TransactionSource.manual,
      goalId: 'g1',
    );
    await pockets.startCutover(
      openingBalance: 5000000,
      at: DateTime(2026, 12, 1),
    );
    // HP kedua belum menerima setelan cutover lalu menjalankan carry lagi.
    await (db.delete(db.familySettings)
          ..where((s) => s.key.equals(FamilySettingsRepository.cutoverKey)))
        .go();
    await pockets.startCutover(
      openingBalance: 5000000,
      at: DateTime(2026, 12, 2),
    );
    final moves = await db.select(db.pocketMoves).get();
    expect(moves, hasLength(1));
    expect(moves.single.id, 'cutover:g1');
    expect((await pockets.balances(admin)).byPocket[g1], 1000000);
  });

  test('startCutover stores the full instant', () async {
    final at = DateTime.utc(2026, 12, 1, 9, 30);
    await pockets.startCutover(openingBalance: 0, at: at);
    expect(await settings.cutover(), at);
  });

  test('updateCategory isActive false closes its pocket', () async {
    await addCategory('makan');
    await start(1000000);
    await pockets.move(policy: admin, from: un, to: makan, amount: 300000);
    final budgets = BudgetRepository(db, ReportService(db), pockets);
    await budgets.updateCategory(policy: admin, id: 'makan', isActive: false);
    final b = await pockets.balances(admin);
    expect(b.byPocket[makan], 0);
    expect(b.unallocated, 1000000);
  });

  test('suggestedSplit ignores system carry moves in cutover month', () async {
    final now = DateTime.now();
    await addGoal('g1', monthly: 500000);
    await txns.create(
      date: DateTime(now.year, now.month - 1, 1),
      type: TransactionType.goalDeposit,
      amount: 1000000,
      memberEmail: admin.email,
      source: TransactionSource.manual,
      goalId: 'g1',
    );
    await pockets.startCutover(
      openingBalance: 5000000,
      at: DateTime(now.year, now.month, now.day),
    );
    final s = await pockets.suggestedSplit(now);
    expect(s[g1], 500000);
  });

  test('startCutover twice throws and writes nothing', () async {
    await addGoal('g1');
    await txns.create(
      date: DateTime(2026, 10, 1),
      type: TransactionType.goalDeposit,
      amount: 1000000,
      memberEmail: admin.email,
      source: TransactionSource.manual,
      goalId: 'g1',
    );
    await pockets.startCutover(
      openingBalance: 5000000,
      at: DateTime(2026, 12, 1),
    );
    final movesBefore = (await db.select(db.pocketMoves).get()).length;
    await expectLater(
      pockets.startCutover(openingBalance: 9000000, at: DateTime(2026, 12, 2)),
      throwsA(
        isA<StateError>()
            .having((e) => e.message, 'message', 'Cutover sudah dilakukan'),
      ),
    );
    expect((await db.select(db.pocketMoves).get()).length, movesBefore);
    expect(await settings.openingBalance(), 5000000);
    final b = await pockets.balances(admin);
    expect(b.byPocket[g1], 1000000);
    expect(b.unallocated, 4000000);
  });

  test('startCutover carries goal rows dated after cutover date too', () async {
    await addGoal('g1');
    await txns.create(
      date: DateTime(2026, 11, 1),
      type: TransactionType.goalDeposit,
      amount: 1000000,
      memberEmail: admin.email,
      source: TransactionSource.manual,
      goalId: 'g1',
    );
    await txns.create(
      date: DateTime(2026, 12, 5),
      type: TransactionType.goalDeposit,
      amount: 700000,
      memberEmail: admin.email,
      source: TransactionSource.manual,
      goalId: 'g1',
    );
    await pockets.startCutover(
      openingBalance: 5000000,
      at: DateTime(2026, 12, 1),
    );
    final b = await pockets.balances(admin);
    expect(b.byPocket[g1], 1700000);
    expect(b.unallocated, 3300000);
    expect(b.totalKas, 5000000);
    expect(await settings.openingBalance(), 5000000);
  });

  test('cutover accepts legacy date-only values', () async {
    await db.into(db.familySettings).insert(FamilySettingsCompanion.insert(
          key: FamilySettingsRepository.cutoverKey,
          value: '2026-12-01',
          updatedAt: DateTime.now().toUtc(),
        ));
    expect(await settings.cutover(), DateTime(2026, 12, 1).toUtc());
  });

  test('settings round-trip and enqueue sync', () async {
    expect(await settings.incomeEstimate(), isNull);
    expect(await settings.cutover(), isNull);
    final at = DateTime.utc(2026, 12, 1);
    await settings.save(
        incomeEstimate: 8000000, openingBalance: 12.5, cutover: at);
    expect(await settings.incomeEstimate(), 8000000);
    expect(await settings.openingBalance(), 12.5);
    expect(await settings.cutover(), at);
    final queue = await db.pendingSyncBatch();
    expect(queue.map((q) => q.rowId).toSet(), {
      'income_estimate',
      'opening_balance',
      'pocket_cutover',
    });
    expect(queue.every((q) => q.targetTable == 'family_settings'), isTrue);
  });
}
