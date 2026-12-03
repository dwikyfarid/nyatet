import '../data/database/app_database.dart';
import 'access_policy.dart';
import 'report_service.dart';

/// Skala periode Dashboard (D-58/D-71).
enum PeriodView { year, month, week, day }

/// Pengelompokan daftar "Lihat per" (D-61).
enum LihatPer { anggota, kategori, pemasukan, pengeluaran, arusKas }

/// Satu batang chart. `end` eksklusif (awal bucket berikutnya).
class PeriodBucket {
  const PeriodBucket({
    required this.label,
    required this.start,
    required this.end,
    required this.masuk,
    required this.terpakai,
    required this.disisihkan,
    required this.txCount,
    required this.isFuture,
  });

  final String label;
  final DateTime start;
  final DateTime end;
  final double masuk;
  final double terpakai;
  final double disisihkan;

  /// Jumlah transaksi yang masuk keranjang (transfer tidak dihitung).
  final int txCount;

  /// Bucket yang awalnya setelah "sekarang" — hanya penanda tampilan; angka
  /// tetap berisi transaksi bertanggal di dalamnya (bisa 0).
  final bool isFuture;

  double get balance => masuk - terpakai - disisihkan;
}

/// Empat keranjang periode + periode sebelumnya untuk baris pembanding.
class PeriodTotals {
  const PeriodTotals({
    required this.start,
    required this.end,
    required this.previousStart,
    required this.current,
    required this.previous,
  });

  /// `[start, end)` periode terpilih dan `previousStart` awal periode lalu.
  final DateTime start;
  final DateTime end;
  final DateTime previousStart;
  final CashSummary current;
  final CashSummary previous;
}

