import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../data/database/app_database.dart';
import '../data/database/mappers.dart';
import '../data/sync/sync_transport.dart';
import 'access_policy.dart';
import 'goal_math.dart';
import 'pocket/family_settings_repository.dart';
import 'pocket/pocket_id.dart';
import 'pocket/pocket_repository.dart';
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
/// (D-15) dan progres tujuan (saldo kantong tujuan).
class AllocationRepository {
  AllocationRepository(
    this._db,
    this._reports,
    this._pockets,
    this._settings,
  );

  final AppDatabase _db;
  final ReportService _reports;
  final PocketRepository _pockets;
  final FamilySettingsRepository _settings;

  /// Dompet Pribadi: gelas pribadi pengguna ini.
  bool get isPrivate => _settings.isPrivate;

  // ---------------------------------------------------------------------
  // Alokasi per kategori per bulan
  // ---------------------------------------------------------------------

  Future<List<Budget>> allocationsFor(String monthKey) {
    return (_db.select(_db.budgets)
          ..where(
            (b) =>
                b.month.equals(monthKey) &
                b.isPrivate.equals(isPrivate) &
                b.type.equals(BudgetType.allocation),
          ))
        .get();
  }

  /// Simpan alokasi satu kategori. Aturan:
  /// - hanya admin (D-03),
  /// - total alokasi ≤ max(pemasukan tercatat bulan itu, perkiraan
  ///   pemasukan); bila pemasukan belum tercatat,
  ///   alokasi boleh disimpan sebagai **rencana** (dikembalikan `planned=true`),
  /// - menurunkan alokasi kategori selalu boleh, walau total masih di atas
  ///   pemasukan/budget (supaya bisa kembali muat).
  Future<({bool planned})> setAllocation({
    required AccessPolicy policy,
    required String monthKey,
    required String categoryId,
    required double amount,
  }) async {
    final decision = policy.canManageAllocations();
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

    final otherTotal = existing
        .where((b) => b.categoryId != categoryId)
        .fold<double>(0, (sum, b) => sum + b.allocatedAmount);
    bool planned;
    try {
      planned = await _checkWithinIncome(policy, monthKey, otherTotal + amount);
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
              isPrivate: Value(isPrivate),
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
  /// total hasil ≤ max(pemasukan, perkiraan pemasukan). Selain itu melempar
  /// [AllocationRuleViolation].
  Future<bool> _checkWithinIncome(
    AccessPolicy policy,
    String monthKey,
    double resultingTotal,
  ) async {
    final recorded =
        (await _reports.summary(policy, _monthFromKey(monthKey))).masuk;
    if (recorded <= 0) return true;
    // Batas = yang lebih besar dari pemasukan tercatat dan perkiraan
    // pemasukan keluarga, supaya awal bulan (gaji belum semua masuk) tidak
    // menolak alokasi yang masih dalam perkiraan.
    final estimate = await _settings.incomeEstimate() ?? 0;
    final cap = recorded > estimate ? recorded : estimate;
    if (resultingTotal > cap) {
      throw AllocationRuleViolation(
        'alokasi lebih Rp ${GoalProgress._rp(resultingTotal - cap)} '
        'dari pemasukan',
      );
    }
    return false;
  }

  /// U6: salin alokasi bulan [fromMonthKey] ke [toMonthKey]. Hanya kategori
  /// pengeluaran yang punya alokasi di bulan asal; alokasi lama kategori itu
  /// di bulan tujuan ditimpa, kategori lain dibiarkan.
  /// Aturan sama dengan [setAllocation]: bila total hasil > masuk bulan
  /// tujuan (dan masuk > 0), tidak ada yang ditulis dan dilempar
  /// [AllocationRuleViolation].
  Future<({int copied, double total, bool planned})> copyAllocations({
    required AccessPolicy policy,
    required String fromMonthKey,
    required String toMonthKey,
  }) async {
    final decision = policy.canManageAllocations();
    if (!decision.allowed) throw AllocationRuleViolation(decision.reason!);
    if (fromMonthKey == toMonthKey) {
      throw AllocationRuleViolation('Bulan asal dan tujuan sama');
    }
    final source = await allocationsFor(fromMonthKey);
    final categories = await (_db.select(_db.categories)
          ..where((c) => c.type.equals(TransactionType.outFlow)))
        .get();
    final outIds = {for (final c in categories) c.id};
    final target = await allocationsFor(toMonthKey);
    final targetOf = {for (final b in target) b.categoryId: b};

    final toCopy = [
      for (final s in source)
        if (outIds.contains(s.categoryId)) s,
    ];
    final copiedIds = {for (final s in toCopy) s.categoryId};
    final resulting = toCopy.fold<double>(0, (a, b) => a + b.allocatedAmount) +
        target
            .where((b) => !copiedIds.contains(b.categoryId))
            .fold<double>(0, (a, b) => a + b.allocatedAmount);
    final planned = await _checkWithinIncome(policy, toMonthKey, resulting);

    var copied = 0;
    final saved = <String>[];
    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      for (final s in source) {
        if (!outIds.contains(s.categoryId)) continue;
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
                  isPrivate: Value(isPrivate),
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
    return (copied: copied, total: total, planned: planned);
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
    // Setelah cutover, terkumpul = saldo kantong tujuan; sebelum itu tetap
    // dihitung dari baris goal_deposit/goal_withdrawal lama.
    final balances = await _settings.cutover() == null
        ? null
        : await _pockets.balances(policy);
    final result = <GoalProgress>[];
    for (final g in goals) {
      if (balances != null) {
        result.add(
          GoalProgress(
            goal: g,
            collected: balances.byPocket[GoalPocket(g.id)] ?? 0,
            monthlyAllocation: g.monthlyAllocation,
          ),
        );
        continue;
      }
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

  /// Riwayat satu tujuan: setoran/penarikan lama ditambah pengeluaran (`out`)
  /// yang diambil dari kantong tujuan ini, terbaru dulu, hanya transaksi yang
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
                    t.type.equals(TransactionType.goalWithdrawal) |
                    t.type.equals(TransactionType.outFlow)),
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
    String rhythm = 'monthly',
    double rhythmAmount = 0,
  }) async {
    _checkGoal(policy, targetAmount);
    final id = const Uuid().v4();
    await _db.transaction(() async {
      await _db.into(_db.goals).insert(
            GoalsCompanion.insert(
              id: id,
              name: name,
              targetAmount: targetAmount,
              dueDate: Value(dueDate),
              monthlyAllocation: monthlyAllocation,
              rhythm: Value(rhythm),
              rhythmAmount: Value(rhythmAmount),
              status: const Value('active'),
              updatedAt: DateTime.now().toUtc(),
            ),
          );
      await _enqueueGoal(id, SyncOp.create);
    });
    return id;
  }

  /// Ubah tujuan — admin saja. Uang yang sudah terkumpul tidak berubah.
  Future<void> updateGoal({
    required AccessPolicy policy,
    required String id,
    required String name,
    required double targetAmount,
    required double monthlyAllocation,
    required DateTime? dueDate,
    required String rhythm,
    required double rhythmAmount,
  }) async {
    _checkGoal(policy, targetAmount);
    await _db.transaction(() async {
      await (_db.update(_db.goals)..where((g) => g.id.equals(id))).write(
        GoalsCompanion(
          name: Value(name),
          targetAmount: Value(targetAmount),
          dueDate: Value(dueDate),
          monthlyAllocation: Value(monthlyAllocation),
          rhythm: Value(rhythm),
          rhythmAmount: Value(rhythmAmount),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
      await _enqueueGoal(id, SyncOp.update);
    });
  }

  void _checkGoal(AccessPolicy policy, double targetAmount) {
    final decision = policy.canManageGoals();
    if (!decision.allowed) throw AllocationRuleViolation(decision.reason!);
    if (targetAmount <= 0) {
      throw AllocationRuleViolation('Target dana harus lebih dari nol');
    }
  }

  /// Master data lewat endpoint `goal.save`, bukan sync.push (D-22).
  Future<void> _enqueueGoal(String id, String action) async {
    final saved = await (_db.select(_db.goals)..where((g) => g.id.equals(id)))
        .getSingle();
    await _db.enqueueSync(
      tableName: 'goals',
      rowId: id,
      action: action,
      payload: goalToMap(saved),
    );
  }

  static DateTime _monthFromKey(String key) {
    final parts = key.split('-');
    return DateTime(int.parse(parts[0]), int.parse(parts[1]));
  }
}
