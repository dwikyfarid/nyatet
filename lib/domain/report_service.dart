import 'package:drift/drift.dart';

import '../data/database/app_database.dart';
import 'access_policy.dart';
import 'pocket/pocket_id.dart';
import 'pocket/pocket_repository.dart';

/// Keranjang angka D-17. Uang keluar **tidak** dijumlah jadi satu.
enum Basket { masuk, terpakai, disisihkan, transfer }

extension BasketLabel on Basket {
  String get label => switch (this) {
        Basket.masuk => 'Masuk',
        Basket.terpakai => 'Keluar',
        Basket.disisihkan => 'Ditimba',
        Basket.transfer => 'Pindah',
      };

  /// Tipe transaksi yang masuk keranjang ini.
  List<String> get types => switch (this) {
        Basket.masuk => [
            TransactionType.inFlow,
            TransactionType.goalWithdrawal
          ],
        Basket.terpakai => [TransactionType.outFlow],
        Basket.disisihkan => [TransactionType.goalDeposit],
        Basket.transfer => [TransactionType.transfer],
      };
}

/// Satu-satunya definisi klasifikasi D-17 (tipe transaksi -> keranjang).
/// `null` = tidak masuk keranjang angka mana pun (transfer antarakun dst.).
Basket? basketOf(String type) => switch (type) {
      TransactionType.inFlow || TransactionType.goalWithdrawal => Basket.masuk,
      TransactionType.outFlow => Basket.terpakai,
      TransactionType.goalDeposit => Basket.disisihkan,
      _ => null,
    };

/// Neraca kas satu bulan. `sisaKas` dihitung dari tiga keranjang terpisah,
/// bukan dari jumlah `out + goal_deposit` (D-17).
class CashSummary {
  const CashSummary({
    required this.masuk,
    required this.terpakai,
    required this.disisihkan,
  });

  /// `in` + `goal_withdrawal`.
  final double masuk;

  /// `out` saja — satu-satunya angka yang boleh dilabeli pengeluaran.
  final double terpakai;

  /// Setoran tujuan (`goal_deposit`) — aset, bukan biaya.
  final double disisihkan;

  double get sisaKas => masuk - terpakai - disisihkan;

  double get totalAlokasiTersedia => masuk;

  static const CashSummary empty =
      CashSummary(masuk: 0, terpakai: 0, disisihkan: 0);
}

/// Total satu grup pada drill-down (kategori / anggota).
class GroupTotal {
  const GroupTotal({
    required this.id,
    required this.label,
    required this.total,
    required this.count,
  });

  final String id;
  final String label;
  final double total;
  final int count;
}

/// Laporan F8/F10 yang dihitung dari database lokal, sehingga cockpit dan
/// drill-down tetap jalan offline (D-16: total atas = jumlah baris di bawah).
class ReportService {
  ReportService(this._db, {this.isPrivate = false});

  final AppDatabase _db;

  /// Dompet Pribadi: alokasi dari gelas pribadi.
  final bool isPrivate;

