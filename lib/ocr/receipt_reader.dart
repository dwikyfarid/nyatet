import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Batas antara aplikasi dan mesin OCR. Semua penggantian/penyetelan OCR
/// (ML Kit → lain) hanya menyentuh file ini, bukan UI atau parser.
abstract class ReceiptReader {
  /// Mengembalikan teks mentah dari foto. String kosong = tidak ada teks
  /// terbaca (bukan exception), supaya UI bisa menawarkan jalur lain.
  Future<String> readText(String imagePath);

  Future<void> dispose();
}

/// Implementasi ML Kit (F5). Akurasi BELUM diukur: butuh foto nota asli.
class MlKitReceiptReader implements ReceiptReader {
  MlKitReceiptReader()
      : _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  final TextRecognizer _recognizer;

  @override
  Future<String> readText(String imagePath) async {
    final file = File(imagePath);
    if (!await file.exists()) return '';
    final input = InputImage.fromFilePath(imagePath);
    final result = await _recognizer.processImage(input);
    return result.text.trim();
  }

  @override
  Future<void> dispose() => _recognizer.close();
}
