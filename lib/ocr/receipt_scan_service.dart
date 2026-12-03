import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'ocr_models.dart';
import 'receipt_parser.dart';

/// Hasil scan satu nota: foto tersimpan lokal + teks + tebakan field.
class ReceiptScan {
  const ReceiptScan({
    required this.imagePath,
    required this.ocr,
    required this.parsed,
  });

  final String imagePath;
  final OcrResult ocr;
  final ParsedReceipt parsed;
}

/// Use-case F5: simpan foto nota ke folder app, baca dengan OCR on-device,
/// lalu tebak nominal/tanggal/merchant.
class ReceiptScanService {
  ReceiptScanService(
    this._engine, {
    ReceiptParser parser = const ReceiptParser(),
    Future<Directory> Function()? receiptsDir,
  })  : _parser = parser,
        _receiptsDir = receiptsDir ?? _defaultReceiptsDir;

  final OcrEngine _engine;
  final ReceiptParser _parser;
  final Future<Directory> Function() _receiptsDir;

  static Future<Directory> _defaultReceiptsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'receipts')).create(recursive: true);
  }

  /// Salin foto sementara (kamera/galeri) ke folder nota milik app supaya
  /// tidak hilang saat cache dibersihkan. Foto diunggah ke Drive saat sync.
  Future<String> persistPhoto(String sourcePath) async {
    final dir = await _receiptsDir();
    final ext =
        p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final target = p.join(dir.path, '${const Uuid().v4()}$ext');
    await File(sourcePath).copy(target);
    return target;
  }

  Future<ReceiptScan> scan(String sourcePath) async {
    final imagePath = await persistPhoto(sourcePath);
    final ocr = await _engine.recognize(imagePath);
    return ReceiptScan(
      imagePath: imagePath,
      ocr: ocr,
      parsed: _parser.parse(ocr.lines),
    );
  }

  /// Foto ulang / batal: hapus foto yang tidak jadi dipakai.
  Future<void> discard(String imagePath) async {
    final f = File(imagePath);
    if (await f.exists()) await f.delete();
  }
}
