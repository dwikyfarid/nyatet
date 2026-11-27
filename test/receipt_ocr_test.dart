import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/ocr/receipt_parser.dart';
import 'package:nyatet/ocr/receipt_scan.dart';

const _receipt = '''
INDOMARET
Jl. Merdeka 12
Telp 021-123456
12/11/2026
Indomie Goreng   3.500
Air Mineral      5.000
Total 45.800
Terima kasih
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const parser = ReceiptParser();

  test('OCR: total, tanggal, dan nama toko terbaca dari nota', () {
    final scan = parser.parse(_receipt);

    expect(scan.amount.value, '45.800');
    expect(scan.amount.confidence, greaterThanOrEqualTo(0.85));
    expect(scan.date.value, '2026-11-12');
    expect(scan.date.confidence, greaterThanOrEqualTo(0.85));
    expect(scan.merchant.value, 'INDOMARET');
    // Nama toko sengaja berkeyakinan sedang → wajib diperiksa user (D-29).
    expect(scan.merchant.needsReview, isTrue);
  });

  test('OCR: format rupiah Indonesia & desimal terbaca benar', () {
    expect(parser.parse('Total Rp 45.800').amount.value, '45.800');
    expect(parser.parse('GRAND TOTAL 1.234.567').amount.value, '1.234.567');
    expect(parser.parse('Jumlah 45,800.00').amount.value, '45.800');
    expect(parser.parse('TOTAL 1.234.567,89').amount.value, '1.234.568');
  });

  test('OCR: tanggal gaya teks juga dikenali', () {
    final scan = parser.parse('Toko ABC\n5 Nov 2026\nTotal 12.000');
    expect(scan.date.value, '2026-11-05');
  });

  test('OCR: teks kosong bukan nilai palsu', () {
    final scan = parser.parse('   ');
    expect(scan.isEmpty, isTrue);
    expect(scan.amount.value, '');
    expect(scan.amount.confidence, 0);
    expect(scan.reviewFields, hasLength(3));
  });

  test('D-29: field <85% wajib disentuh sebelum simpan', () {
    final draft = OcrDraft(parser.parse(_receipt));

    expect(draft.pendingReview, contains(ReceiptFieldKey.merchant));
    expect(draft.canSave, isFalse, reason: 'masih ada field "periksa"');

    draft.touch(ReceiptFieldKey.merchant);
    expect(draft.pendingReviewCount, 0);
    expect(draft.canSave, isTrue);
  });

  test('D-29: semua field ≥85% → simpan aktif sejak layar tampil', () {
    final scan = parser.parse('TOTAL 45.800\n12/11/2026\nINDOMARET TBK');
    final confident = ReceiptScan(
      rawText: scan.rawText,
      amount: ReceiptField(value: scan.amount.value, confidence: 0.95),
      date: ReceiptField(value: scan.date.value, confidence: 0.95),
      merchant: ReceiptField(value: 'INDOMARET', confidence: 0.9),
    );
    final draft = OcrDraft(confident);
    expect(draft.pendingReviewCount, 0);
    expect(draft.canSave, isTrue, reason: 'tidak boleh buntu seperti cacat v12');
  });

  test('D-29: mengubah nilai menandai field sudah diperiksa', () {
    final draft = OcrDraft(parser.parse(_receipt));
    draft.update(ReceiptFieldKey.merchant, 'Indomaret Merdeka');
    expect(draft.isTouched(ReceiptFieldKey.merchant), isTrue);
    expect(draft.value(ReceiptFieldKey.merchant), 'Indomaret Merdeka');
    expect(draft.pendingReviewCount, 0);
  });

  test('F5: simpan hasil OCR memakai source=ocr dan receipt_url kosong', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final repo = TransactionRepository(db);
    final draft = OcrDraft(parser.parse(_receipt));
    draft.touch(ReceiptFieldKey.merchant);

    final id = await repo.create(
      date: DateTime.parse(draft.value(ReceiptFieldKey.date)),
      type: TransactionType.outFlow,
      amount: draft.amountValue,
      memberEmail: 'bapak@example.com',
      source: TransactionSource.ocr,
      merchant: draft.value(ReceiptFieldKey.merchant),
      // receipt_url tetap kosong sampai upload Drive benar-benar ada.
      receiptUrl: null,
      rawText: draft.scan.rawText,
    );

    final row = await db.transactionById(id);
    expect(row!.source, TransactionSource.ocr);
    expect(row.amount, 45800);
    expect(row.receiptUrl, isNull);
    expect(row.rawText, contains('INDOMARET'));
  });
}
