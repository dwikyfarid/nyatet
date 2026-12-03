import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'ocr_models.dart';

/// Google ML Kit Text Recognition (Latin), model dibundel di APK, offline.
/// Cadangan bila PP-OCR tidak didukung perangkat atau gagal.
class MlKitOcrEngine implements OcrEngine {
  TextRecognizer? _recognizer;

  @override
  String get name => 'ml-kit';

  @override
  Future<OcrResult> recognize(String imagePath) async {
    final recognizer =
        _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
    final text =
        await recognizer.processImage(InputImage.fromFilePath(imagePath));
    return OcrResult(
      engine: name,
      lines: [
        for (final block in text.blocks)
          for (final line in block.lines)
            OcrLine(
                text: line.text,
                box: line.boundingBox,
                confidence: line.confidence),
      ],
    );
  }

  @override
  Future<void> dispose() async {
    await _recognizer?.close();
    _recognizer = null;
  }
}
