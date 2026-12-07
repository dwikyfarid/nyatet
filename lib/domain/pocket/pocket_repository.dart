import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../data/database/app_database.dart';
import '../../data/database/mappers.dart';
import '../../data/sync/sync_transport.dart';
import '../access_policy.dart';
import '../allocation_repository.dart';
import '../report_service.dart';
import '../transaction_service.dart';
import 'family_settings_repository.dart';
import 'pocket_id.dart';
import 'pocket_ledger.dart';

/// Pemindahan uang antar kantong, isian "Bagi", penutupan kantong, dan awal
/// pemakaian kantong (cutover). Semua tulis atomik + antrean sync + audit.
class PocketRepository {
  /// Membuat repository di atas [db] dan [settings].
  PocketRepository(this._db, this._settings);

  final AppDatabase _db;
  final FamilySettingsRepository _settings;

  static const double _epsilon = 0.005;

  /// Pembuat baris move yang dihasilkan sistem (cutover, tutup kantong);
  /// tidak dihitung sebagai "sudah dibagi bulan ini" oleh [suggestedSplit].
  static const String systemActor = 'sistem';

  /// Saldo kas dan kantong keluarga; semua nol bila cutover belum diset.
  ///
  /// Saldo kantong adalah angka keluarga, jadi [policy] tidak menyaring baris.
  Future<PocketBalances> balances(AccessPolicy policy) => _compute();

  Future<PocketBalances> _compute() async {
    final cutover = await _settings.cutover();
    if (cutover == null) {
      return const PocketBalances(totalKas: 0, unallocated: 0, byPocket: {});
    }
    final txns = await _db.select(_db.transactions).get();
    final moves = await _db.select(_db.pocketMoves).get();
    return computePockets(
      txns: txns,
      moves: moves,
      openingBalance: await _settings.openingBalance(),
      cutover: cutover,
    );
  }

  /// Pindahkan [amount] dari [from] ke [to]. Hanya admin.
  Future<void> move({
    required AccessPolicy policy,
    required PocketId from,
    required PocketId to,
    required double amount,
    String? note,
  }) async {
    _requireAdmin(policy);
    await _db.transaction(() async {
      await _checkedMove(policy.email, from, to, amount, note);
    });
  }

  /// Bagi dari Belum dibagi ke banyak kantong dalam satu transaksi DB.
  Future<void> moveMany(
    AccessPolicy policy,
    Map<PocketId, double> toPockets,
  ) =>
      moveManyFrom(policy, const Unallocated(), toPockets);

  /// Pindahkan dari [from] ke banyak kantong dalam satu transaksi DB; satu
  /// target gagal membatalkan semuanya.
  Future<void> moveManyFrom(
    AccessPolicy policy,
    PocketId from,
    Map<PocketId, double> toPockets,
  ) async {
    _requireAdmin(policy);
    await _db.transaction(() async {
      for (final e in toPockets.entries) {
        await _checkedMove(policy.email, from, e.key, e.value, null);
      }
    });
  }

  /// Usulan isian Bagi untuk [month]: alokasi kategori / setoran bulanan
  /// tujuan, dikurangi yang sudah dipindah ke kantong itu bulan tsb (min 0),
  /// lalu dipotong proporsional bila melebihi Belum dibagi.
  Future<Map<PocketId, double>> suggestedSplit(DateTime month) async {
    final key = ReportService.monthKey(month);
    final targets = <PocketId, double>{};

    final categories = await (_db.select(_db.categories)
          ..where(
            (c) =>
                c.type.equals(TransactionType.outFlow) &
                c.isActive.equals(true),
          ))
        .get();
    for (final c in categories) {
      targets[CategoryPocket(c.id)] = await allocationFor(c.id, month);
    }
    final goals = await (_db.select(_db.goals)
          ..where((g) => g.isDeleted.equals(false) & g.status.equals('active')))
        .get();
    for (final g in goals) {
      targets[GoalPocket(g.id)] = g.monthlyAllocation;
    }

    final moves = await (_db.select(_db.pocketMoves)
          ..where((m) => m.isDeleted.equals(false)))
        .get();
    final movedIn = <String, double>{};
    for (final m in moves) {
      if (ReportService.monthKey(m.date) != key) continue;
      if (m.memberEmail == systemActor) continue;
      movedIn[m.toPocket] = (movedIn[m.toPocket] ?? 0) + m.amount;
    }

    final result = <PocketId, double>{};
    targets.forEach((id, target) {
      final remaining = target - (movedIn[id.encode()] ?? 0);
      if (remaining > 0) result[id] = remaining;
    });

    final total = result.values.fold<double>(0, (a, b) => a + b);
    final free = (await _compute()).unallocated;
    if (total > 0 && total > free) {
      final factor = free <= 0 ? 0.0 : free / total;
      return {
        for (final e in result.entries)
          if (e.value * factor > 0) e.key: e.value * factor,
      };
    }
    return result;
  }

