import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/data/seed/dev_seeder.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/allocation_repository.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/domain/budget_repository.dart';
import 'package:nyatet/domain/report_service.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/ui/widgets/pocket_tile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late TransactionRepository repo;
  late ReportService reports;
  late AllocationRepository allocations;
  late BudgetRepository budgets;
  late PocketRepository pockets;
  late FamilySettingsRepository settings;
  late List<Category> cats;

  final admin =
      AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
  final anak = AccessPolicy(email: 'anak@example.com', role: MemberRole.member);
  const monthKey = '2026-11';
  final date = DateTime(2026, 11, 10, 12);

  setUp(() async {
    db = AppDatabase.memory();
    await db.seedDefaultCategories();
    repo = TransactionRepository(db);
    reports = ReportService(db);
    settings = FamilySettingsRepository(db);
    pockets = PocketRepository(db, settings);
    allocations = AllocationRepository(db, reports, pockets, settings);
    budgets = BudgetRepository(db, reports, pockets);
    cats = await db.select(db.categories).get();
  });

  tearDown(() async {
    await db.close();
  });

  Category cat(String name) => cats.firstWhere((c) => c.name == name);

  Future<void> spend(double amount,
      {String? name, String member = 'bapak@example.com'}) {
    return repo.create(
      date: date,
      type: TransactionType.outFlow,
      amount: amount,
      memberEmail: member,
      source: TransactionSource.manual,
      categoryId: cat(name ?? 'Makan').id,
    );
  }

  Future<CategoryBudgetStatus> statusOf(String name,
      {AccessPolicy? policy}) async {
    final list = await budgets.status(policy ?? admin, monthKey);
    return list.firstWhere((s) => s.category.name == name);
  }

  test('F7: kategori awal 10 sesuai daftar backlog', () async {
    final names = cats.map((c) => c.name).toSet();
    expect(
      names,
      containsAll([
        'Makan',
        'Belanja Dapur',
        'Transport',
        'Listrik/Air/Internet',
        'Sekolah',
        'Kesehatan',
        'Cicilan',
        'Hiburan',
        'Gaji',
        'Lain-lain',
      ]),
    );
  });

  test('F7/D-48: alokasi dibanding terpakai, selalu teks persen + panah',
      () async {
    await allocations.setAllocation(
      policy: admin,
      monthKey: monthKey,
      categoryId: cat('Makan').id,
      amount: 1000000,
    );

    await spend(750000);
    var s = await statusOf('Makan');
    expect(s.hasAllocation, isTrue);
    expect(s.percentLabel, '75% ▼');
    expect(s.spentLabel, 'Rp 750.000 / Rp 1.000.000');

    await spend(300000); // 105%
    s = await statusOf('Makan');
    expect(s.percentLabel, '105% ▼');
    // D-11: ▲ khusus masuk.
    expect(s.percentLabel.contains('▲'), isFalse);
    // Tanpa kantong (cutover belum diset) tidak ada saldo/peringatan.
    expect(s.balance, isNull);
  });

  test('peringatan amber berasal dari saldo kantong, bukan batas budget',
      () async {
    await settings.save(cutover: DateTime.utc(2026, 11, 1), openingBalance: 0);
    await repo.create(
      date: date,
      type: TransactionType.inFlow,
      amount: 1000000,
      memberEmail: 'bapak@example.com',
      source: TransactionSource.manual,
      categoryId: cat('Gaji').id,
    );
    await allocations.setAllocation(
      policy: admin,
      monthKey: monthKey,
      categoryId: cat('Makan').id,
      amount: 500000,
    );
    await pockets.move(
      policy: admin,
      from: const Unallocated(),
      to: CategoryPocket(cat('Makan').id),
      amount: 500000,
    );
    await spend(450000);

    final s = await statusOf('Makan');
    expect(s.balance, 50000);
    expect(
      pocketStatus(
        id: CategoryPocket(s.category.id),
        balance: s.balance!,
        monthAllocation: s.allocation,
      ),
      PocketStatus.hampirHabis,
    );
  });

  test('kantong kategori bersaldo tepat 0 dengan alokasi: amber', () {
    expect(
      pocketStatus(
        id: const CategoryPocket('makan'),
        balance: 0,
        monthAllocation: 500000,
      ),
      PocketStatus.hampirHabis,
    );
    // Tanpa alokasi atau kantong tujuan: tetap netral.
    expect(
      pocketStatus(
          id: const CategoryPocket('makan'), balance: 0, monthAllocation: 0),
      PocketStatus.aman,
    );
    expect(
      pocketStatus(
          id: const GoalPocket('g1'), balance: 0, monthAllocation: 500000),
      PocketStatus.aman,
    );
  });

  test('F7/D-17: setoran tujuan tidak memakan alokasi', () async {
    await allocations.setAllocation(
      policy: admin,
      monthKey: monthKey,
      categoryId: cat('Makan').id,
      amount: 1000000,
    );
    await spend(900000);

    final goalId = await allocations.createGoal(
      policy: admin,
      name: 'Dana Sekolah',
      targetAmount: 5000000,
      monthlyAllocation: 500000,
    );
    await repo.create(
      date: date,
      type: TransactionType.goalDeposit,
      amount: 500000,
      memberEmail: 'bapak@example.com',
      source: TransactionSource.manual,
      goalId: goalId,
    );

    final s = await statusOf('Makan');
    expect(s.spent, 900000, reason: 'hanya terpakai (out) yang dihitung');
    // Terpakai dan disisihkan tetap terpisah di rekap.
    final summary = await reports.summary(admin, date);
    expect(summary.terpakai, 900000);
    expect(summary.disisihkan, 500000);
  });

  test('F7: anggota tidak bisa mengelola kategori & budget', () async {
    await expectLater(
      budgets.createCategory(policy: anak, name: 'Hobi', type: 'out'),
      throwsA(isA<AllocationRuleViolation>()),
    );
    await expectLater(
      budgets.updateCategory(
        policy: anak,
        id: cat('Makan').id,
        name: 'Makan Baru',
      ),
      throwsA(isA<AllocationRuleViolation>()),
    );
    await expectLater(
      budgets.deactivateCategory(policy: anak, id: cat('Makan').id),
      throwsA(isA<AllocationRuleViolation>()),
    );
    await expectLater(
      allocations.setAllocation(
        policy: anak,
        monthKey: monthKey,
        categoryId: cat('Makan').id,
        amount: 1000000,
      ),
      throwsA(isA<AllocationRuleViolation>()),
    );
  });

  test('F7: anggota hanya melihat pemakaiannya sendiri', () async {
    await spend(200000, member: 'bapak@example.com');
    await spend(300000, member: 'anak@example.com');

    expect((await statusOf('Makan')).spent, 500000);
    expect((await statusOf('Makan', policy: anak)).spent, 300000);
  });

  test('F7: admin tambah/ubah/nonaktifkan kategori, perubahan masuk antrean',
      () async {
    final id = await budgets.createCategory(
      policy: admin,
      name: 'Hobi',
      type: TransactionType.outFlow,
    );
    expect((await statusOf('Hobi')).category.isActive, isTrue);

    await budgets.updateCategory(
      policy: admin,
      id: id,
      name: 'Hobi Keluarga',
    );
    expect((await statusOf('Hobi Keluarga')).category.id, id);

    await budgets.deactivateCategory(policy: admin, id: id);
    final all = await db.select(db.categories).get();
    expect(all.firstWhere((c) => c.id == id).isActive, isFalse);
    // Nonaktif tidak muncul lagi di daftar L8.
    expect(
      (await budgets.status(admin, monthKey)).any((s) => s.category.id == id),
      isFalse,
    );

    final queued = await db.pendingSyncBatch();
    expect(queued.map((q) => q.targetTable).toSet(), {'categories'});
    expect(
        queued.map((q) => q.action).toList(), ['create', 'update', 'delete']);
  });

  test(
      'F7: seed 200 transaksi tetap punya alokasi, setoran tidak masuk terpakai',
      () async {
    final fresh = AppDatabase.memory();
    addTearDown(fresh.close);
    await DevSeeder(fresh).seedTransactions();

    final list = await BudgetRepository(fresh, ReportService(fresh))
        .status(admin, ReportService.monthKey(DateTime.now()));
    expect(list.where((s) => s.hasAllocation), isNotEmpty);
    final rows = await fresh.select(fresh.transactions).get();
    expect(
        rows.where((t) => t.type == TransactionType.goalDeposit), isNotEmpty);
    // Baris batas (budget) tidak lagi dibuat.
    final budgetRows = await fresh.select(fresh.budgets).get();
    expect(budgetRows.where((b) => b.type == BudgetType.limit), isEmpty);
  });

  test('D-34: kategori masuk tidak punya alokasi', () async {
    final gaji = cat('Gaji');
    expect(gaji.type, TransactionType.inFlow);

    final status = (await budgets.status(admin, monthKey))
        .firstWhere((s) => s.category.id == gaji.id);
    expect(status.isExpense, isFalse);
    expect(status.hasAllocation, isFalse);
    expect(status.percentLabel, 'tanpa alokasi');
  });

  test('baris budget lama dibiarkan dan tidak mempengaruhi status', () async {
    await db.into(db.budgets).insert(
          BudgetsCompanion.insert(
            id: 'legacy',
            month: monthKey,
            categoryId: cat('Makan').id,
            type: const Value(BudgetType.limit),
            limitAmount: const Value(100000),
          ),
        );
    await spend(500000);
    final s = await statusOf('Makan');
    expect(s.hasAllocation, isFalse);
    expect(s.percentLabel, 'belum ada alokasi');
    expect((await db.select(db.budgets).get()).single.id, 'legacy');
  });
}
