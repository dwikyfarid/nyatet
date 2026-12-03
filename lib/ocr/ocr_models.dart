import 'dart:ui' show Rect;

/// Satu potongan teks hasil OCR beserta posisinya di foto (piksel foto asli).
class OcrLine {
  const OcrLine({required this.text, required this.box, this.confidence});

  final String text;
  final Rect box;

  /// 0..1 bila mesin OCR memberikannya; ML Kit tidak selalu memberi nilai.
  final double? confidence;

  @override
  String toString() => 'OcrLine($text @ $box)';
}

/// Hasil satu kali baca foto.
class OcrResult {
  const OcrResult({
    required this.lines,
    required this.engine,
    this.imageWidth,
    this.imageHeight,
  });

  final List<OcrLine> lines;

  /// Nama mesin yang menghasilkan teks ini (`pp-ocr` / `ml-kit`).
  final String engine;
  final double? imageWidth;
  final double? imageHeight;

  bool get isEmpty => lines.every((l) => l.text.trim().isEmpty);

  String get fullText => lines.map((l) => l.text).join('\n');
}

/// Mesin OCR on-device. Semua implementasi wajib offline.
abstract interface class OcrEngine {
  String get name;

  /// Membaca foto di [imagePath] (path absolut PNG/JPEG/WebP).
  Future<OcrResult> recognize(String imagePath);

  Future<void> dispose();
}

/// Dilempar bila tidak ada satu pun mesin yang berhasil membaca foto.
class OcrFailure implements Exception {
  OcrFailure(this.message, [this.cause]);
  final String message;
  final Object? cause;

  @override
  String toString() =>
      'OcrFailure: $message${cause == null ? '' : ' ($cause)'}';
}
