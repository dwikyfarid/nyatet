import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/allocation_repository.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/domain/report_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late AllocationRepository repo;
  late Map<String, String> ids;

  final admin =
      AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
  final anak = AccessPolicy(email: 'anak@example.com', role: MemberRole.member);

  setUp(() async {
    db = AppDatabase.memory();
    await db.seedDefaultCategories();
    final cats = await db.select(db.categories).get();
    ids = {for (final c in cats) c.name: c.id};
    final tx = TransactionRepository(db);
    repo = AllocationRepository(
        db,
        ReportService(db),
        PocketRepository(db, FamilySettingsRepository(db)),
        FamilySettingsRepository(db));
    await tx.create(
      date: DateTime(2026, 11, 5, 12),
      type: TransactionType.inFlow,
      amount: 5000000,
      memberEmail: admin.email,
      source: TransactionSource.manual,
    );
  });

  tearDown(() => db.close());

  Future<void> put(String month, String cat, double v,
      {String type = BudgetType.allocation}) {
    return db.into(db.budgets).insert(
          BudgetsCompanion.insert(
            id: 'b-$month-$cat-$type',
            month: month,
            categoryId: ids[cat]!,
            type: Value(type),
            allocatedAmount:
                type == BudgetType.allocation ? Value(v) : const Value.absent(),
            limitAmount:
                type == BudgetType.limit ? Value(v) : const Value.absent(),
            updatedAt: Value(DateTime.utc(2026, 10, 1)),
          ),
        );
  }

  Future<Map<String, double>> amounts(String month) async => {
        for (final b in await repo.allocationsFor(month))
          b.categoryId: b.allocatedAmount,
      };

  test('menyalin alokasi, menimpa kategori yang sama, lainnya dibiarkan',
      () async {
    await put('2026-10', 'Makan', 1000000);
    await put('2026-10', 'Transport', 500000);
    await put('2026-11', 'Makan', 9);
    await put('2026-11', 'Sekolah', 700000);

    final r = await repo.copyAllocations(
      policy: admin,
      fromMonthKey: '2026-10',
      toMonthKey: '2026-11',
    );
    expect((r.copied, r.total, r.planned), (2, 2200000.0, false));
    final nov = await amounts('2026-11');
    expect(nov[ids['Makan']], 1000000);
    expect(nov[ids['Transport']], 500000);
    expect(nov[ids['Sekolah']], 700000);
    // Antre sync dibuat untuk tiap baris yang disalin.
    final queue = await db.select(db.syncQueue).get();
    expect(queue.where((q) => q.targetTable == 'budgets').length, 2);
  });

  test('kategori masuk tidak disalin; baris budget lama tidak membatasi',
      () async {
    await put('2026-10', 'Gaji', 400000);
    await put('2026-10', 'Makan', 1000000);
    await put('2026-10', 'Transport', 500000);
    await put('2026-11', 'Transport', 300000, type: BudgetType.limit);

    final r = await repo.copyAllocations(
      policy: admin,
      fromMonthKey: '2026-10',
      toMonthKey: '2026-11',
    );
    expect(r.copied, 2);
    final nov = await amounts('2026-11');
    expect(nov.keys.toSet(), {ids['Makan'], ids['Transport']});
    expect(nov[ids['Transport']], 500000);
  });

  test('total melebihi masuk: ditolak, tidak ada yang ditulis', () async {
    await put('2026-10', 'Makan', 4000000);
    await put('2026-10', 'Transport', 3000000);
    await put('2026-11', 'Sekolah', 100000);
    await expectLater(
      repo.copyAllocations(
        policy: admin,
        fromMonthKey: '2026-10',
        toMonthKey: '2026-11',
      ),
      throwsA(isA<AllocationRuleViolation>()),
    );
    expect(await amounts('2026-11'), {ids['Sekolah']: 100000});
  });

  test('aturan sama untuk setAllocation dan salin (masuk 5 jt)', () async {
    // Tepat sama dengan masuk boleh di kedua jalur.
    await repo.setAllocation(
      policy: admin,
      monthKey: '2026-11',
      categoryId: ids['Makan']!,
      amount: 5000000,
    );
    await expectLater(
      repo.setAllocation(
        policy: admin,
        monthKey: '2026-11',
        categoryId: ids['Transport']!,
        amount: 1,
      ),
      throwsA(isA<AllocationRuleViolation>()),
    );
    await put('2026-10', 'Makan', 5000000);
    final r = await repo.copyAllocations(
      policy: admin,
      fromMonthKey: '2026-10',
      toMonthKey: '2026-11',
    );
    expect((r.total, r.planned), (5000000.0, false));
  });

  test('masuk bulan itu 0: boleh disalin dan disimpan sebagai rencana',
      () async {
    await put('2026-09', 'Makan', 4000000);
    await put('2026-09', 'Transport', 3000000);
    final r = await repo.copyAllocations(
      policy: admin,
      fromMonthKey: '2026-09',
      toMonthKey: '2026-12',
    );
    expect((r.copied, r.total, r.planned), (2, 7000000.0, true));
    final s = await repo.setAllocation(
      policy: admin,
      monthKey: '2026-12',
      categoryId: ids['Sekolah']!,
      amount: 9000000,
    );
    expect(s.planned, isTrue);
  });

  test('anggota ditolak; bulan sama ditolak; bulan asal kosong = 0', () async {
    expect(
      () => repo.copyAllocations(
          policy: anak, fromMonthKey: '2026-10', toMonthKey: '2026-11'),
      throwsA(isA<AllocationRuleViolation>()),
    );
    expect(
      () => repo.copyAllocations(
          policy: admin, fromMonthKey: '2026-11', toMonthKey: '2026-11'),
      throwsA(isA<AllocationRuleViolation>()),
    );
    final r = await repo.copyAllocations(
      policy: admin,
      fromMonthKey: '2026-09',
      toMonthKey: '2026-11',
    );
    expect(r.copied, 0);
  });

  test('review akhir: masuk turun di bawah total → menurunkan tetap boleh',
      () async {
    await repo.setAllocation(
      policy: admin,
      monthKey: '2026-11',
      categoryId: ids['Makan']!,
      amount: 3000000,
    );
    await repo.setAllocation(
      policy: admin,
      monthKey: '2026-11',
      categoryId: ids['Transport']!,
      amount: 2000000,
    );
    // Pemasukan dikoreksi turun: 5 jt → 1 jt (total alokasi 5 jt > masuk).
    final income = (await db.select(db.transactions).get())
        .firstWhere((t) => t.type == TransactionType.inFlow);
    await (db.update(db.transactions)..where((t) => t.id.equals(income.id)))
        .write(const TransactionsCompanion(amount: Value(1000000)));

    // Menurunkan satu kategori (masih di atas masuk) dan sampai 0: boleh.
    await repo.setAllocation(
      policy: admin,
      monthKey: '2026-11',
      categoryId: ids['Makan']!,
      amount: 1500000,
    );
    await repo.setAllocation(
      policy: admin,
      monthKey: '2026-11',
      categoryId: ids['Makan']!,
      amount: 0,
    );
    expect(await amounts('2026-11'),
        {ids['Makan']: 0.0, ids['Transport']: 2000000.0});

    // Menaikkan tetap ditolak selama total > masuk.
    await expectLater(
      repo.setAllocation(
        policy: admin,
        monthKey: '2026-11',
        categoryId: ids['Makan']!,
        amount: 1,
      ),
      throwsA(isA<AllocationRuleViolation>()),
    );
    // Menurunkan Transport sampai muat, lalu menaikkan lagi dalam batas boleh.
    await repo.setAllocation(
      policy: admin,
      monthKey: '2026-11',
      categoryId: ids['Transport']!,
      amount: 500000,
    );
    await repo.setAllocation(
      policy: admin,
      monthKey: '2026-11',
      categoryId: ids['Makan']!,
      amount: 500000,
    );
    expect(await amounts('2026-11'),
        {ids['Makan']: 500000.0, ids['Transport']: 500000.0});
  });
}
