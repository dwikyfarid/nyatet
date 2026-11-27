import 'receipt_scan.dart';

/// Parser teks OCR → field nota. Sengaja heuristik dan konservatif: keyakinan
/// rendah lebih baik daripada nilai salah yang tampak pasti (D-29).
class ReceiptParser {
  const ReceiptParser();

  ReceiptScan parse(String rawText) {
    final normalized = _normalize(rawText);
    final lines = normalized
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    return ReceiptScan(
      rawText: rawText,
      amount: _amount(lines),
      date: _date(normalized),
      merchant: _merchant(lines),
    );
  }

  String _normalize(String text) => text
      .replaceAll('\r', '')
      // Hanya token "Rp" di depan angka yang dibuang; jangan menyentuh huruf
      // lain (dulu regex ini merusak kata & tanggal).
      .replaceAll(RegExp(r'\brp\.?\s*', caseSensitive: false), '')
      .replaceAll('–', '-');

  ReceiptField _amount(List<String> lines) {
    final keywordHits = <double>[];
    final others = <double>[];
    for (final line in lines) {
      // Baris tanggal/telepon bukan nominal.
      if (RegExp(r'\d{1,2}[/-]\d{1,2}[/-]\d{2,4}').hasMatch(line)) continue;
      final lower = line.toLowerCase();
      final numbers = _numbersIn(line);
      if (numbers.isEmpty) continue;
      final hasTotalKeyword = lower.contains('total') ||
          lower.contains('jumlah') ||
          lower.contains('grand');
      for (final n in numbers) {
        if (n < 100) continue;
        (hasTotalKeyword ? keywordHits : others).add(n);
      }
    }
    if (keywordHits.isNotEmpty) {
      return ReceiptField(
        value: _format(keywordHits.reduce((a, b) => a > b ? a : b)),
        confidence: 0.95,
      );
    }
    if (others.isNotEmpty) {
      // Tanpa kata "total": ambil nominal terbesar tapi minta user memeriksa.
      return ReceiptField(
        value: _format(others.reduce((a, b) => a > b ? a : b)),
        confidence: 0.6,
      );
    }
    return const ReceiptField(value: '', confidence: 0);
  }

  ReceiptField _date(String text) {
    final patterns = <({RegExp re, double confidence})>[
      (
        re: RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{4})\b'),
        confidence: 0.9,
      ),
      (
        re: RegExp(
          r'\b(\d{1,2})\s+(jan|feb|mar|apr|mei|jun|jul|agu|sep|okt|nov|des)[a-z]*\s+(\d{4})\b',
          caseSensitive: false,
        ),
        confidence: 0.85,
      ),
    ];
    for (final p in patterns) {
      final m = p.re.firstMatch(text);
      if (m == null) continue;
      if (m.groupCount == 3 && m.group(2)!.length <= 2) {
        final day = int.parse(m.group(1)!);
        final month = int.parse(m.group(2)!);
        final year = int.parse(m.group(3)!);
        if (day <= 31 && month <= 12) {
          return ReceiptField(
            value: '$year-${_two(month)}-${_two(day)}',
            confidence: p.confidence,
          );
        }
      } else if (m.groupCount == 3) {
        final day = int.parse(m.group(1)!);
        final month = _monthNumber(m.group(2)!);
        final year = int.parse(m.group(3)!);
        if (month != null && day <= 31) {
          return ReceiptField(
            value: '$year-${_two(month)}-${_two(day)}',
            confidence: p.confidence,
          );
        }
      }
    }
    return const ReceiptField(value: '', confidence: 0);
  }

  ReceiptField _merchant(List<String> lines) {
    for (final line in lines.take(6)) {
      final lower = line.toLowerCase();
      if (RegExp(r'^\d').hasMatch(line)) continue;
      if (lower.contains('jl.') ||
          lower.contains('npwp') ||
          lower.contains('telp') ||
          lower.contains('thank')) {
        continue;
      }
      final letters = line.replaceAll(RegExp(r'[^A-Za-z ]'), '');
      if (letters.trim().length < 3) continue;
      // Nama toko biasanya baris pertama yang berisi huruf; keyakinan sedang
      // supaya user tetap memeriksanya.
      return ReceiptField(value: line, confidence: 0.75);
    }
    return const ReceiptField(value: '', confidence: 0);
  }

  List<double> _numbersIn(String line) {
    final matches = RegExp(r'\d[\d.,]*').allMatches(line);
    final out = <double>[];
    for (final m in matches) {
      final raw = m.group(0)!;
      final parsed = _parseRupiah(raw);
      if (parsed != null) out.add(parsed);
    }
    return out;
  }

  /// "45.800", "45,800.00", "45800", "1.234.567,89" → 45800 / 45800 / 45800 /
  /// 1234567.89. Aturan: pemisah terakhir dengan 2 digit = desimal.
  double? _parseRupiah(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return null;
    final lastDot = text.lastIndexOf('.');
    final lastComma = text.lastIndexOf(',');
    final lastSep = lastDot > lastComma ? lastDot : lastComma;
    if (lastSep >= 0 && text.length - lastSep - 1 == 2) {
      final intPart = text.substring(0, lastSep).replaceAll(RegExp(r'[.,]'), '');
      final decPart = text.substring(lastSep + 1);
      return double.tryParse('$intPart.$decPart');
    }
    text = text.replaceAll(RegExp(r'[.,]'), '');
    return double.tryParse(text);
  }

  String _format(double value) {
    final rounded = value.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < rounded.length; i++) {
      if (i > 0 && (rounded.length - i) % 3 == 0) buffer.write('.');
      buffer.write(rounded[i]);
    }
    return buffer.toString();
  }

  String _two(int v) => v.toString().padLeft(2, '0');

  int? _monthNumber(String text) {
    const map = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'mei': 5, 'may': 5,
      'jun': 6, 'jul': 7, 'agu': 8, 'aug': 8, 'sep': 9, 'okt': 10,
      'oct': 10, 'nov': 11, 'des': 12, 'dec': 12,
    };
    return map[text.toLowerCase().substring(0, 3)];
  }
}
