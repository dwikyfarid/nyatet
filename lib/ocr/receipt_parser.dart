import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'ocr_models.dart';

/// Satu baris nota setelah potongan OCR yang sejajar digabung kiri→kanan.
class ReceiptRow {
  const ReceiptRow(this.text, this.box, {this.confidence});

  final String text;
  final Rect box;

  /// D-79: keyakinan OCR baris ini (0..1, dari engine). `null` = engine
  /// tidak memberi keyakinan (mis. fallback) — tidak dikunci, tapi dicatat.
  final double? confidence;

  @override
  String toString() => 'ReceiptRow($text)';
}

/// Satu item belanja yang terbaca (nama + harga).
class ReceiptItem {
  const ReceiptItem(this.name, this.amount);
  final String name;
  final int amount;

  @override
  String toString() => '$name = $amount';
}

/// Hasil tebakan isi nota. Field null = tidak terbaca (UI menandai amber).
class ParsedReceipt {
  const ParsedReceipt({
    required this.rows,
    this.amount,
    this.amountRow,
    this.date,
    this.dateRow,
    this.merchant,
    this.merchantRow,
    this.items = const [],
  });

  final List<ReceiptRow> rows;
  final int? amount;
  final ReceiptRow? amountRow;
  final DateTime? date;
  final ReceiptRow? dateRow;
  final String? merchant;
  final ReceiptRow? merchantRow;
  final List<ReceiptItem> items;
}

/// Pembaca nota belanja Indonesia dari teks OCR. Murni Dart, tanpa I/O, jadi
/// bisa diuji tanpa perangkat.
class ReceiptParser {
  const ReceiptParser({DateTime Function()? clock}) : _clock = clock;

  final DateTime Function()? _clock;

  ParsedReceipt parse(List<OcrLine> lines) {
    final rows = groupRows(lines);
    final amount = _findAmount(rows);
    final date = _findDate(rows);
    final merchant = _findMerchant(rows, dateRow: date?.$2);
    final items = _findItems(
      rows,
      start: merchant?.$2,
      end: amount?.$2,
    );
    return ParsedReceipt(
      rows: rows,
      amount: amount?.$1,
      amountRow: amount?.$2,
      date: date?.$1,
      dateRow: date?.$2,
      merchant: merchant?.$1,
      merchantRow: merchant?.$2,
      items: items,
    );
  }

  // ---------------------------------------------------------------------
  // Baris
  // ---------------------------------------------------------------------

  /// Gabungkan potongan yang tingginya sejajar menjadi satu baris. PP-OCR
  /// sering memotong `TOTAL ..... 87.000` menjadi dua kotak terpisah.
  static List<ReceiptRow> groupRows(List<OcrLine> lines) {
    final items = lines.where((l) => l.text.trim().isNotEmpty).toList()
      ..sort((a, b) => a.box.center.dy.compareTo(b.box.center.dy));
    final groups = <List<OcrLine>>[];
    for (final line in items) {
      List<OcrLine>? target;
      for (final g in groups.reversed.take(3)) {
        final ref = g.first.box;
        final overlap = math.min(ref.bottom, line.box.bottom) -
            math.max(ref.top, line.box.top);
        final minH = math.min(ref.height, line.box.height);
        if (minH > 0 && overlap >= minH * 0.5) {
          target = g;
          break;
        }
      }
      if (target == null) {
        groups.add([line]);
      } else {
        target.add(line);
      }
    }
    return [
      for (final g in groups)
        () {
          g.sort((a, b) => a.box.left.compareTo(b.box.left));
          final text = g.map((l) => l.text.trim()).join(' ');
          final box =
              g.map((l) => l.box).reduce((a, b) => a.expandToInclude(b));
          // Keyakinan baris = yang terendah di grup (konservatif, D-79).
          final confidences =
              g.map((l) => l.confidence).whereType<double>().toList();
          return ReceiptRow(
            text,
            box,
            confidence: confidences.isEmpty
                ? null
                : confidences.reduce((a, b) => a < b ? a : b),
          );
        }(),
    ];
  }

  // ---------------------------------------------------------------------
  // Nominal
  // ---------------------------------------------------------------------

  static final _amountPattern = RegExp(
    r'(?:rp\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d{4,9}(?:[.,]\d{2})?)(?!\d)',
    caseSensitive: false,
  );

  /// Kata kunci total, urut dari paling meyakinkan.
  static const _totalKeywords = [
    'grand total',
    'total bayar',
    'total belanja',
    'total harga',
    'total tagihan',
    'total pembayaran',
    'jumlah bayar',
    'jumlah',
    'tagihan',
    'total',
    'netto',
    'amount',
  ];

