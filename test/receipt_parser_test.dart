import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/ocr/ocr_models.dart';
import 'package:nyatet/ocr/receipt_parser.dart';

/// Satu baris per entri, tinggi 20px, berurutan ke bawah (gaya ML Kit).
List<OcrLine> linesOf(List<String> texts) => [
      for (var i = 0; i < texts.length; i++)
        OcrLine(text: texts[i], box: Rect.fromLTWH(10, i * 30.0, 300, 20)),
    ];

void main() {
  final parser = ReceiptParser(clock: () => DateTime(2026, 12, 3, 9));

  test('nota mockup: total, tanggal, merchant, item', () {
    final r = parser.parse(linesOf([
      'INDOMARET CEMPAKA',
      '28.11.26 08:12',
      'AQUA 600ML ..... 3.500',
      'ROTI TAWAR .... 18.000',
      'TELUR 1KG ..... 28.500',
      'MINYAK 1L ..... 37.000',
      'TOTAL ........ 87.000',
      'TUNAI ....... 100.000',
      'KEMBALI ...... 13.000',
    ]));
    expect(r.amount, 87000);
    expect(r.amountRow!.text, contains('TOTAL'));
    expect(r.date, DateTime(2026, 11, 28, 8, 12));
    expect(r.merchant, 'Indomaret Cempaka');
    expect(r.items.map((i) => i.amount), [3500, 18000, 28500, 37000]);
    expect(r.items.first.name, 'AQUA 600ML');
  });

  test('PP-OCR memotong TOTAL dan angka jadi dua kotak sejajar', () {
    final r = parser.parse([
      const OcrLine(text: 'ALFAMART', box: Rect.fromLTWH(10, 0, 120, 20)),
      const OcrLine(text: '87.000', box: Rect.fromLTWH(220, 101, 80, 18)),
      const OcrLine(text: 'TOTAL', box: Rect.fromLTWH(10, 100, 60, 20)),
      const OcrLine(text: 'TUNAI', box: Rect.fromLTWH(10, 130, 60, 20)),
      const OcrLine(text: '100.000', box: Rect.fromLTWH(220, 131, 80, 18)),
    ]);
    expect(r.amount, 87000);
    expect(r.rows[1].text, 'TOTAL 87.000');
  });

  test('GRAND TOTAL menang atas SUBTOTAL dan PPN', () {
    final r = parser.parse(linesOf([
      'KOPI KENANGAN',
      'Subtotal Rp 50.000',
      'PPN 11% Rp 5.500',
      'Grand Total Rp 55.500',
      'Cash Rp 60.000',
    ]));
    expect(r.amount, 55500);
  });

  test('angka total di baris berikutnya', () {
    final r = parser.parse(
        linesOf(['TOKO MAJU', 'TOTAL BELANJA', 'Rp125.000', 'TUNAI 150.000']));
    expect(r.amount, 125000);
  });

  test('desimal ,00 dan pemisah koma', () {
    expect(ReceiptParser.parseAmount('87.000,00'), 87000);
    expect(ReceiptParser.parseAmount('1,250,000'), 1250000);
    expect(ReceiptParser.parseAmount('45800.00'), 45800);
    expect(ReceiptParser.parseAmount('1.250.000'), 1250000);
  });

  test('TOTAL ITEM bukan nominal', () {
    final r = parser.parse(linesOf(['WARUNG', 'TOTAL ITEM 4', 'TOTAL 23.000']));
    expect(r.amount, 23000);
  });

  test('tanggal teks bulan Indonesia + jam di baris berikut', () {
    final r = parser.parse(linesOf(
        ['RM PADANG SEDERHANA', '1 Des 2026', '12:30', 'Jumlah 64.000']));
    expect(r.date, DateTime(2026, 12, 1, 12, 30));
    expect(r.merchant, 'Rm Padang Sederhana');
  });

  test('tanggal yyyy-mm-dd dan dd/mm/yyyy', () {
    expect(ReceiptParser.dateTimeIn('2026-11-30 19:05:11'),
        DateTime(2026, 11, 30, 19, 5));
    expect(ReceiptParser.dateTimeIn('Tgl: 05/11/2026'), DateTime(2026, 11, 5));
  });

  test('tanggal di masa depan diabaikan', () {
    final r = parser.parse(linesOf(['TOKO', '28.12.27', 'TOTAL 10.000']));
    expect(r.date, isNull);
  });

  test('tidak ada total → null (UI menandai amber)', () {
    final r = parser.parse(linesOf(['FOTO BURAM', 'abc']));
    expect(r.amount, isNull);
    expect(r.date, isNull);
  });

  test('merchant melewati judul STRUK', () {
    final r =
        parser.parse(linesOf(['STRUK BELANJA', 'SUPERINDO', 'TOTAL 5.000']));
    expect(r.merchant, 'Superindo');
  });
}