/// Agregasi periode Dashboard di atas [ReportService] (klasifikasi D-17,
/// AccessPolicy, dan soft delete dipakai bersama, bukan diduplikasi).
class PeriodReport {
  PeriodReport(this._reports, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final ReportService _reports;
  final DateTime Function() _now;

  static const _tahun = [
    'J',
    'F',
    'M',
    'A',
    'M',
    'J',
    'J',
    'A',
    'S',
    'O',
    'N',
    'D'
  ];
  static const _hari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  /// Rentang `[start, end)` periode yang memuat [anchor] (waktu lokal).
  static ({DateTime start, DateTime end}) range(
      PeriodView view, DateTime anchor) {
    final a = anchor.toLocal();
    switch (view) {
      case PeriodView.year:
        return (start: DateTime(a.year), end: DateTime(a.year + 1));
      case PeriodView.month:
        return (
          start: DateTime(a.year, a.month),
          end: DateTime(a.year, a.month + 1)
        );
      case PeriodView.week:
        final s = DateTime(a.year, a.month, a.day - (a.weekday - 1));
        return (start: s, end: DateTime(s.year, s.month, s.day + 7));
      case PeriodView.day:
        return (
          start: DateTime(a.year, a.month, a.day),
          end: DateTime(a.year, a.month, a.day + 1),
        );
    }
  }

  /// Awal periode sebelumnya (tahun/bulan/minggu/hari).
  static DateTime previousStart(PeriodView view, DateTime anchor) {
    final s = range(view, anchor).start;
    return switch (view) {
      PeriodView.year => DateTime(s.year - 1),
      PeriodView.month => DateTime(s.year, s.month - 1),
      PeriodView.week => DateTime(s.year, s.month, s.day - 7),
      PeriodView.day => DateTime(s.year, s.month, s.day - 1),
    };
  }

  List<({String label, DateTime start, DateTime end})> _slots(
    PeriodView view,
    DateTime anchor,
  ) {
    final r = range(view, anchor);
    switch (view) {
      case PeriodView.year:
        return [
          for (var m = 0; m < 12; m++)
            (
              label: _tahun[m],
              start: DateTime(r.start.year, m + 1),
              end: DateTime(r.start.year, m + 2),
            ),
        ];
      case PeriodView.month:
        final days = DateTime(r.start.year, r.start.month + 1, 0).day;
        final n = (days / 7).ceil();
        return [
          for (var i = 0; i < n; i++)
            (
              label: 'Mg${i + 1}',
              start: DateTime(r.start.year, r.start.month, 1 + i * 7),
              end: i == n - 1
                  ? r.end
                  : DateTime(r.start.year, r.start.month, 1 + (i + 1) * 7),
            ),
        ];
      case PeriodView.week:
        return [
          for (var i = 0; i < 7; i++)
            (
              label: _hari[i],
              start: DateTime(r.start.year, r.start.month, r.start.day + i),
              end: DateTime(r.start.year, r.start.month, r.start.day + i + 1),
            ),
        ];
      case PeriodView.day:
        return const [];
    }
  }

  /// Bucket chart; kosong untuk [PeriodView.day] (D-71, hanya daftar).
  Future<List<PeriodBucket>> buckets(
    AccessPolicy policy,
    PeriodView view,
    DateTime anchor,
  ) async {
    final slots = _slots(view, anchor);
    if (slots.isEmpty) return const [];
    final rows =
        await _reports.rangeRows(policy, slots.first.start, slots.last.end);
    final now = _now();
    return [
      for (final s in slots)
        _bucket(
          s,
          s.start.isAfter(now),
          rows.where((t) {
            final d = t.date.toLocal();
            return !d.isBefore(s.start) && d.isBefore(s.end);
          }),
        ),
    ];
  }

  PeriodBucket _bucket(
    ({String label, DateTime start, DateTime end}) s,
    bool future,
    Iterable<Transaction> rows,
  ) {
    // Transaksi selalu masuk bucket tanggalnya, termasuk bertanggal masa
    // depan; `isFuture` hanya penanda tampilan. Σ bucket = total periode.
    final c = ReportService.summarize(rows);
    return PeriodBucket(
      label: s.label,
      start: s.start,
      end: s.end,
      masuk: c.masuk,
      terpakai: c.terpakai,
      disisihkan: c.disisihkan,
      txCount: rows.where((t) => basketOf(t.type) != null).length,
      isFuture: future,
    );
  }

  /// Empat keranjang periode terpilih + periode sebelumnya.
  Future<PeriodTotals> totals(
    AccessPolicy policy,
    PeriodView view,
    DateTime anchor,
  ) async {
    final r = range(view, anchor);
    final ps = previousStart(view, anchor);
    final pr = range(view, ps);
    final cur = await _reports.rangeRows(policy, r.start, r.end);
    final prev = await _reports.rangeRows(policy, pr.start, pr.end);
    return PeriodTotals(
      start: r.start,
      end: r.end,
      previousStart: ps,
      current: ReportService.summarize(cur),
      previous: ReportService.summarize(prev),
    );
  }

  /// Transaksi satu hari, urut jam naik (tampilan Hari, D-71).
  Future<List<Transaction>> dayTransactions(AccessPolicy policy, DateTime day) {
    final r = range(PeriodView.day, day);
    return _reports.rangeRows(policy, r.start, r.end);
  }

  /// Daftar "Lihat per". Anggota/Kategori memeringkat pengeluaran (Terpakai);
  /// Pemasukan/Pengeluaran = per kategori pada keranjang Masuk/Terpakai;
  /// Arus kas = empat keranjang sebagai empat baris.
  Future<List<GroupTotal>> groupBy(
    AccessPolicy policy,
    PeriodView view,
    DateTime anchor,
    LihatPer per,
  ) async {
    final r = range(view, anchor);
    final rows = await _reports.rangeRows(policy, r.start, r.end);
    Iterable<Transaction> only(Basket b) =>
        rows.where((t) => basketOf(t.type) == b);
    switch (per) {
      case LihatPer.anggota:
        return _reports.groupByMember(only(Basket.terpakai));
      case LihatPer.kategori:
      case LihatPer.pengeluaran:
        return _reports.groupByCategory(only(Basket.terpakai));
      case LihatPer.pemasukan:
        return _reports.groupByCategory(only(Basket.masuk));
      case LihatPer.arusKas:
        final c = ReportService.summarize(rows);
        int n(Basket b) => only(b).length;
        return [
          GroupTotal(
              id: 'masuk',
              label: 'Masuk',
              total: c.masuk,
              count: n(Basket.masuk)),
          GroupTotal(
              id: 'terpakai',
              label: 'Terpakai',
              total: c.terpakai,
              count: n(Basket.terpakai)),
          GroupTotal(
              id: 'disisihkan',
              label: 'Disisihkan',
              total: c.disisihkan,
              count: n(Basket.disisihkan)),
          GroupTotal(
            id: 'sisa',
            label: 'Sisa kas',
            total: c.sisaKas,
            count: n(Basket.masuk) + n(Basket.terpakai) + n(Basket.disisihkan),
          ),
        ];
    }
  }
}
