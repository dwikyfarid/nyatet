import '../data/database/app_database.dart';

/// Satu pilihan "Sering dicatat": tempat/catatan, gelas, dan nominal yang
/// sama persis dengan yang pernah dicatat.
class FrequentEntry {
  const FrequentEntry({
    required this.label,
    required this.merchant,
    required this.note,
    required this.categoryId,
    required this.amount,
    required this.count,
  });

  /// Nama tempat, atau catatan; null = pakai nama gelas.
  final String? label;
  final String? merchant;
  final String? note;
  final String categoryId;
  final double amount;

  /// Berapa kali dicatat dalam rentang yang dihitung.
  final int count;
}

String? _clean(String? s) {
  final t = s?.trim();
  return t == null || t.isEmpty ? null : t;
}

bool _isPlainSpend(Transaction t) =>
    t.type == TransactionType.outFlow &&
    t.goalId == null &&
    t.categoryId != null;

/// Pengeluaran yang paling sering dicatat dalam [days] hari terakhir, minimal
/// dua kali, paling banyak [limit]. Sama sering: yang terbaru dulu.
List<FrequentEntry> frequentEntries(
  Iterable<Transaction> rows, {
  required DateTime now,
  required Set<String> categoryIds,
  int limit = 4,
  int days = 60,
}) {
  final since = now.subtract(Duration(days: days));
  final groups = <(String, String, double), List<Transaction>>{};
  for (final t in rows) {
    if (!_isPlainSpend(t) || !categoryIds.contains(t.categoryId)) continue;
    if (t.date.isBefore(since)) continue;
    final label = _clean(t.merchant) ?? _clean(t.note) ?? '';
    groups.putIfAbsent(
        (label.toLowerCase(), t.categoryId!, t.amount), () => []).add(t);
  }
  final ranked = [
    for (final g in groups.values)
      if (g.length >= 2) g..sort((a, b) => b.date.compareTo(a.date)),
  ]..sort((a, b) {
      final byCount = b.length.compareTo(a.length);
      return byCount != 0 ? byCount : b.first.date.compareTo(a.first.date);
    });
  return [
    for (final g in ranked.take(limit))
      FrequentEntry(
        label: _clean(g.first.merchant) ?? _clean(g.first.note),
        merchant: _clean(g.first.merchant),
        note: _clean(g.first.note),
        categoryId: g.first.categoryId!,
        amount: g.first.amount,
        count: g.length,
      ),
  ];
}

/// Nominal umum bila riwayat gelas belum cukup, urut dari yang diutamakan.
const List<double> _commonAmounts = [
  50000,
  100000,
  25000,
  20000,
  10000,
  75000,
  200000,
];

/// [limit] nominal untuk satu gelas: yang sering dipakai di gelas itu dulu,
/// sisanya nominal umum. Urut naik.
List<double> quickAmounts(
  Iterable<Transaction> rows,
  String categoryId, {
  int limit = 7,
}) {
  final counts = <double, int>{};
  for (final t in rows) {
    if (_isPlainSpend(t) && t.categoryId == categoryId) {
      counts[t.amount] = (counts[t.amount] ?? 0) + 1;
    }
  }
  final used = [
    for (final e in counts.entries)
      if (e.value >= 2) e.key,
  ]..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
  return ({...used, ..._commonAmounts}.take(limit).toList())..sort();
}