  /// Alokasi terbaru kategori sampai [month] (terbawa dari bulan lalu).
  Future<double> allocationFor(String categoryId, DateTime month) async {
    final key = ReportService.monthKey(month);
    final row = await (_db.select(_db.budgets)
          ..where(
            (b) =>
                b.categoryId.equals(categoryId) &
                b.type.equals(BudgetType.allocation) &
                b.month.isSmallerOrEqualValue(key),
          )
          ..orderBy([(b) => OrderingTerm.desc(b.month)])
          ..limit(1))
        .getSingleOrNull();
    return row?.allocatedAmount ?? 0;
  }

  /// Kembalikan saldo [pocket] ke Belum dibagi (saldo minus: arah balik).
  Future<void> closePocket(AccessPolicy policy, PocketId pocket) async {
    _requireAdmin(policy);
    if (pocket is Unallocated) return;
    await _db.transaction(() async {
      final balance = (await _compute()).byPocket[pocket] ?? 0;
      if (balance.abs() < _epsilon) return;
      if (balance > 0) {
        await _insertMove(
          policy.email,
          pocket,
          const Unallocated(),
          balance,
          'Tutup kantong',
          DateTime.now(),
          system: true,
        );
      } else {
        await _insertMove(
          policy.email,
          const Unallocated(),
          pocket,
          -balance,
          'Tutup kantong',
          DateTime.now(),
          system: true,
        );
      }
    });
  }

  /// Mulai kantong pada [at] dengan saldo [openingBalance] yang diketik admin.
  ///
  /// Setoran tujuan lama dibawa sebagai move Belum dibagi -> tujuan dan
  /// ditambahkan ke saldo pembuka, sehingga Belum dibagi = [openingBalance].
  Future<void> startCutover({
    required double openingBalance,
    required DateTime at,
  }) async {
    at = DateTime(at.year, at.month, at.day);
    await _db.transaction(() async {
      if (await _settings.cutover() != null) {
        throw StateError('Cutover sudah dilakukan');
      }
      final goals = await (_db.select(_db.goals)
            ..where(
              (g) => g.isDeleted.equals(false) & g.status.equals('active'),
            ))
          .get();
      var carried = 0.0;
      final moves = <(String, double)>[];
      for (final g in goals) {
        final rows = await (_db.select(_db.transactions)
              ..where(
                (t) =>
                    t.goalId.equals(g.id) &
                    t.isDeleted.equals(false) &
                    (t.type.equals(TransactionType.goalDeposit) |
                        t.type.equals(TransactionType.goalWithdrawal)),
              ))
            .get();
        var net = 0.0;
        for (final t in rows) {
          net += t.type == TransactionType.goalDeposit ? t.amount : -t.amount;
        }
        if (net > 0) {
          moves.add((g.id, net));
          carried += net;
        }
      }
      await _settings.save(
        openingBalance: openingBalance + carried,
        cutover: at,
      );
      for (final (goalId, net) in moves) {
        await _insertMove(
          systemActor,
          const Unallocated(),
          GoalPocket(goalId),
          net,
          'Setoran tujuan sebelum kantong',
          at,
          system: true,
        );
      }
    });
  }

  void _requireAdmin(AccessPolicy policy) {
    if (!policy.isAdmin) {
      throw AccessDenied('Hanya admin yang boleh memindah uang');
    }
  }

  Future<void> _checkedMove(
    String actor,
    PocketId from,
    PocketId to,
    double amount,
    String? note,
  ) async {
    if (amount <= 0) {
      throw AllocationRuleViolation('Nominal harus lebih dari nol');
    }
    if (from == to) {
      throw AllocationRuleViolation('Kantong asal dan tujuan sama');
    }
    if (from is GoalPocket) {
      final balance = (await _compute()).byPocket[from] ?? 0;
      if (amount > balance + _epsilon) {
        throw AllocationRuleViolation('Saldo tujuan tidak cukup');
      }
    }
    await _insertMove(actor, from, to, amount, note, DateTime.now());
  }

  Future<void> _insertMove(
    String actor,
    PocketId from,
    PocketId to,
    double amount,
    String? note,
    DateTime date, {
    bool system = false,
  }) async {
    final id = const Uuid().v4();
    final now = DateTime.now().toUtc();
    // Sync menyimpan tanggal saja; samakan di sini supaya baris yang kembali
    // dari server tidak jatuh sebelum cutover.
    date = DateTime(date.year, date.month, date.day);
    await _db.into(_db.pocketMoves).insert(
          PocketMovesCompanion.insert(
            id: id,
            date: date,
            amount: amount,
            fromPocket: from.encode(),
            toPocket: to.encode(),
            memberEmail: system ? systemActor : actor,
            note: Value(note),
            createdAt: now,
            updatedAt: now,
          ),
        );
    final saved = await (_db.select(_db.pocketMoves)
          ..where((m) => m.id.equals(id)))
        .getSingle();
    final map = pocketMoveToMap(saved);
    await _db.enqueueSync(
      tableName: 'pocket_moves',
      rowId: id,
      action: SyncOp.create,
      payload: map,
    );
    await _db.writeAuditLog(
      memberEmail: actor,
      action: 'pocket_move',
      txnId: id,
      afterJson: jsonEncode(map),
    );
  }
}
