/// Membaca satu transaksi dari teks notifikasi bank/e-wallet (F3).
///
/// Aturan `config_parser` dicoba lebih dulu, lalu aturan bawaan. Teks yang
/// tidak jelas transaksinya (promo, OTP, gagal, tagihan) menghasilkan `null`.
library;

import '../data/database/app_database.dart' show TransactionType;

/// Hasil baca: nominal, arah, dan (bila ada) nama tempat/orang.
class ParsedNotification {
  const ParsedNotification({
    required this.amount,
    required this.type,
    this.merchant,
    this.last4,
  });

  final double amount;

  /// `in`, `out`, atau `transfer` (lihat [TransactionType]).
  final String type;
  final String? merchant;

  /// 4 digit terakhir rekening sendiri, bila disebut (mis. `****3625`).
  final String? last4;
}

/// Satu baris aktif `config_parser` (format: docs/produk/backend/CONFIG-PARSER.md).
class NotificationRule {
  const NotificationRule({required this.pattern, required this.fieldMap});

  final String pattern;
  final Map<String, Object?> fieldMap;
}

/// Transaksi dari [text] (judul dan isi dipisah baris baru), atau `null`.
ParsedNotification? parseNotification(
  String text, {
  List<NotificationRule> rules = const [],
}) {
  for (final rule in rules) {
    final parsed = _applyRule(rule, text);
    if (parsed != null) return parsed;
  }
  return _parseBuiltIn(text);
}

/// Angka dari teks nominal. Tanpa [thousands]/[decimal]: dua pemisah berarti
/// yang paling kanan desimal; satu pemisah dengan kelompok 3 digit = ribuan.
double? parseAmount(String raw, {String? thousands, String? decimal}) {
  var s = raw.replaceAll(RegExp(r'[^\d.,]'), '');
  s = s.replaceAll(RegExp(r'^[.,]+|[.,]+$'), '');
  if (s.isEmpty) return null;
  if (thousands == null && decimal == null) {
    final dot = s.lastIndexOf('.');
    final comma = s.lastIndexOf(',');
    if (dot >= 0 && comma >= 0) {
      decimal = dot > comma ? '.' : ',';
    } else if (dot >= 0 || comma >= 0) {
      final sep = dot >= 0 ? '.' : ',';
      final grouped = s.split(sep).skip(1).every((g) => g.length == 3);
      if (!grouped) decimal = sep;
    }
    thousands = decimal == '.' ? ',' : '.';
    if (decimal == null) s = s.replaceAll(',', '');
  }
  if (thousands != null) s = s.replaceAll(thousands, '');
  if (decimal != null) s = s.replaceAll(decimal, '.');
  return double.tryParse(s);
}

ParsedNotification? _applyRule(NotificationRule rule, String text) {
  final map = rule.fieldMap;
  final RegExpMatch? match;
  try {
    match = RegExp(rule.pattern, caseSensitive: false, multiLine: true)
        .firstMatch(text);
  } on FormatException {
    return null; // Pola rusak dari server tidak boleh mematikan pembacaan.
  }
  if (match == null) return null;

  final format = map['amount_format'];
  final amountText = _group(match, map['amount']);
  if (amountText == null) return null;
  final amount = parseAmount(
    amountText,
    thousands: format is Map ? format['thousands'] as String? : null,
    decimal: format is Map ? format['decimal'] as String? : null,
  );
  final type = _ruleDirection(map, text);
  if (amount == null || amount <= 0 || type == null) return null;
  return ParsedNotification(
    amount: amount,
    type: type,
    merchant: _group(match, map['merchant']),
    last4: _group(match, map['account_last4']),
  );
}

