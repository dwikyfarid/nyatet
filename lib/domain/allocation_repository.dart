import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../data/database/app_database.dart';
import '../data/database/mappers.dart';
import '../data/repository/transaction_repository.dart';
import '../data/sync/sync_transport.dart';
import 'access_policy.dart';
import 'goal_math.dart';
import 'report_service.dart';

/// Pelanggaran aturan alokasi/tujuan. Pesannya siap ditampilkan ke user.
class AllocationRuleViolation implements Exception {
  AllocationRuleViolation(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Progres satu tujuan dana. Status selalu eksplisit, bukan hanya warna.
class GoalProgress {
  const GoalProgress({
    required this.goal,
    required this.collected,
    required this.monthlyAllocation,
  });

  final Goal goal;
  final double collected;
  final double monthlyAllocation;

  double get ratio =>
      goal.targetAmount <= 0 ? 0 : (collected / goal.targetAmount).clamp(0, 1);

  bool get achieved => collected >= goal.targetAmount;

  /// Kurang berapa untuk mencapai target.
  double get remaining =>
      (goal.targetAmount - collected).clamp(0, double.infinity);

  /// Bulan yang dibutuhkan bila menyisihkan `monthlyAllocation` per bulan.
  int? get monthsToTarget {
    if (monthlyAllocation <= 0) return null;
    return (remaining / monthlyAllocation).ceil();
  }

  /// Status eksplisit untuk ditulis di kartu tujuan (UX-01: bukan cuma warna).
  /// `on-track` hanya bila alokasi bulanan cukup untuk mengejar tenggat.
  String get statusLabel {
    if (achieved) return 'tercapai';
    final months = monthsToTarget;
    if (months == null) {
      return 'kurang Rp ${_rp(remaining)}';
    }
    final due = goal.dueDate;
    if (due == null) {
      return 'on-track — $months x setoran lagi';
    }
    final monthsLeft = GoalMath.monthsLeft(due, DateTime.now());
    if (months > monthsLeft) {
      return 'kurang Rp ${_rp(remaining)} — ${months - monthsLeft} bulan '
          'di luar tenggat';
    }
    return 'on-track — $months x setoran lagi';
  }

  static String _rp(double v) {
    final rounded = v.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < rounded.length; i++) {
      if (i > 0 && (rounded.length - i) % 3 == 0) buffer.write('.');
      buffer.write(rounded[i]);
    }
    return buffer.toString();
  }
}

/// F10 — alokasi dana per kategori + tujuan dana, termasuk aturan validasi
/// (D-15) dan setoran tujuan yang tercatat sebagai transaksi (D-20).
class AllocationRepository {
  AllocationRepository(this._db, this._transactions, this._reports);

  final AppDatabase _db;
  final TransactionRepository _transactions;
  final ReportService _reports;

  // ---------------------------------------------------------------------
  // Alokasi per kategori per bulan
  // ---------------------------------------------------------------------

  Future<List<Budget>> allocationsFor(String monthKey) {
    return (_db.select(_db.budgets)
          ..where(
            (b) =>
                b.month.equals(monthKey) & b.type.equals(BudgetType.allocation),
          ))
        .get();
  }

