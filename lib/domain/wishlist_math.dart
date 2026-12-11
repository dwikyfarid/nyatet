/// Hitungan Wishlist tema air (mockup 11 Des 2026): kalender timba per
/// bulan, beruntun (streak), dan hitung mundur. Murni, tanpa Flutter.
library;

/// Status satu jadwal timba di kalender.
enum TimbaState {
  /// Ada uang yang ditimba ke wishlist pada periode ini.
  terisi,

  /// Periode sudah lewat tanpa timba.
  terlewat,

  /// Periode berjalan, belum ditimba.
  sekarang,

  /// Periode berjalan dan sudah ditimba.
  sekarangTerisi,

  /// Periode yang akan datang.
  nanti,
}

/// Satu bulan di kalender timba.
class TimbaMonth {
  const TimbaMonth(this.month, this.state);

  /// Tanggal 1 bulan itu (lokal).
  final DateTime month;
  final TimbaState state;

  bool get filled =>
      state == TimbaState.terisi || state == TimbaState.sekarangTerisi;
}

DateTime _monthOf(DateTime d) => DateTime(d.year, d.month);

/// Kalender timba bulanan: dari bulan timba pertama (paling jauh
/// [monthsBack] bulan lalu) sampai [monthsAhead] bulan ke depan.
/// Tanpa timba sama sekali: bulan ini + bulan depan saja.
List<TimbaMonth> timbaCalendar({
  required Iterable<DateTime> fills,
  required DateTime now,
  int monthsBack = 5,
  int monthsAhead = 1,
}) {
  final current = _monthOf(now);
  final filled = {for (final f in fills) _monthOf(f.toLocal())};
  final earliest = DateTime(current.year, current.month - monthsBack);
  var start = current;
  for (final m in filled) {
    if (m.isBefore(start)) start = m;
  }
  if (start.isBefore(earliest)) start = earliest;
  final out = <TimbaMonth>[];
  for (var m = start;
      !m.isAfter(DateTime(current.year, current.month + monthsAhead));
      m = DateTime(m.year, m.month + 1)) {
    final TimbaState state;
    if (m.isAfter(current)) {
      state = TimbaState.nanti;
    } else if (m == current) {
      state =
          filled.contains(m) ? TimbaState.sekarangTerisi : TimbaState.sekarang;
    } else {
      state = filled.contains(m) ? TimbaState.terisi : TimbaState.terlewat;
    }
    out.add(TimbaMonth(m, state));
  }
  return out;
}

/// Bulan beruntun yang terisi sampai sekarang. Bulan berjalan yang belum
/// ditimba tidak memutus beruntun (masih bisa diisi).
int timbaStreak(List<TimbaMonth> calendar) {
  var streak = 0;
  for (final m in calendar.reversed) {
    switch (m.state) {
      case TimbaState.nanti || TimbaState.sekarang:
        continue;
      case TimbaState.terisi || TimbaState.sekarangTerisi:
        streak++;
      case TimbaState.terlewat:
        return streak;
    }
  }
  return streak;
}

/// "± 3 tahun 9 bulan" untuk [months] bulan; null bila < 12 bulan.
String? roughDuration(int months) {
  if (months < 12) return null;
  final y = months ~/ 12;
  final m = months % 12;
  return '± $y tahun${m == 0 ? '' : ' $m bulan'}';
}
