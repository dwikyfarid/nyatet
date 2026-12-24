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

/// Ritme timba Wishlist. Disimpan sebagai [code] di kolom `goals.rhythm`.
enum TimbaRhythm {
  daily('daily', 'hari', 'Harian'),
  weekly('weekly', 'minggu', 'Mingguan'),
  monthly('monthly', 'bulan', 'Bulanan');

  const TimbaRhythm(this.code, this.unit, this.label);

  final String code;

  /// Satuan untuk teks: "per hari", "12 minggu lagi".
  final String unit;

  /// Label pilihan di form.
  final String label;

  static TimbaRhythm parse(String? code) => values.firstWhere(
        (r) => r.code == code,
        orElse: () => TimbaRhythm.monthly,
      );

  /// Rata-rata periode per bulan (hari: 365/12, minggu: 52/12).
  double get perMonth => switch (this) {
        TimbaRhythm.daily => 365 / 12,
        TimbaRhythm.weekly => 52 / 12,
        TimbaRhythm.monthly => 1,
      };

  /// Padanan per bulan dari nominal per ritme (dibulatkan ke atas, rupiah).
  double monthlyEquivalent(double amount) =>
      amount <= 0 ? 0 : (amount * perMonth).ceilToDouble();
}

/// Hitung mundur impian: berapa [count] periode ritme lagi.
class TimbaCountdown {
  const TimbaCountdown(this.count, this.rhythm);

  final int count;
  final TimbaRhythm rhythm;

  /// Perkiraan dalam bulan, untuk [roughDuration].
  int get approxMonths => (count / rhythm.perMonth).ceil();

  /// Bulan tercapainya, dihitung dari [now].
  DateTime finishMonth(DateTime now) => switch (rhythm) {
        TimbaRhythm.daily => _monthOf(now.add(Duration(days: count))),
        TimbaRhythm.weekly => _monthOf(now.add(Duration(days: 7 * count))),
        TimbaRhythm.monthly => DateTime(now.year, now.month + count),
      };

  /// "12 minggu lagi (± 1 tahun 2 bulan)".
  String get text {
    final rough = roughDuration(approxMonths);
    return '$count ${rhythm.unit} lagi${rough == null ? '' : ' ($rough)'}';
  }
}

/// Hitung mundur dari sisa harga. Nominal per ritme ≤ 0 → null.
/// [rhythmAmount] 0 pada ritme bulanan memakai [monthlyAllocation]
/// (baris lama sebelum kolom ritme ada).
TimbaCountdown? timbaCountdown({
  required double remaining,
  required TimbaRhythm rhythm,
  required double rhythmAmount,
  required double monthlyAllocation,
}) {
  final perPeriod =
      rhythmAmount > 0 ? rhythmAmount : monthlyAllocation / rhythm.perMonth;
  if (perPeriod <= 0) return null;
  return TimbaCountdown((remaining / perPeriod).ceil(), rhythm);
}

/// Kebalikan [TimbaCountdown.finishMonth]: nominal sekali timba supaya
/// [remaining] lunas paling lambat akhir bulan [target]. Dibulatkan ke atas
/// ke ribuan.
double timbaAmountFor({
  required double remaining,
  required TimbaRhythm rhythm,
  required DateTime target,
  required DateTime now,
}) {
  final days = DateTime(target.year, target.month + 1).difference(now).inDays;
  final periods = switch (rhythm) {
    TimbaRhythm.daily => days,
    TimbaRhythm.weekly => days ~/ 7,
    TimbaRhythm.monthly =>
      (target.year - now.year) * 12 + target.month - now.month,
  };
  final each = remaining / (periods < 1 ? 1 : periods);
  return (each / 1000).ceil() * 1000;
}
