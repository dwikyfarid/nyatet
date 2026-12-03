import 'dart:ffi' show Abi;
import 'dart:io' show Platform;
import 'package:paddle_ocr_native/paddle_ocr_native.dart' as pp;

import 'ocr_models.dart';

/// PP-OCRv6 (PaddleOCR) lewat ONNX Runtime, sepenuhnya di perangkat.
/// Hanya tersedia di Android arm64; perangkat lain memakai ML Kit.
class PaddleOcrEngine implements OcrEngine {
  PaddleOcrEngine({pp.PaddleOcr? ocr}) : _ocr = ocr ?? pp.PaddleOcr();

  final pp.PaddleOcr _ocr;
  bool _ready = false;

  /// Paket `paddle_ocr_native` hanya membawa pustaka native arm64-v8a.
  static bool get isSupported =>
      Platform.isAndroid && Abi.current() == Abi.androidArm64;

  @override
  String get name => 'pp-ocr';

  @override
  Future<OcrResult> recognize(String imagePath) async {
    if (!_ready) {
      await _ocr.init(
        config: const pp.PaddleOcrConfig(),
        engine: const pp.EngineConfig(numThreads: 4),
      );
      _ready = true;
    }
    final run = await _ocr.recognize(imagePath);
    return OcrResult(
      engine: name,
      lines: [
        for (final r in run.results)
          OcrLine(text: r.text, box: r.boundingBox, confidence: r.confidence),
      ],
    );
  }

  @override
  Future<void> dispose() async {
    if (!_ready) return;
    _ready = false;
    await _ocr.dispose();
  }
}
