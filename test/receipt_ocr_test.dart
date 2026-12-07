import 'dart:io';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/domain/transaction_service.dart';
import 'package:nyatet/ocr/fallback_ocr_engine.dart';
import 'package:nyatet/ocr/ocr_models.dart';
import 'package:nyatet/ocr/receipt_parser.dart';
import 'package:nyatet/ocr/receipt_scan_service.dart';

class _FakeEngine implements OcrEngine {
  _FakeEngine(this.name, {this.lines = const [], this.fail = false});
  @override
  final String name;
  final List<OcrLine> lines;
  final bool fail;
  int calls = 0;

  @override
  Future<OcrResult> recognize(String imagePath) async {
    calls++;
    if (fail) throw StateError('native gagal');
    return OcrResult(lines: lines, engine: name);
  }

  @override
  Future<void> dispose() async {}
}

const _total = OcrLine(text: 'TOTAL 87.000', box: Rect.fromLTWH(0, 0, 100, 20));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FallbackOcrEngine', () {
    test('PP-OCR berhasil → ML Kit tidak dipanggil', () async {
      final pp = _FakeEngine('pp-ocr', lines: [_total]);
      final ml = _FakeEngine('ml-kit', lines: [_total]);
      final r = await FallbackOcrEngine(primary: pp, fallback: ml)
          .recognize('/x.jpg');
      expect(r.engine, 'pp-ocr');
      expect(ml.calls, 0);
    });

    test('PP-OCR error → ML Kit', () async {
      final ml = _FakeEngine('ml-kit', lines: [_total]);
      final r = await FallbackOcrEngine(
        primary: _FakeEngine('pp-ocr', fail: true),
        fallback: ml,
      ).recognize('/x.jpg');
      expect(r.engine, 'ml-kit');
    });

    test('PP-OCR kosong → ML Kit; perangkat 32-bit (primary null) → ML Kit',
        () async {
      final ml = _FakeEngine('ml-kit', lines: [_total]);
      expect(
        (await FallbackOcrEngine(primary: _FakeEngine('pp-ocr'), fallback: ml)
                .recognize('/x.jpg'))
            .engine,
        'ml-kit',
      );
      expect(
        (await FallbackOcrEngine(primary: null, fallback: ml)
                .recognize('/x.jpg'))
            .engine,
        'ml-kit',
      );
    });

    test('dua-duanya gagal → OcrFailure', () async {
      expect(
        FallbackOcrEngine(
          primary: _FakeEngine('pp-ocr', fail: true),
          fallback: _FakeEngine('ml-kit', fail: true),
        ).recognize('/x.jpg'),
        throwsA(isA<OcrFailure>()),
      );
    });
  });

  test('ReceiptScanService menyalin foto ke folder nota lalu membaca',
      () async {
    final tmp = await Directory.systemTemp.createTemp('nyatet_ocr');
    addTearDown(() => tmp.delete(recursive: true));
    final src = File('${tmp.path}/cam.jpg')..writeAsBytesSync([1, 2, 3]);
    final receipts = Directory('${tmp.path}/receipts')..createSync();
    final service = ReceiptScanService(
      _FakeEngine('pp-ocr', lines: [_total]),
      receiptsDir: () async => receipts,
    );
    final scan = await service.scan(src.path);
    expect(scan.imagePath, startsWith(receipts.path));
    expect(File(scan.imagePath).existsSync(), isTrue);
    expect(scan.parsed.amount, 87000);
    await service.discard(scan.imagePath);
    expect(File(scan.imagePath).existsSync(), isFalse);
  });

  group('TransactionService nota', () {
    late AppDatabase db;
    late TransactionService service;
    final anak =
        AccessPolicy(email: 'anak@example.com', role: MemberRole.member);

    setUp(() {
      db = AppDatabase.memory();
      service = TransactionService(
        db,
        TransactionRepository(db),
        PocketRepository(db, FamilySettingsRepository(db)),
      );
    });
    tearDown(() => db.close());

    test('createFromReceipt: source=ocr, keluar, foto & teks tersimpan',
        () async {
      final id = await service.createFromReceipt(
        policy: anak,
        date: DateTime(2026, 11, 28, 8, 12),
        amount: 87000,
        receiptPath: '/data/receipts/a.jpg',
        merchant: 'Indomaret Cempaka',
        rawText: 'TOTAL 87.000',
      );
      final txn = (await db.transactionById(id))!;
      expect(txn.source, TransactionSource.ocr);
      expect(txn.type, TransactionType.outFlow);
      expect(txn.receiptUrl, '/data/receipts/a.jpg');
      expect(txn.rawText, 'TOTAL 87.000');
      expect(txn.memberEmail, 'anak@example.com');
      expect(await db.pendingSyncBatch(), hasLength(1));
    });

    test('tebak kategori dari merchant yang sama (tanpa beda huruf besar)',
        () async {
      expect(await service.guessCategoryForMerchant('Indomaret'), isNull);
      await service.createManual(
        policy: anak,
        date: DateTime(2026, 11, 1),
        type: TransactionType.outFlow,
        amount: 10000,
        merchant: 'INDOMARET',
        categoryId: 'cat-belanja',
      );
      expect(
          await service.guessCategoryForMerchant('Indomaret'), 'cat-belanja');
    });
  });

  test('U4: nominal dari TOTAL, bukan TUNAI/KEMBALI (API OcrLine)', () {
    List<OcrLine> lines(List<String> texts, {double? confidence}) => [
          for (var i = 0; i < texts.length; i++)
            OcrLine(
              text: texts[i],
              box: Rect.fromLTWH(0, i * 24, 300, 20),
              confidence: confidence,
            ),
        ];

    final parsed = const ReceiptParser().parse(lines([
      'INDOMARET',
      'TUNAI 100.000',
      'KEMBALI 13.000',
      'TOTAL 87.000',
    ]));
    expect(parsed.amount, 87000);
    expect(parsed.amountRow?.text, contains('TOTAL'));

    final tanpaTotal = const ReceiptParser().parse(lines([
      'TUNAI 100.000',
      'KEMBALI 13.000',
    ]));
    expect(tanpaTotal.amount, isNot(100000));
  });

  test('D-79: OcrLine.confidence sampai ke ReceiptRow', () {
    final parsed = const ReceiptParser().parse([
      OcrLine(
        text: 'TOTAL 87.000',
        box: const Rect.fromLTWH(0, 0, 300, 20),
        confidence: 0.6,
      ),
      OcrLine(
        text: 'INDOMARET',
        box: const Rect.fromLTWH(0, 24, 300, 20),
        confidence: 0.95,
      ),
    ]);
    expect(parsed.amountRow?.confidence, 0.6);
    expect(parsed.merchantRow?.confidence, 0.95);
  });
}
