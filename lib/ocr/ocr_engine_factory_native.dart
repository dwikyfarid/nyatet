import 'fallback_ocr_engine.dart';
import 'mlkit_ocr_engine.dart';
import 'ocr_models.dart';
import 'paddle_ocr_engine.dart';

/// F5: PP-OCR (arm64) dulu, ML Kit sebagai cadangan. Keduanya offline.
OcrEngine createOcrEngine() => FallbackOcrEngine(
      primary: PaddleOcrEngine.isSupported ? PaddleOcrEngine() : null,
      fallback: MlKitOcrEngine(),
    );