String? _group(RegExpMatch match, Object? key) {
  if (key is! String) return null;
  final index = int.tryParse(key);
  final String? value;
  if (index != null) {
    value = index <= match.groupCount ? match.group(index) : null;
  } else {
    value = match.groupNames.contains(key) ? match.namedGroup(key) : null;
  }
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

const _directions = [
  TransactionType.transfer,
  TransactionType.inFlow,
  TransactionType.outFlow,
];

String? _ruleDirection(Map<String, Object?> map, String text) {
  final fixed = map['direction_fixed'];
  if (_directions.contains(fixed)) return fixed! as String;
  final rules = map['direction_rules'];
  if (rules is! Map) return null;
  final lower = text.toLowerCase();
  for (final type in _directions) {
    final words = rules[type];
    if (words is! List) continue;
    if (words.any((w) => lower.contains('$w'.toLowerCase()))) return type;
  }
  return null;
}

RegExp _re(String source) => RegExp(source, caseSensitive: false);

/// Transaksi yang tidak jadi, kode rahasia, dan pengingat tagihan.
final _notTransaction = _re(
  r'\b(otp|kode verifikasi|kode rahasia|gagal|ditolak|dibatalkan|failed|'
  r'declined|(tidak|belum) berhasil|menunggu pembayaran|jatuh tempo)\b',
);

final _success = _re(r'\b(berhasil|sukses|successful(ly)?|success)\b');

final _promo = _re(
  r'\b(promo|diskon|voucher|hingga|s\.?/?d\.?|klaim|yuk|ayo|bisa|cuma|'
  r'dapatkan|menangkan|hadiah|ajak|undang|mulai dari|discount|up to)\b',
);

final _ownTransfer = _re(
  r'\b(top[ -]?up|isi saldo|antar[ -]?rekening( sendiri)?|rekening sendiri)\b',
);

final _incoming = _re(
  r'\b(menerima|received|pemasukan|refund|pengembalian dana|'
  r'(uang|dana|transfer|saldo) masuk|(uang|dana)\b.{0,40}\b(diterima|masuk)|'
  r'diterima dari|transfer dari(?!.*\bke (?!rekening|rek\b|kamu|anda)))\b',
);

final _outgoing = _re(
  r'\b(spent|paid|pengeluaran|membayar|(kamu|anda) bayar|uang keluar|di ?deb[ei]t|terdeb[ei]t)\b',
);

/// Kata benda yang berarti keluar hanya bila disertai kata berhasil.
final _outgoingIfDone = _re(
  r'\b(pembayaran|bayar|pembelian|transfer|transaksi|qris|tarik tunai|'
  r'penarikan|payment|purchase|debit)\b',
);

/// Ajakan di akhir pesan, mis. "Login ke Livin' ...": bukan nama tempat.
final _callToAction =
    _re(r'(?<=^|[.!?\n]\s*)(login|buka|cek|lihat|klik|ketuk)\b[^\n]*');

final _maskedAccount = _re(r'\*{2,}\s?(\d{4})\b');

final _money = _re(
  r'(?:\brp\.?|\bidr)\s*(\d[\d.,]*)(?!\s*(?:rb|ribu|jt|juta|k)\b)(?![\d.,])',
);

/// Angka sesudah kata ini bukan nominal transaksinya.
final _sideAmount = _re(
  r'\b((?<!isi )saldo(mu|nya)?|biaya( admin| layanan)?|admin|cashback|poin|limit|diskon|'
  r'potongan|fee)\b[^\d.\n]{0,12}$',
);

ParsedNotification? _parseBuiltIn(String text) {
  if (_notTransaction.hasMatch(text)) return null;
  final done = _success.hasMatch(text);
  if (!done && _promo.hasMatch(text)) return null;

  final String type;
  if (_ownTransfer.hasMatch(text)) {
    type = TransactionType.transfer;
  } else if (_incoming.hasMatch(text)) {
    type = TransactionType.inFlow;
  } else if (_outgoing.hasMatch(text) ||
      (done && _outgoingIfDone.hasMatch(text))) {
    type = TransactionType.outFlow;
  } else {
    return null;
  }

  final amount = _transactionAmount(text);
  if (amount == null) return null;
  final body = text.replaceAll(_callToAction, '');
  return ParsedNotification(
    amount: amount,
    type: type,
    last4: _maskedAccount.firstMatch(text)?.group(1),
    merchant: switch (type) {
      TransactionType.inFlow => _nameAfter(body, r'dari|from'),
      TransactionType.outFlow => _nameAfter(body, r'ke|kepada|di|at|to'),
      _ => null,
    },
  );
}

double? _transactionAmount(String text) {
  for (final m in _money.allMatches(text)) {
    if (_sideAmount.hasMatch(text.substring(0, m.start))) continue;
    final amount = parseAmount(m.group(1)!);
    if (amount != null && amount > 0) return amount;
  }
  return null;
}

/// Nama tempat/orang sesudah kata depan [prepositions].
String? _nameAfter(String text, String prepositions) {
  final owner = _re(r'\ba\.?n\.?\s+(.+)').firstMatch(text)?.group(1);
  final found =
      owner ?? _re('\\b(?:$prepositions)\\s+(.+)').firstMatch(text)?.group(1);
  if (found == null) return null;
  final name = found
      .split(_re(
        r'\s(?=(?:berhasil|sukses|telah|sudah|pada|sebesar|senilai|dengan|'
        r'via|menggunakan|pakai|ke|dari|tanggal|was|successful|on)\b)'
        r'|\s*\b(?=(?:rp\.?|idr)\s*\d)|[,;!]|\.(?:\s|$)|\s[-–•|]\s',
      ))
      .first
      .trim();
  // Nomor rekening/HP penuh tidak boleh menjadi nama; kategori bukan tempat.
  if (name.isEmpty ||
      RegExp(r'\d{6,}').hasMatch(name) ||
      _re(r'^(kategori|rekening|rek|kamu|anda|your)\b').hasMatch(name)) {
    return null;
  }
  return name;
}