  /// Simpan alokasi satu kategori. Aturan:
  /// - hanya admin (D-03),
  /// - alokasi ≤ budget bila budget kategori itu diisi,
  /// - total alokasi ≤ pemasukan bulan itu; bila pemasukan belum tercatat,
  ///   alokasi boleh disimpan sebagai **rencana** (dikembalikan `planned=true`),
  /// - menurunkan alokasi kategori selalu boleh, walau total masih di atas
  ///   pemasukan/budget (supaya bisa kembali muat).
  Future<({bool planned})> setAllocation({
    required AccessPolicy policy,
    required String monthKey,
    required String categoryId,
    required double amount,
  }) async {
    final decision = policy.canManageCategories();
    if (!decision.allowed) throw AllocationRuleViolation(decision.reason!);
    if (amount < 0) {
      throw AllocationRuleViolation('Alokasi tidak boleh negatif');
    }

    // Menurunkan alokasi selalu boleh (review akhir): bila pemasukan turun di
    // bawah total, keluarga harus bisa mengurangi alokasi agar kembali muat.
    final existing = await allocationsFor(monthKey);
    final currentAmount = existing
        .where((b) => b.categoryId == categoryId)
        .fold<double>(0, (sum, b) => sum + b.allocatedAmount);
    final lowering = amount < currentAmount;

    final limitRow = await (_db.select(_db.budgets)
          ..where(
            (b) =>
                b.month.equals(monthKey) &
                b.categoryId.equals(categoryId) &
                b.type.equals(BudgetType.limit),
          ))
        .getSingleOrNull();
    if (limitRow != null && amount > limitRow.limitAmount && !lowering) {
      throw AllocationRuleViolation(
        'Alokasi melebihi budget kategori ini '
        '(batas Rp ${GoalProgress._rp(limitRow.limitAmount)})',
      );
    }

    final otherTotal = existing
        .where((b) => b.categoryId != categoryId)
        .fold<double>(0, (sum, b) => sum + b.allocatedAmount);
    bool planned;
    try {
      planned =
          await _checkWithinIncome(policy, monthKey, otherTotal + amount);
    } on AllocationRuleViolation {
      if (!lowering) rethrow;
      planned = false;
    }

    final current = existing.where((b) => b.categoryId == categoryId).toList();
    final now = DateTime.now().toUtc();
    late String budgetId;
    if (current.isEmpty) {
      budgetId = const Uuid().v4();
      await _db.into(_db.budgets).insert(
            BudgetsCompanion.insert(
              id: budgetId,
              month: monthKey,
              categoryId: categoryId,
              type: const Value(BudgetType.allocation),
              allocatedAmount: Value(amount),
              updatedAt: Value(now),
            ),
          );
    } else {
      budgetId = current.first.id;
      await (_db.update(_db.budgets)..where((b) => b.id.equals(budgetId)))
          .write(
        BudgetsCompanion(
          allocatedAmount: Value(amount),
          updatedAt: Value(now),
        ),
      );
    }
    await _enqueueBudget(budgetId);
    return (planned: planned);
  }

  /// Aturan tunggal alokasi (D-15/D-19) untuk simpan dan salin: ditulis bila
  /// pemasukan bulan itu 0 (disimpan sebagai rencana, mengembalikan true) atau
  /// total hasil ≤ pemasukan. Selain itu melempar [AllocationRuleViolation].
  Future<bool> _checkWithinIncome(
    AccessPolicy policy,
    String monthKey,
    double resultingTotal,
  ) async {
    final income =
        (await _reports.summary(policy, _monthFromKey(monthKey))).masuk;
    if (income <= 0) return true;
    if (resultingTotal > income) {
      throw AllocationRuleViolation(
        'alokasi lebih Rp ${GoalProgress._rp(resultingTotal - income)} '
        'dari pemasukan',
      );
    }
    return false;
  }