  /// `2026-11`
  static String monthKey(DateTime date) {
    final local = date.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}';
  }

  static DateTime monthStart(DateTime any) {
    final local = any.toLocal();
    return DateTime(local.year, local.month);
  }

  static DateTime nextMonthStart(DateTime any) {
    final start = monthStart(any);
    return DateTime(start.year, start.month + 1);
  }

  SimpleSelectStatement<$TransactionsTable, Transaction> _base(
    AccessPolicy policy,
    DateTime month,
    Basket? basket,
  ) {
    final start = monthStart(month).toUtc();
    final end = nextMonthStart(month).toUtc();
    final q = _db.select(_db.transactions)
      ..where(
        (t) =>
            t.isDeleted.equals(false) &
            t.date.isBiggerOrEqualValue(start) &
            t.date.isSmallerThanValue(end) &
            t.isPrivate.equals(policy.privateWallet),
      );
    if (!policy.isAdmin || policy.privateWallet) {
      q.where((t) => t.memberEmail.equals(policy.email));
    }
    if (basket != null) {
      q.where((t) => t.type.isIn(basket.types));
    }
    return q;
  }

  Future<CashSummary> summary(AccessPolicy policy, DateTime month) async {
    final rows = await _base(policy, month, null).get();
    return summarize(rows);
  }

  /// Menjumlah baris ke empat keranjang D-17 (dipakai bersama agregasi periode).
  static CashSummary summarize(Iterable<Transaction> rows) {
    var masuk = 0.0;
    var terpakai = 0.0;
    var disisihkan = 0.0;
    for (final t in rows) {
      switch (basketOf(t.type)) {
        case Basket.masuk:
          masuk += t.amount;
        case Basket.terpakai:
          terpakai += t.amount;
        case Basket.disisihkan:
          disisihkan += t.amount;
        case Basket.transfer:
        case null:
          break;
      }
    }
    return CashSummary(
      masuk: masuk,
      terpakai: terpakai,
      disisihkan: disisihkan,
    );
  }

  /// Transaksi aktif (bukan soft-delete) pada `[start, end)` waktu lokal,
  /// dengan aturan AccessPolicy yang sama seperti [summary].
  /// Uang yang ditimba ke wishlist (atau diambil kembali) lewat gelas pada
  /// `[start, end)`, terbaru dulu. Saldo awal otomatis saat gelas mulai
  /// dipakai tidak ikut: itu tabungan lama, bukan timba baru.
  Future<List<PocketMove>> timbaMoves(
    AccessPolicy policy,
    DateTime start,
    DateTime end,
  ) async {
    final rows = await (_db.select(_db.pocketMoves)
          ..where((m) =>
              m.isDeleted.equals(false) &
              m.isPrivate.equals(policy.privateWallet) &
              m.memberEmail.equals(PocketRepository.systemActor).not() &
              m.date.isBiggerOrEqualValue(start.toUtc()) &
              m.date.isSmallerThanValue(end.toUtc()))
          ..orderBy([(m) => OrderingTerm.desc(m.date)]))
        .get();
    return [
      for (final m in rows)
        if (_isGoal(m.toPocket) != _isGoal(m.fromPocket)) m,
    ];
  }

  static bool _isGoal(String pocket) => PocketId.decode(pocket) is GoalPocket;

  /// Bertanda: ke wishlist positif, kembali dari wishlist negatif.
  static double timbaAmount(PocketMove m) =>
      _isGoal(m.toPocket) ? m.amount : -m.amount;

  static double timbaTotal(Iterable<PocketMove> moves) =>
      moves.fold(0, (a, m) => a + timbaAmount(m));

  Future<List<Transaction>> rangeRows(
    AccessPolicy policy,
    DateTime start,
    DateTime end,
  ) {
    final s = start.toUtc();
    final e = end.toUtc();
    final q = _db.select(_db.transactions)
      ..where(
        (t) =>
            t.isDeleted.equals(false) &
            t.date.isBiggerOrEqualValue(s) &
            t.date.isSmallerThanValue(e) &
            t.isPrivate.equals(policy.privateWallet),
      );
    if (!policy.isAdmin || policy.privateWallet) {
      q.where((t) => t.memberEmail.equals(policy.email));
    }
    q.orderBy([(t) => OrderingTerm.asc(t.date)]);
    return q.get();
  }

  /// Daftar transaksi penyusun satu angka (level 3.2 drill-down).
  Future<List<Transaction>> listBasket(
    AccessPolicy policy,
    DateTime month,
    Basket basket, {
    String? categoryId,
    String? memberEmail,
  }) {
    final q = _base(policy, month, basket);
    if (categoryId != null) {
      q.where((t) => t.categoryId.equals(categoryId));
    }
    if (memberEmail != null) {
      q.where((t) => t.memberEmail.equals(memberEmail));
    }
    q.orderBy([(t) => OrderingTerm.desc(t.date)]);
    return q.get();
  }

  /// Rincian per kategori pada satu keranjang.
  Future<List<GroupTotal>> byCategory(
    AccessPolicy policy,
    DateTime month,
    Basket basket,
  ) async =>
      groupByCategory(await listBasket(policy, month, basket));

  /// Rincian per anggota pada satu keranjang.
  Future<List<GroupTotal>> byMember(
    AccessPolicy policy,
    DateTime month,
    Basket basket,
  ) async =>
      groupByMember(await listBasket(policy, month, basket));

  /// Mengelompokkan baris per kategori, urut total terbesar.
  Future<List<GroupTotal>> groupByCategory(Iterable<Transaction> rows) async {
    final categories = await _db.select(_db.categories).get();
    final names = {for (final c in categories) c.id: c.name};
    final sums = <String, ({double total, int count})>{};
    for (final t in rows) {
      final key = t.categoryId ?? '';
      final prev = sums[key] ?? (total: 0.0, count: 0);
      sums[key] = (total: prev.total + t.amount, count: prev.count + 1);
    }
    final out = sums.entries
        .map(
          (e) => GroupTotal(
            id: e.key,
            label: e.key.isEmpty ? 'Tanpa kategori' : (names[e.key] ?? e.key),
            total: e.value.total,
            count: e.value.count,
          ),
        )
        .toList()
      ..sort((a, b) => b.total.compareTo(a.total));
    return out;
  }

  /// Mengelompokkan baris per anggota, urut total terbesar.
  List<GroupTotal> groupByMember(Iterable<Transaction> rows) {
    final sums = <String, ({double total, int count})>{};
    for (final t in rows) {
      final prev = sums[t.memberEmail] ?? (total: 0.0, count: 0);
      sums[t.memberEmail] = (
        total: prev.total + t.amount,
        count: prev.count + 1,
      );
    }
    final out = sums.entries
        .map(
          (e) => GroupTotal(
            id: e.key,
            label: e.key,
            total: e.value.total,
            count: e.value.count,
          ),
        )
        .toList()
      ..sort((a, b) => b.total.compareTo(a.total));
    return out;
  }

  /// Total alokasi kategori bulan itu (F10, dari tab budgets `type=allocation`).
  Future<double> totalAllocation(String monthKey) async {
    final rows = await (_db.select(_db.budgets)
          ..where(
            (b) =>
                b.month.equals(monthKey) &
                b.isPrivate.equals(isPrivate) &
                b.type.equals(BudgetType.allocation),
          ))
        .get();
    return rows.fold<double>(0, (sum, b) => sum + b.allocatedAmount);
  }

  /// "Belum dialokasikan" = masuk − total alokasi − disisihkan (D-15/D-19;
  /// SPEC: alokasi + tujuan + belum = masuk).
  Future<double> unallocated(AccessPolicy policy, DateTime month) async {
    final s = await summary(policy, month);
    final alloc = await totalAllocation(monthKey(month));
    return s.masuk - alloc - s.disisihkan;
  }
}
