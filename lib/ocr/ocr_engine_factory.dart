/// Mesin OCR per platform: PP-OCR + ML Kit di HP, tidak tersedia di web.
library;

export 'ocr_engine_factory_native.dart'
    if (dart.library.js_interop) 'ocr_engine_factory_web.dart';