  /// U6: salin alokasi bulan [fromMonthKey] ke [toMonthKey]. Hanya kategori
  /// pengeluaran yang punya alokasi di bulan asal; alokasi lama kategori itu
  /// di bulan tujuan ditimpa, kategori lain dibiarkan. Alokasi di atas budget
  /// kategori (batas bulan tujuan) dilewati dan dihitung di `skipped`.
  /// Aturan sama dengan [setAllocation]: bila total hasil > masuk bulan
  /// tujuan (dan masuk > 0), tidak ada yang ditulis dan dilempar
  /// [AllocationRuleViolation].
  Future<({int copied, int skipped, double total, bool planned})>
      copyAllocations({
    required AccessPolicy policy,
    required String fromMonthKey,
    required String toMonthKey,
  }) async {
    final decision = policy.canManageCategories();
    if (!decision.allowed) throw AllocationRuleViolation(decision.reason!);
    if (fromMonthKey == toMonthKey) {
      throw AllocationRuleViolation('Bulan asal dan tujuan sama');
    }
    final source = await allocationsFor(fromMonthKey);
    final categories = await (_db.select(_db.categories)
          ..where((c) => c.type.equals(TransactionType.outFlow)))
        .get();
    final outIds = {for (final c in categories) c.id};
    final limits = await (_db.select(_db.budgets)
          ..where(
            (b) => b.month.equals(toMonthKey) & b.type.equals(BudgetType.limit),
          ))
        .get();
    final limitOf = {for (final b in limits) b.categoryId: b.limitAmount};
    final target = await allocationsFor(toMonthKey);
    final targetOf = {for (final b in target) b.categoryId: b};

    final toCopy = [
      for (final s in source)
        if (outIds.contains(s.categoryId) &&
            !(limitOf[s.categoryId] != null &&
                s.allocatedAmount > limitOf[s.categoryId]!))
          s,
    ];
    final copiedIds = {for (final s in toCopy) s.categoryId};
    final resulting = toCopy.fold<double>(0, (a, b) => a + b.allocatedAmount) +
        target
            .where((b) => !copiedIds.contains(b.categoryId))
            .fold<double>(0, (a, b) => a + b.allocatedAmount);
    final planned = await _checkWithinIncome(policy, toMonthKey, resulting);

    var copied = 0;
    var skipped = 0;
    final saved = <String>[];
    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      for (final s in source) {
        if (!outIds.contains(s.categoryId)) continue;
        final limit = limitOf[s.categoryId];
        if (limit != null && s.allocatedAmount > limit) {
          skipped++;
          continue;
        }
        final existing = targetOf[s.categoryId];
        if (existing == null) {
          final id = const Uuid().v4();
          await _db.into(_db.budgets).insert(
                BudgetsCompanion.insert(
                  id: id,
                  month: toMonthKey,
                  categoryId: s.categoryId,
                  type: const Value(BudgetType.allocation),
                  allocatedAmount: Value(s.allocatedAmount),
                  updatedAt: Value(now),
                ),
              );
          saved.add(id);
        } else {
          await (_db.update(_db.budgets)
                ..where((b) => b.id.equals(existing.id)))
              .write(
            BudgetsCompanion(
              allocatedAmount: Value(s.allocatedAmount),
              updatedAt: Value(now),
            ),
          );
          saved.add(existing.id);
        }
        copied++;
      }
    });
    for (final id in saved) {
      await _enqueueBudget(id);
    }
    final total = await _reports.totalAllocation(toMonthKey);
    return (copied: copied, skipped: skipped, total: total, planned: planned);
  }

  /// Simpan batas (budget) satu kategori — dipakai F7, tetap admin saja.
  Future<void> setLimit({
    required AccessPolicy policy,
    required String monthKey,
    required String categoryId,
    required double amount,
  }) async {
    final decision = policy.canManageCategories();
    if (!decision.allowed) throw AllocationRuleViolation(decision.reason!);
    // D-34: budget/limit hanya untuk kategori pengeluaran — sama dengan
    // aturan `budget.save` di backend.
    final category = await (_db.select(_db.categories)
          ..where((c) => c.id.equals(categoryId)))
        .getSingleOrNull();
    if (category == null) {
      throw AllocationRuleViolation('Kategori tidak ditemukan');
    }
    if (category.type != TransactionType.outFlow) {
      throw AllocationRuleViolation('Budget hanya untuk kategori pengeluaran');
    }
    final existing = await (_db.select(_db.budgets)
          ..where(
            (b) =>
                b.month.equals(monthKey) &
                b.categoryId.equals(categoryId) &
                b.type.equals(BudgetType.limit),
          ))
        .getSingleOrNull();
    final now = DateTime.now().toUtc();
    late String budgetId;
    if (existing == null) {
      budgetId = const Uuid().v4();
      await _db.into(_db.budgets).insert(
            BudgetsCompanion.insert(
              id: budgetId,
              month: monthKey,
              categoryId: categoryId,
              type: const Value(BudgetType.limit),
              limitAmount: Value(amount),
              updatedAt: Value(now),
            ),
          );
    } else {
      budgetId = existing.id;
      await (_db.update(_db.budgets)..where((b) => b.id.equals(budgetId)))
          .write(
        BudgetsCompanion(limitAmount: Value(amount), updatedAt: Value(now)),
      );
    }
    await _enqueueBudget(budgetId);
  }

  /// Antrekan satu baris budget ke endpoint `budget.save` (bukan sync.push).
  Future<void> _enqueueBudget(String budgetId) async {
    final row = await (_db.select(_db.budgets)
          ..where((b) => b.id.equals(budgetId)))
        .getSingleOrNull();
    if (row == null) return;
    await _db.enqueueSync(
      tableName: 'budgets',
      rowId: row.id,
      action: SyncOp.update,
      payload: budgetToMap(row),
    );
  }

  // ---------------------------------------------------------------------
  // Tujuan dana
  // ---------------------------------------------------------------------

  Future<List<GoalProgress>> goalsWithProgress(AccessPolicy policy) async {
    // D-36: tenggat terdekat dulu, tanpa tenggat di akhir, lalu nama A–Z.
    final goals = await (_db.select(_db.goals)
          ..where((g) => g.isDeleted.equals(false))
          ..orderBy([
            (g) => OrderingTerm.asc(g.dueDate.isNull()),
            (g) => OrderingTerm.asc(g.dueDate),
            (g) => OrderingTerm.asc(g.name),
          ]))
        .get();
    final result = <GoalProgress>[];
    for (final g in goals) {
      final deposits = await (_db.select(_db.transactions)
            ..where(
              (t) =>
                  t.goalId.equals(g.id) &
                  t.isDeleted.equals(false) &
                  (t.type.equals(TransactionType.goalDeposit) |
                      t.type.equals(TransactionType.goalWithdrawal)),
            ))
          .get();
      var collected = 0.0;
      for (final t in deposits) {
        collected +=
            t.type == TransactionType.goalDeposit ? t.amount : -t.amount;
      }
      result.add(
        GoalProgress(
          goal: g,
          collected: collected,
          monthlyAllocation: g.monthlyAllocation,
        ),
      );
    }
    return result;
  }

  /// Riwayat setoran/penarikan satu tujuan, terbaru dulu, hanya transaksi yang
  /// boleh dilihat [policy] (anggota hanya miliknya).
  Future<List<Transaction>> goalTransactions(
    AccessPolicy policy,
    String goalId,
  ) async {
    final rows = await (_db.select(_db.transactions)
          ..where(
            (t) =>
                t.goalId.equals(goalId) &
                t.isDeleted.equals(false) &
                (t.type.equals(TransactionType.goalDeposit) |
                    t.type.equals(TransactionType.goalWithdrawal)),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .get();
    return rows.where((t) => policy.canView(t).allowed).toList();
  }

  /// Buat tujuan — admin saja (D-20). Tujuan tidak terikat kategori (D-22).
  Future<String> createGoal({
    required AccessPolicy policy,
    required String name,
    required double targetAmount,
    required double monthlyAllocation,
    DateTime? dueDate,
  }) async {
    final decision = policy.canManageGoals();
    if (!decision.allowed) throw AllocationRuleViolation(decision.reason!);
    if (targetAmount <= 0) {
      throw AllocationRuleViolation('Target dana harus lebih dari nol');
    }
    final id = const Uuid().v4();
    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      await _db.into(_db.goals).insert(
            GoalsCompanion.insert(
              id: id,
              name: name,
              targetAmount: targetAmount,
              dueDate: Value(dueDate),
              monthlyAllocation: monthlyAllocation,
              status: const Value('active'),
              updatedAt: now,
            ),
          );
      final saved = await (_db.select(_db.goals)..where((g) => g.id.equals(id)))
          .getSingle();
      // Master data lewat endpoint `goal.save`, bukan sync.push (D-22).
      await _db.enqueueSync(
        tableName: 'goals',
        rowId: id,
        action: SyncOp.create,
        payload: goalToMap(saved),
      );
    });
    return id;
  }

  /// Setor ke tujuan: dicatat sebagai transaksi `goal_deposit` milik penyetor
  /// (D-20: anggota boleh), bukan sekadar angka.
  Future<String> deposit({
    required AccessPolicy policy,
    required String goalId,
    required double amount,
    DateTime? date,
  }) async {
    // D-20/D-22: setoran boleh anggota (transaksinya sendiri), penarikan tidak.
    final decision = policy.canDepositToGoal();
    if (!decision.allowed) throw AllocationRuleViolation(decision.reason!);
    if (amount <= 0) {
      throw AllocationRuleViolation('Nominal setoran harus lebih dari nol');
    }
    final goal = await (_db.select(_db.goals)
          ..where((g) => g.id.equals(goalId)))
        .getSingleOrNull();
    if (goal == null || goal.isDeleted) {
      throw AllocationRuleViolation('Tujuan tidak ditemukan');
    }
    return _transactions.create(
      date: date ?? DateTime.now(),
      type: TransactionType.goalDeposit,
      amount: amount,
      memberEmail: policy.email,
      source: TransactionSource.manual,
      goalId: goalId,
      note: 'Setoran tujuan ${goal.name}',
    );
  }

  /// Penarikan dari tujuan: menambah keranjang `masuk`, mengurangi progres.
  Future<String> withdraw({
    required AccessPolicy policy,
    required String goalId,
    required double amount,
    DateTime? date,
  }) async {
    // Penarikan mengubah dana tujuan keluarga, jadi admin saja (D-22).
    final decision = policy.canManageGoals();
    if (!decision.allowed) throw AllocationRuleViolation(decision.reason!);
    if (amount <= 0) {
      throw AllocationRuleViolation('Nominal penarikan harus lebih dari nol');
    }
    return _transactions.create(
      date: date ?? DateTime.now(),
      type: TransactionType.goalWithdrawal,
      amount: amount,
      memberEmail: policy.email,
      source: TransactionSource.manual,
      goalId: goalId,
      note: 'Penarikan tujuan',
    );
  }

  static DateTime _monthFromKey(String key) {
    final parts = key.split('-');
    return DateTime(int.parse(parts[0]), int.parse(parts[1]));
  }
}
