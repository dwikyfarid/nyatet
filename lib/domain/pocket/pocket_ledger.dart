import '../../data/database/app_database.dart';
import 'pocket_id.dart';

/// Hasil hitungan saldo kas dan kantong.
class PocketBalances {
  /// Membuat hasil hitungan.
  const PocketBalances({
    required this.totalKas,
    required this.unallocated,
    required this.byPocket,
  });

  /// Total kas (saldo awal + pemasukan - pengeluaran).
  final double totalKas;

  /// Saldo "Belum dibagi".
  final double unallocated;

  /// Saldo tiap kantong kategori/tujuan.
  final Map<PocketId, double> byPocket;
}

/// Menghitung saldo kantong dari riwayat sejak [cutover].
///
/// Baris terhapus dan baris sebelum [cutover] diabaikan. Transfer antar
/// rekening dan mutasi tujuan tidak menyentuh kantong.
PocketBalances computePockets({
  required Iterable<Transaction> txns,
  required Iterable<PocketMove> moves,
  required double openingBalance,
  required DateTime cutover,
}) {
  var totalKas = openingBalance;
  final balances = <PocketId, double>{const Unallocated(): openingBalance};

  void add(PocketId id, double v) => balances[id] = (balances[id] ?? 0) + v;

  for (final t in txns) {
    if (t.isDeleted || t.date.isBefore(cutover)) continue;
    switch (t.type) {
      case TransactionType.inFlow:
        totalKas += t.amount;
        add(const Unallocated(), t.amount);
      case TransactionType.outFlow:
        totalKas -= t.amount;
        final goal = t.goalId;
        add(
          goal != null ? GoalPocket(goal) : CategoryPocket(t.categoryId ?? ''),
          -t.amount,
        );
    }
  }
  for (final m in moves) {
    if (m.isDeleted || m.date.isBefore(cutover)) continue;
    add(PocketId.decode(m.fromPocket), -m.amount);
    add(PocketId.decode(m.toPocket), m.amount);
  }

  final unallocated = balances.remove(const Unallocated()) ?? 0;
  return PocketBalances(
    totalKas: totalKas,
    unallocated: unallocated,
    byPocket: balances,
  );
}
