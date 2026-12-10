import 'ocr_models.dart';

/// Versi web belum bisa membaca foto nota (OCR hanya di HP).
OcrEngine createOcrEngine() => const _UnavailableOcrEngine();

class _UnavailableOcrEngine implements OcrEngine {
  const _UnavailableOcrEngine();

  @override
  String get name => 'web-none';

  @override
  Future<OcrResult> recognize(String imagePath) async =>
      throw OcrFailure('Scan nota hanya tersedia di aplikasi HP.');

  @override
  Future<void> dispose() async {}
}
