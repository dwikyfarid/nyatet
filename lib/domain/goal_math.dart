import 'allocation_repository.dart';

/// Hitung-hitungan tujuan dana (U7, SPEC v2 §3.5). Fungsi murni: "sekarang"
/// selalu diberikan pemanggil supaya bisa diuji.
abstract final class GoalMath {
  /// Sisa bulan kalender dari bulan [now] sampai bulan [due], inklusif,
  /// minimal 1: tenggat bulan ini → 1, tenggat sudah lewat → 1.
  static int monthsLeft(DateTime due, DateTime now) {
    final months = (due.year - now.year) * 12 + (due.month - now.month) + 1;
    return months < 1 ? 1 : months;
  }

  /// Setoran per bulan yang diperlukan = [remaining] ÷ sisa bulan, dibulatkan
  /// ke atas ke rupiah penuh. `null` bila tanpa tenggat atau sudah tercapai.
  static double? neededPerMonth({
    required double remaining,
    required DateTime? due,
    required DateTime now,
  }) {
    if (due == null || remaining <= 0) return null;
    return (remaining / monthsLeft(due, now)).ceilToDouble();
  }

  /// Urutan daftar (D-36): belum tercapai dulu, lalu tenggat terdekat (tanpa
  /// tenggat di akhir), lalu nama A–Z; tujuan tercapai paling bawah.
  static List<GoalProgress> sortForDisplay(List<GoalProgress> goals) {
    int cmp(GoalProgress a, GoalProgress b) {
      if (a.achieved != b.achieved) return a.achieved ? 1 : -1;
      final da = a.goal.dueDate, db = b.goal.dueDate;
      if ((da == null) != (db == null)) return da == null ? 1 : -1;
      if (da != null && db != null) {
        final c = da.compareTo(db);
        if (c != 0) return c;
      }
      return a.goal.name.compareTo(b.goal.name);
    }

    return [...goals]..sort(cmp);
  }
}