  /// Baris yang mengandung kata ini bukan total transaksi.
  static const _notTotal = [
    'tunai',
    'cash',
    'kembali',
    'change',
    'subtotal',
    'sub total',
    'diskon',
    'discount',
    'hemat',
    'ppn',
    'pajak',
    'tax',
    'item',
    'qty',
    'kartu',
    'debit',
    'poin',
    'point',
  ];

  /// Semua angka uang di [text], dalam rupiah bulat.
  static List<int> amountsIn(String text) {
    final result = <int>[];
    for (final m in _amountPattern.allMatches(text)) {
      final v = parseAmount(m.group(1)!);
      if (v != null && v > 0) result.add(v);
    }
    return result;
  }

  /// `87.000` / `87,000` / `87.000,00` / `87000` → 87000.
  static int? parseAmount(String raw) {
    var s = raw.trim();
    // Desimal 2 digit di akhir (",00" / ".00") dibuang.
    final dec = RegExp(r'[.,]\d{2}$');
    if (dec.hasMatch(s) &&
        RegExp(r'[.,]\d{3}[.,]\d{2}$|^\d+[.,]\d{2}$').hasMatch(s)) {
      s = s.substring(0, s.length - 3);
    }
    s = s.replaceAll(RegExp(r'[.,]'), '');
    return int.tryParse(s);
  }

  (int, ReceiptRow)? _findAmount(List<ReceiptRow> rows) {
    for (final keyword in _totalKeywords) {
      for (var i = rows.length - 1; i >= 0; i--) {
        final lower = rows[i].text.toLowerCase();
        if (!_containsWord(lower, keyword)) continue;
        if (_notTotal
            .any((w) => _containsWord(lower, w) && !keyword.contains(w))) {
          continue;
        }
        final here = amountsIn(_afterKeyword(rows[i].text, keyword));
        if (here.isNotEmpty) return (here.last, rows[i]);
        // Angka kadang terbaca di baris berikutnya.
        if (i + 1 < rows.length) {
          final next = rows[i + 1];
          final nextLower = next.text.toLowerCase();
          if (!_notTotal.any((w) => _containsWord(nextLower, w))) {
            final below = amountsIn(next.text);
            if (below.isNotEmpty && !RegExp('[a-z]{3,}').hasMatch(nextLower)) {
              return (below.last, rows[i]);
            }
          }
        }
      }
    }
    return null;
  }

  static String _afterKeyword(String text, String keyword) {
    final idx = text.toLowerCase().indexOf(keyword);
    return idx < 0 ? text : text.substring(idx + keyword.length);
  }

  static bool _containsWord(String haystack, String word) {
    return RegExp('(^|[^a-z])${RegExp.escape(word)}(\$|[^a-z])')
        .hasMatch(haystack);
  }

  // ---------------------------------------------------------------------
  // Tanggal
  // ---------------------------------------------------------------------

  static const _monthNames = {
    'jan': 1,
    'januari': 1,
    'january': 1,
    'feb': 2,
    'februari': 2,
    'february': 2,
    'peb': 2,
    'mar': 3,
    'maret': 3,
    'march': 3,
    'apr': 4,
    'april': 4,
    'mei': 5,
    'may': 5,
    'jun': 6,
    'juni': 6,
    'june': 6,
    'jul': 7,
    'juli': 7,
    'july': 7,
    'agu': 8,
    'agt': 8,
    'agus': 8,
    'agustus': 8,
    'aug': 8,
    'august': 8,
    'sep': 9,
    'sept': 9,
    'september': 9,
    'okt': 10,
    'oktober': 10,
    'oct': 10,
    'october': 10,
    'nov': 11,
    'nopember': 11,
    'november': 11,
    'des': 12,
    'desember': 12,
    'dec': 12,
    'december': 12,
  };

  static final _numericDate =
      RegExp(r'(?<!\d)(\d{1,4})[./-](\d{1,2})[./-](\d{2,4})(?!\d)');
  static final _textDate = RegExp(
      r'(?<!\d)(\d{1,2})[\s\-/.]*([a-z]{3,9})[\s\-/.,]*(\d{2,4})(?!\d)',
      caseSensitive: false);
  static final _time =
      RegExp(r'(?<!\d)([01]?\d|2[0-3])[:.]([0-5]\d)(?::([0-5]\d))?(?!\d)');

