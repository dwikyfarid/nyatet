import '../../domain/period_report.dart';
import '../format.dart';

/// Label periode Dashboard / Level drill: `2026`, `Nov 2026`,
/// `23–29 Nov 2026`, `Sab, 28 Nov 2026`.
String periodTitle(PeriodView view, DateTime anchor) {
  final r = PeriodReport.range(view, anchor);
  final s = r.start;
  switch (view) {
    case PeriodView.year:
      return '${s.year}';
    case PeriodView.month:
      return '${kBulanPendek[s.month - 1]} ${s.year}';
    case PeriodView.week:
      final last = DateTime(s.year, s.month, s.day + 6);
      return '${weekRangeLabel(s)} ${last.year}';
    case PeriodView.day:
      return '${kHariPendek[s.weekday - 1]}, ${s.day} ${kBulanPendek[s.month - 1]} '
          '${s.year}';
  }
}

/// `23–29 Nov` / `30 Nov–6 Des` untuk minggu yang mulai [start] (Senin).
String weekRangeLabel(DateTime start) {
  final last = DateTime(start.year, start.month, start.day + 6);
  if (last.month == start.month) {
    return '${start.day}–${last.day} ${kBulanPendek[start.month - 1]}';
  }
  return '${start.day} ${kBulanPendek[start.month - 1]}–'
      '${last.day} ${kBulanPendek[last.month - 1]}';
}

/// Kamis minggu itu menentukan bulan + nomor minggu (gaya ISO 8601, D-58):
/// 23–29 Nov 2026 → (Nov 2026, Mgg 4).
({DateTime month, int week}) weekOfMonth(DateTime anyDay) {
  final s = PeriodReport.range(PeriodView.week, anyDay).start;
  final thu = DateTime(s.year, s.month, s.day + 3);
  return (month: DateTime(thu.year, thu.month), week: (thu.day - 1) ~/ 7 + 1);
}

/// Satu item breadcrumb Level drill.
typedef Crumb = ({String label, PeriodView view, DateTime anchor});

/// Breadcrumb tahun penuh (D-62 butir 3): `2026 › Nov › Mgg 4 · 23–29 Nov`
/// lalu `› 28 Nov` pada tampilan Hari.
List<Crumb> periodCrumbs(PeriodView view, DateTime anchor) {
  final a = PeriodReport.range(PeriodView.day, anchor).start;
  final wk = weekOfMonth(a);
  final month = view == PeriodView.week || view == PeriodView.day
      ? (view == PeriodView.week ? wk.month : DateTime(a.year, a.month))
      : DateTime(a.year, a.month);
  final out = <Crumb>[
    (label: '${month.year}', view: PeriodView.year, anchor: month),
  ];
  if (view == PeriodView.year) return out;
  out.add((
    label: kBulanPendek[month.month - 1],
    view: PeriodView.month,
    anchor: month
  ));
  if (view == PeriodView.month) return out;
  final ws = PeriodReport.range(PeriodView.week, a).start;
  out.add((
    label: 'Mgg ${wk.week} · ${weekRangeLabel(ws)}',
    view: PeriodView.week,
    anchor: a,
  ));
  if (view == PeriodView.week) return out;
  out.add((
    label: '${a.day} ${kBulanPendek[a.month - 1]}',
    view: PeriodView.day,
    anchor: a,
  ));
  return out;
}

/// Geser periode ±[step] (baris `‹ Nov 2026 ›`).
DateTime shiftPeriod(PeriodView view, DateTime anchor, int step) {
  final a = PeriodReport.range(PeriodView.day, anchor).start;
  return switch (view) {
    PeriodView.year => DateTime(a.year + step, a.month, 1),
    PeriodView.month => DateTime(
        a.year,
        a.month + step,
        a.day.clamp(1, DateTime(a.year, a.month + step + 1, 0).day),
      ),
    PeriodView.week => DateTime(a.year, a.month, a.day + 7 * step),
    PeriodView.day => DateTime(a.year, a.month, a.day + step),
  };
}

/// Jangkar turun satu level dari bucket terpilih: Tahun→bulan itu,
/// Bulan→minggu Senin–Minggu yang paling banyak beririsan dengan blok 7 hari,
/// Minggu→hari itu. Null = tidak ada level lebih rendah (Hari).
({PeriodView view, DateTime anchor})? drillDown(
  PeriodView view,
  PeriodBucket bucket,
) {
  final s = bucket.start;
  final days = (bucket.end.difference(s).inHours / 24).round();
  return switch (view) {
    PeriodView.year => (view: PeriodView.month, anchor: s),
    PeriodView.month => (
        view: PeriodView.week,
        anchor: DateTime(s.year, s.month, s.day + days ~/ 2),
      ),
    PeriodView.week => (view: PeriodView.day, anchor: s),
    PeriodView.day => null,
  };
}

/// Nama periode satu bucket: Tahun `Nov 2026`, Bulan `22–28 Nov`,
/// Minggu `Sab, 28 Nov`.
String bucketPeriodLabel(PeriodView view, PeriodBucket b) {
  final s = b.start;
  final last = DateTime(b.end.year, b.end.month, b.end.day - 1);
  switch (view) {
    case PeriodView.year:
      return '${kBulanPendek[s.month - 1]} ${s.year}';
    case PeriodView.month:
      if (last.day == s.day) return '${s.day} ${kBulanPendek[s.month - 1]}';
      return '${s.day}–${last.day} ${kBulanPendek[s.month - 1]}';
    case PeriodView.week:
    case PeriodView.day:
      return '${kHariPendek[s.weekday - 1]}, ${s.day} ${kBulanPendek[s.month - 1]}';
  }
}
