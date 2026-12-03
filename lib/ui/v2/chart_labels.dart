import '../../domain/period_report.dart';
import '../format.dart';

/// Baris angka di bawah chart: `22–28 Nov  ▲ 5.900.000 · ▼ 2.550.000 ·
/// +3.350.000`; balance negatif `▼ −900.000` (merah di layar).
({String period, String values, String balance, bool negative, String text})
    chartLabelRow(PeriodView view, PeriodBucket b) {
  final period = bucketPeriodLabel(view, b);
  final keluar = b.terpakai + b.disisihkan;
  final bal = b.balance;
  final negative = bal < 0;
  final balance = negative
      ? '▼ −${plainNumber(bal.abs())}'
      : bal == 0
          ? '0'
          : '+${plainNumber(bal)}';
  final head = '▲ ${plainNumber(b.masuk)} · ▼ ${plainNumber(keluar)} · ';
  return (
    period: period,
    values: '$head$balance',
    balance: balance,
    negative: negative,
    text: '$period  $head$balance',
  );
}

/// `5.900.000` — rupiah lengkap tanpa `Rp` (baris angka chart).
String plainNumber(double v) => formatRupiah(v.abs()).replaceFirst('Rp ', '');

const _bulan = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const _hari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

/// Nama periode satu bucket: Tahun `Nov 2026`, Bulan `22–28 Nov`,
/// Minggu `Sab, 28 Nov`.
String bucketPeriodLabel(PeriodView view, PeriodBucket b) {
  final s = b.start;
  final last = DateTime(b.end.year, b.end.month, b.end.day - 1);
  switch (view) {
    case PeriodView.year:
      return '${_bulan[s.month - 1]} ${s.year}';
    case PeriodView.month:
      if (last.day == s.day) return '${s.day} ${_bulan[s.month - 1]}';
      return '${s.day}–${last.day} ${_bulan[s.month - 1]}';
    case PeriodView.week:
    case PeriodView.day:
      return '${_hari[s.weekday - 1]}, ${s.day} ${_bulan[s.month - 1]}';
  }
}

/// Nominal ringkas chart: `5,9 jt`, `3,35 jt`, `900 rb`, `0`, dengan `−`
/// untuk negatif dan `+` bila [signed].
String chartCompact(double v, {bool signed = false}) {
  final abs = v.abs();
  final sign = v < 0 ? '−' : (signed && v > 0 ? '+' : '');
  String trim(double x) {
    var t = x.toStringAsFixed(2);
    t = t.replaceFirst(RegExp(r'\.?0+$'), '');
    return t.replaceAll('.', ',');
  }

  if (abs >= 1000000) return '$sign${trim(abs / 1000000)} jt';
  if (abs >= 1000) return '$sign${(abs / 1000).round()} rb';
  return '$sign${abs.round()}';
}