  (DateTime, ReceiptRow)? _findDate(List<ReceiptRow> rows) {
    final now = (_clock ?? DateTime.now)();
    for (var i = 0; i < rows.length; i++) {
      final text = rows[i].text;
      final date = _parseDate(text);
      if (date == null) continue;
      if (date.isAfter(now.add(const Duration(days: 1))) ||
          date.isBefore(DateTime(now.year - 5))) {
        continue;
      }
      // Jam bisa di baris yang sama atau baris sesudahnya.
      final withoutDate =
          text.replaceFirst(_numericDate, ' ').replaceFirst(_textDate, ' ');
      var time = _time.firstMatch(withoutDate);
      if (time == null &&
          i + 1 < rows.length &&
          _parseDate(rows[i + 1].text) == null) {
        final next = rows[i + 1].text;
        if (amountsIn(next).isEmpty) time = _time.firstMatch(next);
      }
      final full = time == null
          ? date
          : DateTime(date.year, date.month, date.day, int.parse(time.group(1)!),
              int.parse(time.group(2)!));
      return (full, rows[i]);
    }
    return null;
  }

  /// Tanggal (+ jam bila ada) dari satu potong teks, mis. `28.11.26 08:12`.
  static DateTime? dateTimeIn(String text) {
    final date = _parseDate(text);
    if (date == null) return null;
    final rest =
        text.replaceFirst(_numericDate, ' ').replaceFirst(_textDate, ' ');
    final t = _time.firstMatch(rest);
    if (t == null) return date;
    return DateTime(date.year, date.month, date.day, int.parse(t.group(1)!),
        int.parse(t.group(2)!));
  }

  static DateTime? _parseDate(String text) {
    final n = _numericDate.firstMatch(text);
    if (n != null) {
      final a = int.parse(n.group(1)!);
      final b = int.parse(n.group(2)!);
      final c = int.parse(n.group(3)!);
      if (n.group(1)!.length == 4) return _validDate(a, b, c); // yyyy-mm-dd
      return _validDate(_fullYear(c), b, a); // dd-mm-yy(yy)
    }
    final t = _textDate.firstMatch(text);
    if (t != null) {
      final month = _monthNames[t.group(2)!.toLowerCase()];
      if (month != null) {
        return _validDate(
            _fullYear(int.parse(t.group(3)!)), month, int.parse(t.group(1)!));
      }
    }
    return null;
  }

  static int _fullYear(int y) => y < 100 ? 2000 + y : y;

  static DateTime? _validDate(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final dt = DateTime(y, m, d);
    return dt.month == m ? dt : null;
  }

  // ---------------------------------------------------------------------
  // Merchant
  // ---------------------------------------------------------------------

  static const _merchantSkip = [
    'struk',
    'nota',
    'receipt',
    'invoice',
    'kasir',
    'cashier',
    'selamat datang',
    'welcome',
    'npwp',
    'telp',
    'tel',
  ];

  (String, ReceiptRow)? _findMerchant(List<ReceiptRow> rows,
      {ReceiptRow? dateRow}) {
    for (final row in rows.take(6)) {
      if (identical(row, dateRow)) continue;
      final text = row.text.trim();
      final letters = RegExp('[A-Za-z]').allMatches(text).length;
      if (letters < 3) continue;
      if (letters < text.replaceAll(' ', '').length * 0.5) continue;
      final lower = text.toLowerCase();
      if (_merchantSkip.any((w) => _containsWord(lower, w))) continue;
      if (_parseDate(text) != null) continue;
      return (_titleCase(text), row);
    }
    return null;
  }

  static String _titleCase(String s) {
    final cleaned = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    final isUpper = cleaned == cleaned.toUpperCase();
    if (!isUpper) return cleaned;
    return cleaned
        .split(' ')
        .map((w) => w.length <= 1 ? w : w[0] + w.substring(1).toLowerCase())
        .join(' ');
  }

  // ---------------------------------------------------------------------
  // Item
  // ---------------------------------------------------------------------

  List<ReceiptItem> _findItems(List<ReceiptRow> rows,
      {ReceiptRow? start, ReceiptRow? end}) {
    var from = start == null ? 0 : rows.indexOf(start) + 1;
    var to = end == null ? rows.length : rows.indexOf(end);
    if (from < 0) from = 0;
    if (to < from) to = rows.length;
    final items = <ReceiptItem>[];
    for (final row in rows.sublist(from, to)) {
      final lower = row.text.toLowerCase();
      if (_totalKeywords.any((k) => _containsWord(lower, k))) continue;
      if (_notTotal.any((w) => _containsWord(lower, w))) continue;
      if (_parseDate(row.text) != null) continue;
      final amounts = amountsIn(row.text);
      if (amounts.isEmpty) continue;
      // Nama = teks sebelum angka harga terakhir, tanpa titik pengisi.
      final last = _amountPattern.allMatches(row.text).last;
      final name = row.text
          .substring(0, last.start)
          .replaceAll(RegExp(r'[.\s:x@]+$', caseSensitive: false), '')
          .trim();
      if (name.length < 2) continue;
      items.add(ReceiptItem(name, amounts.last));
    }
    return items;
  }
}
