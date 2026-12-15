// ignore_for_file: prefer_single_quotes
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/database/mappers.dart';
import 'package:sqlite3/sqlite3.dart' as raw;

/// D-32/D-36: jalur upgrade tidak boleh crash dan tidak boleh kehilangan data.
/// Basis data lama dibuat dengan DDL v2/v3 apa adanya, lalu dibuka memakai
/// [AppDatabase] sehingga `onUpgrade` benar-benar dijalankan.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nyatet_migration');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  void createOldSchema(
    String path, {
    required int version,
  }) {
    final db = raw.sqlite3.open(path);
    // v2: belum ada id/updated_at. v3 (dibuat baru oleh createAll) sudah
    // punya semua kolom penanda delta, tapi goals masih menyimpan created_at.
    final memberIdColumn = version < 3 ? '' : 'id TEXT NULL,';
    final memberUpdatedAt = version < 3 ? '' : 'updated_at INTEGER NOT NULL,';
    final categoryUpdatedAt = version < 3 ? '' : 'updated_at INTEGER NOT NULL,';
    final budgetUpdatedAt = version < 3 ? '' : 'updated_at INTEGER NOT NULL,';
    final parserExtra = version < 3
        ? ''
        : "app_name TEXT NOT NULL DEFAULT '', "
            "is_active INTEGER NOT NULL DEFAULT 0, "
            'updated_at INTEGER NOT NULL,';
    db.execute('''
      CREATE TABLE transactions (
        id TEXT NOT NULL, date INTEGER NOT NULL, type TEXT NOT NULL,
        amount REAL NOT NULL, category_id TEXT NULL,
        account TEXT NOT NULL DEFAULT '', merchant TEXT NULL, note TEXT NULL,
        member_email TEXT NOT NULL, source TEXT NOT NULL, goal_id TEXT NULL,
        receipt_url TEXT NULL, raw_text TEXT NULL,
        created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
      CREATE TABLE members (
        $memberIdColumn email TEXT NOT NULL, name TEXT NOT NULL,
        role TEXT NOT NULL, status TEXT NOT NULL, joined_at INTEGER NOT NULL,
        $memberUpdatedAt
        PRIMARY KEY (email)
      );
      CREATE TABLE categories (
        id TEXT NOT NULL, name TEXT NOT NULL, type TEXT NOT NULL,
        icon TEXT NOT NULL DEFAULT '', is_active INTEGER NOT NULL DEFAULT 1,
        $categoryUpdatedAt
        PRIMARY KEY (id)
      );
      CREATE TABLE budgets (
        id TEXT NOT NULL, month TEXT NOT NULL, category_id TEXT NOT NULL,
        type TEXT NOT NULL DEFAULT 'limit',
        limit_amount REAL NOT NULL DEFAULT 0,
        allocated_amount REAL NOT NULL DEFAULT 0,
        $budgetUpdatedAt
        PRIMARY KEY (id)
      );
      CREATE TABLE config_parsers (
        id TEXT NOT NULL, package_name TEXT NOT NULL,
        bank_group TEXT NOT NULL DEFAULT '', pattern TEXT NOT NULL,
        field_map TEXT NOT NULL, version INTEGER NOT NULL DEFAULT 1,
        $parserExtra
        PRIMARY KEY (id)
      );
    ''');
    if (version < 3) {
      db.execute('''
        CREATE TABLE goals (
          id TEXT NOT NULL, name TEXT NOT NULL, target_amount REAL NOT NULL,
          target_date INTEGER NULL, monthly_allocation REAL NOT NULL,
          category_id TEXT NULL, created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0,
          PRIMARY KEY (id)
        );
      ''');
    } else {
      db.execute('''
        CREATE TABLE goals (
          id TEXT NOT NULL, name TEXT NOT NULL, target_amount REAL NOT NULL,
          due_date INTEGER NULL, monthly_allocation REAL NOT NULL,
          status TEXT NOT NULL DEFAULT 'active', created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0,
          PRIMARY KEY (id)
        );
      ''');
    }

    final memberCols = version < 3
        ? '(email, name, role, status, joined_at)'
        : '(email, name, role, status, joined_at, updated_at)';
    db.execute(
      version < 3
          ? 'INSERT INTO members $memberCols '
              "VALUES ('ibu@example.com','Ibu','member','active',1700000000)"
          : 'INSERT INTO members $memberCols '
              "VALUES ('ibu@example.com','Ibu','member','active',1700000000,1700000000)",
    );

    final catCols =
        version < 3 ? '(id, name, type)' : '(id, name, type, updated_at)';
    final catVals = version < 3
        ? "('cat_makan','Makan','out')"
        : "('cat_makan','Makan','out',1700000000)";
    db.execute('INSERT INTO categories $catCols VALUES $catVals');
    final budgetCols = version < 3
        ? '(id, month, category_id, type, limit_amount)'
        : '(id, month, category_id, type, limit_amount, updated_at)';
    db.execute(
      version < 3
          ? 'INSERT INTO budgets $budgetCols '
              "VALUES ('b1','2026-11','cat_makan','limit',500000)"
          : 'INSERT INTO budgets $budgetCols '
              "VALUES ('b1','2026-11','cat_makan','limit',500000,1700000000)",
    );
    db.execute(
      version < 3
          ? 'INSERT INTO budgets '
              '(id, month, category_id, type, allocated_amount) '
              "VALUES ('b2','2026-11','cat_makan','allocation',300000)"
          : 'INSERT INTO budgets '
              '(id, month, category_id, type, allocated_amount, updated_at) '
              "VALUES ('b2','2026-11','cat_makan','allocation',300000,1700000000)",
    );
    final due = version < 3
        ? "INSERT INTO goals (id,name,target_amount,target_date,monthly_allocation,category_id,created_at,updated_at,is_deleted) "
            "VALUES ('g1','Dana Sekolah',10000000,1798761600,1500000,'cat_makan',1700000000,1700000000,0)"
        : "INSERT INTO goals (id,name,target_amount,due_date,monthly_allocation,status,created_at,updated_at,is_deleted) "
            "VALUES ('g1','Dana Sekolah',10000000,1798761600,1500000,'active',1700000000,1700000000,0)";
    db.execute(due);
    db.execute('PRAGMA user_version = $version');
    db.close();
  }

  Future<void> expectMigrated(String path, {required int fromVersion}) async {
    final db = AppDatabase(NativeDatabase(File(path)));
    addTearDown(db.close);

    final goals = await db.select(db.goals).get();
    expect(goals, hasLength(1), reason: 'data tujuan tidak boleh hilang');
    expect(goals.single.name, 'Dana Sekolah');
    expect(goals.single.targetAmount, 10000000);
    expect(goals.single.dueDate, isNotNull);
    expect(goals.single.status, 'active');

    final columns = await db
        .customSelect('PRAGMA table_info(goals)')
        .get()
        .then((rows) => rows.map((r) => r.read<String>('name')).toSet());
    expect(columns, isNot(contains('created_at')));
    expect(columns, isNot(contains('category_id')));
    expect(columns, contains('due_date'));

    final budgets = await db.select(db.budgets).get();
    expect(
      budgets.map((b) => b.type).toSet(),
      {BudgetType.limit, BudgetType.allocation},
      reason: 'enum lama limit/allocation harus jadi budget/alokasi',
    );

    final parserColumns = await db
        .customSelect('PRAGMA table_info(config_parsers)')
        .get()
        .then((rows) => rows.map((r) => r.read<String>('name')).toSet());
    expect(parserColumns, containsAll(['app_name', 'is_active', 'updated_at']));

    // Anggota lama ikut selamat, dan kolom updated_at hasil migrasi terisi.
    final members = await db.select(db.members).get();
    expect(members.single.email, 'ibu@example.com');
    expect(members.single.updatedAt, isNotNull);

    // D-32: kolom updated_at lama tidak boleh NULL setelah migrasi — NULL di
    // sini membuat mapping drift crash dan itulah bug upgrade yang dilaporkan.
    for (final table in [
      'members',
      'categories',
      'budgets',
      'config_parsers'
    ]) {
      final nulls = await db
          .customSelect(
            'SELECT COUNT(*) AS c FROM $table WHERE updated_at IS NULL',
          )
          .getSingle();
      expect(
        nulls.read<int>('c'),
        0,
        reason: '$table.updated_at harus terisi setelah migrasi',
      );
    }

    // Nilainya wajar (bukan 0 / epoch), karena backfill memakai waktu migrasi.
    final stamp = await db
        .customSelect(
          "SELECT CAST(strftime('%s','now') AS INTEGER) - updated_at AS age "
          'FROM categories LIMIT 1',
        )
        .getSingle();
    final ageSeconds = stamp.read<int>('age');
    expect(ageSeconds, greaterThanOrEqualTo(0));
    if (fromVersion < 3) {
      // Hanya baris yang tadinya NULL (jalur v2) yang di-backfill dengan
      // waktu migrasi; baris v3 sudah punya nilai sendiri.
      expect(ageSeconds, lessThan(3600), reason: 'backfill = waktu migrasi');
    }

    // Tabel baru tetap bisa dipakai setelah migrasi.
    await db.into(db.goals).insert(
          GoalsCompanion.insert(
            id: 'g2',
            name: 'Baru',
            targetAmount: 1000,
            monthlyAllocation: 100,
            updatedAt: DateTime.now(),
          ),
        );
  }

  test('upgrade v2 → v4 tidak crash dan data tujuan/budget terjaga', () async {
    final file = File('${dir.path}/v2.sqlite');
    createOldSchema(file.path, version: 2);
    await expectMigrated(file.path, fromVersion: 2);
  });

  test('upgrade v3 → v4 membuang created_at tanpa kehilangan data', () async {
    final file = File('${dir.path}/v3.sqlite');
    createOldSchema(file.path, version: 3);
    await expectMigrated(file.path, fromVersion: 3);
  });

  test('D-36: mapper goal stabil dan tidak punya created_at', () {
    final goal = Goal(
      id: 'g1',
      name: 'Dana Sekolah',
      targetAmount: 10000000,
      dueDate: DateTime(2027, 6, 30),
      monthlyAllocation: 1500000,
      rhythm: 'monthly',
      rhythmAmount: 0,
      status: 'active',
      updatedAt: DateTime.utc(2026, 11, 26, 8),
      isDeleted: false,
    );

    final first = goalToMap(goal);
    final second = goalToMap(goal);
    expect(first, second, reason: 'mapper tidak boleh menghasilkan nilai baru');
    expect(first.containsKey('created_at'), isFalse);

    final back = goalFromMap(first);
    expect(back.updatedAt.value, goal.updatedAt);
    expect(back.dueDate.value, DateTime(2027, 6, 30));
    expect(first['rhythm'], 'monthly');
    expect(back.rhythm.value, 'monthly');
    // Baris dari server lama tanpa kolom ritme → bulanan, nominal 0.
    final legacy = goalFromMap(Map.of(first)
      ..remove('rhythm')
      ..remove('rhythm_amount'));
    expect(legacy.rhythm.value, 'monthly');
    expect(legacy.rhythmAmount.value, 0);
    final weekly =
        goalFromMap({...first, 'rhythm': 'weekly', 'rhythm_amount': 100000});
    expect(weekly.rhythm.value, 'weekly');
    expect(weekly.rhythmAmount.value, 100000);
  });

  test('migration v8 → v9 menambah dompet pribadi tanpa menghapus data',
      () async {
    final file = File('${dir.path}/v8.sqlite');
    final db = raw.sqlite3.open(file.path);
    db.execute('''
      CREATE TABLE transactions (
        id TEXT NOT NULL, date INTEGER NOT NULL, type TEXT NOT NULL,
        amount REAL NOT NULL, category_id TEXT NULL,
        account TEXT NOT NULL DEFAULT '', merchant TEXT NULL, note TEXT NULL,
        member_email TEXT NOT NULL, source TEXT NOT NULL, goal_id TEXT NULL,
        receipt_url TEXT NULL, raw_text TEXT NULL, ref_no TEXT NULL,
        txn_no TEXT NULL, delete_reason TEXT NULL, delete_note TEXT NULL,
        created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
      CREATE TABLE budgets (
        id TEXT NOT NULL, month TEXT NOT NULL, category_id TEXT NOT NULL,
        type TEXT NOT NULL DEFAULT 'budget',
        limit_amount REAL NOT NULL DEFAULT 0,
        allocated_amount REAL NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
      CREATE TABLE pocket_moves (
        id TEXT NOT NULL, date INTEGER NOT NULL,
        amount REAL NOT NULL CHECK (amount > 0),
        from_pocket TEXT NOT NULL, to_pocket TEXT NOT NULL,
        member_email TEXT NOT NULL, note TEXT NULL,
        created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
    ''');
    db.execute(
      "INSERT INTO transactions (id,date,type,amount,member_email,source,created_at,updated_at) "
      "VALUES ('t1',1765000000,'out',1000,'bapak@example.com','manual',1765000000,1765000000)",
    );
    db.execute(
      "INSERT INTO pocket_moves (id,date,amount,from_pocket,to_pocket,member_email,created_at,updated_at) "
      "VALUES ('m1',1765000000,500,'unallocated','cat:x','bapak@example.com',1765000000,1765000000)",
    );
    db.execute('PRAGMA user_version = 8');
    db.close();

    final app = AppDatabase(NativeDatabase(File(file.path)));
    addTearDown(app.close);
    expect(
        (await app.select(app.transactions).get()).single.isPrivate, isFalse);
    expect((await app.select(app.pocketMoves).get()).single.isPrivate, isFalse);
    expect(await app.select(app.privateSettings).get(), isEmpty);
  });

  test('migration v7 → v8 menambah ritme ke goals tanpa menghapus impian',
      () async {
    final file = File('${dir.path}/v7.sqlite');
    final db = raw.sqlite3.open(file.path);
    db.execute('''
      CREATE TABLE goals (
        id TEXT NOT NULL, name TEXT NOT NULL, target_amount REAL NOT NULL,
        due_date INTEGER NULL, monthly_allocation REAL NOT NULL,
        status TEXT NOT NULL DEFAULT 'active',
        updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
      CREATE TABLE budgets (
        id TEXT NOT NULL, month TEXT NOT NULL, category_id TEXT NOT NULL,
        type TEXT NOT NULL DEFAULT 'budget',
        limit_amount REAL NOT NULL DEFAULT 0,
        allocated_amount REAL NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
    ''');
    db.execute(
      "INSERT INTO goals (id,name,target_amount,monthly_allocation,updated_at) "
      "VALUES ('g1','Motor',20000000,1000000,1765000000)",
    );
    db.execute('PRAGMA user_version = 7');
    db.close();

    final app = AppDatabase(NativeDatabase(File(file.path)));
    addTearDown(app.close);
    final g = (await app.select(app.goals).get()).single;
    expect(g.name, 'Motor');
    expect(g.rhythm, 'monthly');
    expect(g.rhythmAmount, 0);
  });

  test('F14: upgrade v4 → v5 menambah ref_no tanpa menghapus transaksi',
      () async {
    final file = File('${dir.path}/v4.sqlite');
    final db = raw.sqlite3.open(file.path);
    // Skema transaksi v4 (tanpa ref_no), seperti database pengguna lama.
    db.execute('''
      CREATE TABLE transactions (
        id TEXT NOT NULL, date INTEGER NOT NULL, type TEXT NOT NULL,
        amount REAL NOT NULL, category_id TEXT NULL,
        account TEXT NOT NULL DEFAULT '', merchant TEXT NULL, note TEXT NULL,
        member_email TEXT NOT NULL, source TEXT NOT NULL, goal_id TEXT NULL,
        receipt_url TEXT NULL, raw_text TEXT NULL,
        created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
      CREATE TABLE budgets (
        id TEXT NOT NULL, month TEXT NOT NULL, category_id TEXT NOT NULL,
        type TEXT NOT NULL DEFAULT 'budget',
        limit_amount REAL NOT NULL DEFAULT 0,
        allocated_amount REAL NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      )
    ''');
    db.execute(
      "INSERT INTO transactions (id,date,type,amount,member_email,source,created_at,updated_at) "
      "VALUES ('t-lama',1763942400,'out',45800,'bapak@example.com','manual',1763942400,1763942400)",
    );
    db.execute('PRAGMA user_version = 4');
    db.close();

    final app = AppDatabase(NativeDatabase(File(file.path)));
    addTearDown(app.close);

    final rows = await app.select(app.transactions).get();
    expect(rows, hasLength(1), reason: 'baris lama tidak boleh hilang');
    expect(rows.single.id, 't-lama');
    expect(rows.single.amount, 45800);
    expect(
      rows.single.refNo,
      isNull,
      reason: 'baris lama harus NULL, bukan string kosong/penanda',
    );

    final columns = await app
        .customSelect('PRAGMA table_info(transactions)')
        .get()
        .then((r) => r.map((x) => x.read<String>('name')).toSet());
    expect(columns, contains('ref_no'));
  });

  test('F18: upgrade v5 → v6 mengisi nomor transaksi untuk baris lama',
      () async {
    final file = File('${dir.path}/v5.sqlite');
    final db = raw.sqlite3.open(file.path);
    db.execute('''
      CREATE TABLE transactions (
        id TEXT NOT NULL, date INTEGER NOT NULL, type TEXT NOT NULL,
        amount REAL NOT NULL, category_id TEXT NULL,
        account TEXT NOT NULL DEFAULT '', merchant TEXT NULL, note TEXT NULL,
        member_email TEXT NOT NULL, source TEXT NOT NULL, goal_id TEXT NULL,
        receipt_url TEXT NULL, raw_text TEXT NULL, ref_no TEXT NULL,
        created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
      CREATE TABLE budgets (
        id TEXT NOT NULL, month TEXT NOT NULL, category_id TEXT NOT NULL,
        type TEXT NOT NULL DEFAULT 'budget',
        limit_amount REAL NOT NULL DEFAULT 0,
        allocated_amount REAL NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
    ''');
    // Dua transaksi di hari yang sama, satu di hari berikutnya.
    final day1 = DateTime.utc(2026, 11, 27, 1).millisecondsSinceEpoch ~/ 1000;
    final day1b = DateTime.utc(2026, 11, 27, 2).millisecondsSinceEpoch ~/ 1000;
    final day2 = DateTime.utc(2026, 11, 28, 1).millisecondsSinceEpoch ~/ 1000;
    db.execute(
      "INSERT INTO transactions (id,date,type,amount,member_email,source,ref_no,created_at,updated_at) "
      "VALUES ('t-b',$day1b,'out',2000,'bapak@example.com','manual',NULL,$day1b,$day1b)",
    );
    db.execute(
      "INSERT INTO transactions (id,date,type,amount,member_email,source,ref_no,created_at,updated_at) "
      "VALUES ('t-a',$day1,'out',1000,'bapak@example.com','manual','BANK-1',$day1,$day1)",
    );
    db.execute(
      "INSERT INTO transactions (id,date,type,amount,member_email,source,ref_no,created_at,updated_at) "
      "VALUES ('t-c',$day2,'out',3000,'bapak@example.com','manual',NULL,$day2,$day2)",
    );
    db.execute('PRAGMA user_version = 5');
    db.close();

    final app = AppDatabase(NativeDatabase(File(file.path)));
    addTearDown(app.close);

    final rows = await app.select(app.transactions).get();
    expect(rows, hasLength(3), reason: 'baris lama tidak boleh hilang');
    final byId = {for (final t in rows) t.id: t};
    // Urut tanggal lalu id: t-a=001, t-b=002, t-c=001 hari berikutnya.
    expect(byId['t-a']!.txnNo, 'NYT-261127-001');
    expect(byId['t-b']!.txnNo, 'NYT-261127-002');
    expect(byId['t-c']!.txnNo, 'NYT-261128-001');
    // Nomor referensi bank tidak pernah ditimpa.
    expect(byId['t-a']!.refNo, 'BANK-1');
    expect(byId['t-b']!.refNo, isNull);
    // Unik.
    expect(rows.map((t) => t.txnNo).toSet(), hasLength(3));
  });

  test('migration v6 → v7 adds pocket_moves, family_settings, delete columns',
      () async {
    final file = File('${dir.path}/v6.sqlite');
    final db = raw.sqlite3.open(file.path);
    db.execute('''
      CREATE TABLE transactions (
        id TEXT NOT NULL, date INTEGER NOT NULL, type TEXT NOT NULL,
        amount REAL NOT NULL, category_id TEXT NULL,
        account TEXT NOT NULL DEFAULT '', merchant TEXT NULL, note TEXT NULL,
        member_email TEXT NOT NULL, source TEXT NOT NULL, goal_id TEXT NULL,
        receipt_url TEXT NULL, raw_text TEXT NULL, ref_no TEXT NULL,
        txn_no TEXT NULL,
        created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
      CREATE TABLE budgets (
        id TEXT NOT NULL, month TEXT NOT NULL, category_id TEXT NOT NULL,
        type TEXT NOT NULL DEFAULT 'budget',
        limit_amount REAL NOT NULL DEFAULT 0,
        allocated_amount REAL NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id)
      );
    ''');
    db.execute(
      "INSERT INTO transactions (id,date,type,amount,member_email,source,txn_no,created_at,updated_at) "
      "VALUES ('t-lama',1763942400,'out',45800,'bapak@example.com','manual','NYT-251124-001',1763942400,1763942400)",
    );
    db.execute('PRAGMA user_version = 6');
    db.close();

    final app = AppDatabase(NativeDatabase(File(file.path)));
    addTearDown(app.close);

    final rows = await app.select(app.transactions).get();
    expect(rows, hasLength(1), reason: 'baris lama tidak boleh hilang');
    expect(rows.single.deleteReason, isNull);
    expect(rows.single.deleteNote, isNull);

    expect(await app.select(app.pocketMoves).get(), isEmpty);
    expect(await app.select(app.familySettings).get(), isEmpty);

    final now = DateTime.utc(2026, 12, 7);
    await app.into(app.pocketMoves).insert(PocketMovesCompanion.insert(
          id: 'm1',
          date: now,
          amount: 5000,
          fromPocket: 'free',
          toPocket: 'cat:makan',
          memberEmail: 'bapak@example.com',
          createdAt: now,
          updatedAt: now,
        ));
    await app.into(app.familySettings).insert(FamilySettingsCompanion.insert(
          key: 'k',
          value: 'v',
          updatedAt: now,
        ));
    for (final bad in [0.0, -1.0]) {
      await expectLater(
        app.into(app.pocketMoves).insert(PocketMovesCompanion.insert(
              id: 'bad$bad',
              date: now,
              amount: bad,
              fromPocket: 'free',
              toPocket: 'cat:makan',
              memberEmail: 'bapak@example.com',
              createdAt: now,
              updatedAt: now,
            )),
        throwsA(anything),
        reason: 'CHECK (amount > 0) harus berlaku pada DB hasil upgrade',
      );
    }
    final move = (await app.select(app.pocketMoves).get()).single;
    expect(move.isDeleted, isFalse);
    expect(move.note, isNull);
    final back = pocketMoveFromMap(pocketMoveToMap(move));
    expect(back.amount.value, 5000);
    expect(back.fromPocket.value, 'free');
    final setting = (await app.select(app.familySettings).get()).single;
    expect(familySettingFromMap(familySettingToMap(setting)).value.value, 'v');
  });

  test('v7: DB baru menolak pocket_moves amount <= 0', () async {
    final app = AppDatabase.memory();
    addTearDown(app.close);
    final now = DateTime.utc(2026, 12, 7);
    for (final bad in [0.0, -1.0]) {
      await expectLater(
        app.into(app.pocketMoves).insert(PocketMovesCompanion.insert(
              id: 'bad$bad',
              date: now,
              amount: bad,
              fromPocket: 'free',
              toPocket: 'cat:makan',
              memberEmail: 'bapak@example.com',
              createdAt: now,
              updatedAt: now,
            )),
        throwsA(anything),
      );
    }
  });

  test('v7: mapper transaksi membawa delete_reason dan delete_note', () {
    final now = DateTime.utc(2026, 12, 7);
    final t = Transaction(
      id: 'x',
      date: now,
      type: 'out',
      amount: 1,
      account: '',
      memberEmail: 'a@b.c',
      source: 'manual',
      createdAt: now,
      updatedAt: now,
      isDeleted: true,
      deleteReason: 'other',
      deleteNote: 'salah',
      isPrivate: false,
    );
    final m = transactionToMap(t);
    expect(m['delete_reason'], 'other');
    expect(m['delete_note'], 'salah');
    final back = transactionFromMap(m);
    expect(back.deleteReason.value, 'other');
    expect(back.deleteNote.value, 'salah');
  });
}
