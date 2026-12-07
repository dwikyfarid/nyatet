import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/ui/providers.dart';

/// Baris yang bertanggal hari setup: yang dibuat sebelum setup sudah ada di
/// saldo pembuka, jadi tidak boleh dihitung lagi di rumus kantong, riwayat
/// kantong, maupun sheet Total kas.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ProviderContainer container;
  final setup = DateTime(2026, 12, 5, 10).toUtc();

  Future<void> income(String id, double amount, DateTime createdAt) =>
      db.into(db.transactions).insert(TransactionsCompanion.insert(
            id: id,
            date: DateTime(2026, 12, 5),
            type: TransactionType.inFlow,
            amount: amount,
            memberEmail: 'bapak@example.com',
            source: 'manual',
            createdAt: createdAt,
            updatedAt: createdAt,
          ));

  setUp(() async {
    db = AppDatabase.memory();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    await FamilySettingsRepository(db).save(openingBalance: 0, cutover: setup);
    await income('before', 1000, setup.subtract(const Duration(hours: 1)));
    await income('after', 20, setup.add(const Duration(seconds: 30)));
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('same-day income before setup is excluded, after setup included',
      () async {
    final b = await container.read(pocketBalancesProvider.future);
    expect(b.totalKas, 20);
    expect(b.unallocated, 20);

    final kas = await container.read(totalKasActivityProvider.future);
    expect(kas.count, 1);
    expect(kas.top.single.id, 'after');

    final rows = await container
        .read(pocketActivityProvider(const Unallocated()).future);
    expect(rows.map((r) => r.txn?.id), ['after']);
  });
}
