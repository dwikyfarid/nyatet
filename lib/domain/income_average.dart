import '../data/database/app_database.dart';

/// Median total pemasukan (`in`) per bulan dari maksimal tiga bulan penuh
/// terakhir yang punya data. Bulan penuh = bulan sebelum bulan [now]; bulan
/// berjalan tidak ikut. Null bila belum ada satu pun bulan penuh dengan
/// pemasukan. Transaksi terhapus diabaikan. Bulan genap: rata-rata dua nilai
/// tengah. Hasil dibulatkan ke rupiah utuh.
double? medianMonthlyIncome(Iterable<Transaction> txns, DateTime now) {
  final localNow = now.toLocal();
  final currentIndex = localNow.year * 12 + localNow.month;
  final totals = <int, double>{};
  for (final t in txns) {
    if (t.isDeleted || t.type != TransactionType.inFlow) continue;
    final d = t.date.toLocal();
    final index = d.year * 12 + d.month;
    if (index >= currentIndex) continue;
    totals[index] = (totals[index] ?? 0) + t.amount;
  }
  if (totals.isEmpty) return null;
  final latest = (totals.keys.toList()..sort((a, b) => b.compareTo(a)))
      .take(3)
      .map((k) => totals[k]!)
      .toList()
    ..sort();
  final mid = latest.length ~/ 2;
  final median =
      latest.length.isOdd ? latest[mid] : (latest[mid - 1] + latest[mid]) / 2;
  return median.roundToDouble();
}
