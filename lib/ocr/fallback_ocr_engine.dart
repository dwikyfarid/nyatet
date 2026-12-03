import 'package:flutter/foundation.dart';

import 'ocr_models.dart';

/// Coba [primary] dulu (PP-OCR); bila gagal, tidak didukung perangkat, atau
/// tidak menemukan teks, pakai [fallback] (ML Kit).
class FallbackOcrEngine implements OcrEngine {
  FallbackOcrEngine({required this.primary, required this.fallback});

  final OcrEngine? primary;
  final OcrEngine fallback;

  @override
  String get name => '${primary?.name ?? '-'}+${fallback.name}';

  @override
  Future<OcrResult> recognize(String imagePath) async {
    final first = primary;
    if (first != null) {
      try {
        final result = await first.recognize(imagePath);
        if (!result.isEmpty) return result;
      } catch (e, st) {
        debugPrint('OCR ${first.name} gagal, pakai ${fallback.name}: $e\n$st');
      }
    }
    try {
      return await fallback.recognize(imagePath);
    } catch (e) {
      throw OcrFailure('Nota tidak bisa dibaca', e);
    }
  }

  @override
  Future<void> dispose() async {
    await primary?.dispose();
    await fallback.dispose();
  }
}
