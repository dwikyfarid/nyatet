/// Model hasil OCR nota dan gerbang D-29. Lapisan ini murni (tanpa Flutter)
/// supaya bisa diuji tanpa kamera/ML Kit, dan supaya penggantian pembaca OCR
/// hanya menyentuh [ReceiptReader], bukan UI.
library;

/// Ambang keyakinan D-29: di bawah ini field wajib disentuh user.
const double kReceiptConfidenceThreshold = 0.85;

enum ReceiptFieldKey { amount, date, merchant }

extension ReceiptFieldLabel on ReceiptFieldKey {
  String get label => switch (this) {
        ReceiptFieldKey.amount => 'Total',
        ReceiptFieldKey.date => 'Tanggal',
        ReceiptFieldKey.merchant => 'Nama toko',
      };
}

class ReceiptField {
  const ReceiptField({required this.value, required this.confidence});

  final String value;

  /// 0..1. Nilai < [kReceiptConfidenceThreshold] ditandai "periksa".
  final double confidence;

  bool get needsReview => confidence < kReceiptConfidenceThreshold;
}

/// Hasil satu foto nota. Nilai boleh kosong (mis. tanggal tidak terbaca)
/// tetapi keyakinannya rendah sehingga user wajib mengisinya.
class ReceiptScan {
  const ReceiptScan({
    required this.rawText,
    required this.amount,
    required this.date,
    required this.merchant,
  });

  final String rawText;
  final ReceiptField amount;
  final ReceiptField date;
  final ReceiptField merchant;

  ReceiptField field(ReceiptFieldKey key) => switch (key) {
        ReceiptFieldKey.amount => amount,
        ReceiptFieldKey.date => date,
        ReceiptFieldKey.merchant => merchant,
      };

  bool get isEmpty => rawText.trim().isEmpty;

  Iterable<ReceiptFieldKey> get reviewFields =>
      ReceiptFieldKey.values.where((k) => field(k).needsReview);
}

/// Draf koreksi (L11b). Satu sumber untuk hitungan "field perlu diperiksa"
/// supaya angka di layar tidak pernah berbeda (cacat v12).
class OcrDraft {
  OcrDraft(this.scan) {
    for (final key in ReceiptFieldKey.values) {
      _values[key] = scan.field(key).value;
    }
  }

  final ReceiptScan scan;
  final Map<ReceiptFieldKey, String> _values = {};
  final Set<ReceiptFieldKey> _touched = {};

  String value(ReceiptFieldKey key) => _values[key] ?? '';

  bool isTouched(ReceiptFieldKey key) => _touched.contains(key);

  /// Field bertag "periksa" yang belum disentuh/diubah user.
  List<ReceiptFieldKey> get pendingReview => ReceiptFieldKey.values
      .where((k) => scan.field(k).needsReview && !_touched.contains(k))
      .toList();

  int get pendingReviewCount => pendingReview.length;

  double get amountValue {
    final raw = value(ReceiptFieldKey.amount);
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return double.tryParse(digits) ?? 0;
  }

  /// Simpan hanya boleh ketika nominal masuk akal dan tidak ada field
  /// bertag "periksa" yang tersisa (D-29).
  bool get canSave => amountValue > 0 && pendingReviewCount == 0;

  /// Menyentuh field (fokus/ubah) menandainya sudah diperiksa user.
  void touch(ReceiptFieldKey key) {
    _touched.add(key);
  }

  void update(ReceiptFieldKey key, String value) {
    _values[key] = value;
    _touched.add(key);
  }
}
