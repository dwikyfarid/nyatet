/// Gamifikasi ringan Beranda (mockup tema air, 11 Des 2026): bintang per
/// gelas, level keluarga, misi bulanan. Murni, tanpa Flutter/DB: input
/// berupa alokasi & pengeluaran per bulan.
library;

/// Alokasi dan pengeluaran per kategori dalam satu bulan.
class MonthBudget {
  const MonthBudget({required this.allocated, required this.spent});

  /// categoryId → alokasi (> 0 saja yang dihitung).
  final Map<String, double> allocated;

  /// categoryId → pengeluaran.
  final Map<String, double> spent;

  /// Kategori yang dialokasikan dan tidak melewati alokasinya.
  bool safe(String categoryId) {
    final a = allocated[categoryId] ?? 0;
    return a > 0 && (spent[categoryId] ?? 0) <= a + 0.005;
  }

  /// Bulan "aman": ada alokasi dan semua gelas tidak lewat.
  bool get allSafe =>
      allocated.values.any((a) => a > 0) &&
      allocated.entries.where((e) => e.value > 0).every((e) => safe(e.key));
}

/// Hasil gamifikasi untuk bulan terpilih.
class Gamification {
  const Gamification({
    required this.stars,
    required this.level,
    required this.safeMonths,
  });

  /// categoryId → bintang (bulan beruntun aman sebelum bulan ini, maks 5).
  final Map<String, int> stars;

  /// Level keluarga: 1 + bulan aman (semua gelas), naik tiap 2 bulan aman.
  final int level;

  /// Jumlah bulan lampau yang semua gelasnya aman.
  final int safeMonths;
}

/// Hitung bintang & level dari [history] (bulan lampau, TERBARU DULU,
/// tidak termasuk bulan terpilih).
Gamification computeGamification(List<MonthBudget> history) {
  final cats = <String>{
    for (final m in history)
      for (final e in m.allocated.entries)
        if (e.value > 0) e.key,
  };
  final stars = <String, int>{};
  for (final c in cats) {
    var n = 0;
    for (final m in history) {
      if (!m.safe(c)) break;
      n++;
      if (n == 5) break;
    }
    if (n > 0) stars[c] = n;
  }
  final safeMonths = history.where((m) => m.allSafe).length;
  return Gamification(
    stars: stars,
    level: 1 + safeMonths ~/ 2,
    safeMonths: safeMonths,
  );
}

/// Misi bulan berjalan: tutup bulan tanpa gelas minus.
class MonthlyMission {
  const MonthlyMission({required this.safe, required this.total});

  /// Gelas kategori yang tidak minus.
  final int safe;

  /// Semua gelas kategori.
  final int total;

  double get progress => total == 0 ? 0 : safe / total;
  bool get complete => total > 0 && safe == total;
}
