/// "Jatah hari ini": uang yang aman dipakai hari ini tanpa mengambil jatah
/// hari berikutnya. Murni, tanpa Flutter/DB.
library;

/// Kata di nama gelas yang menandai tagihan/kebutuhan tidak harian; gelas
/// selain ini dianggap harian.
const List<String> _notDaily = [
  'listrik',
  'air',
  'pdam',
  'internet',
  'wifi',
  'pulsa',
  'tagihan',
  'cicilan',
  'kredit',
  'utang',
  'hutang',
  'kpr',
  'sewa',
  'kontrakan',
  'rumah',
  'sekolah',
  'pendidikan',
  'spp',
  'kesehatan',
  'obat',
  'dokter',
  'asuransi',
  'pajak',
  'zakat',
  'sedekah',
  'donasi',
  'tabungan',
  'investasi',
  'saku',
  'lain',
  'lainnya',
];

/// Apakah gelas bernama [name] ikut dihitung sebagai jatah harian.
bool isDailyGlass(String name) {
  final words = name.toLowerCase().split(RegExp('[^a-z0-9]+'));
  return !words.any(_notDaily.contains);
}

/// Satu gelas harian yang ikut dihitung.
typedef DailyGlass = ({String name, double balance});

class DailyAllowance {
  const DailyAllowance({
    required this.glasses,
    required this.spentToday,
    required this.daysLeft,
  });

  final List<DailyGlass> glasses;

  /// Keluar dari gelas-gelas itu hari ini.
  final double spentToday;

  /// Sisa hari bulan ini, termasuk hari ini.
  final int daysLeft;

  double get inGlasses => glasses.fold(0, (a, g) => a + g.balance);

  /// Jatah sehari penuh; belanja hari ini dikembalikan dulu supaya jatah
  /// tidak dihitung dua kali.
  double get perDay => (inGlasses + spentToday) / daysLeft;

  /// Sisa jatah hari ini, dibulatkan ke bawah ke ratusan.
  double get left => ((perDay - spentToday) / 100 + 1e-6).floor() * 100.0;

  /// Bagian jatah yang masih ada, 0..1.
  double get ratio => perDay <= 0 ? 0 : (left / perDay).clamp(0.0, 1.0);

  /// Jatah hampir atau sudah habis.
  bool get low => left < 0 || (spentToday > 0 && ratio < 0.3);
}

/// Sisa hari di bulan [now], termasuk hari ini.
int daysLeftInMonth(DateTime now) =>
    DateTime(now.year, now.month + 1, 0).day - now.day + 1;

/// Hari mencatat berturut-turut dari waktu pencatatan [recordedAt]. Hari ini
/// yang belum mencatat tidak memutus hitungan sampai kemarin.
({int days, bool today}) recordStreak(
  Iterable<DateTime> recordedAt,
  DateTime now,
) {
  DateTime day(DateTime d) {
    final l = d.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  final days = {for (final d in recordedAt) day(d)};
  var cursor = day(now);
  final today = days.contains(cursor);
  if (!today) cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  var n = 0;
  while (days.contains(cursor)) {
    n++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return (days: n, today: today);
}
