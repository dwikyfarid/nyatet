import 'dart:convert';

import 'package:drift/drift.dart';

import '../data/database/app_database.dart';
import '../data/database/mappers.dart';
import '../ui/format.dart';
import 'access_policy.dart';
import 'delete_reason.dart';

/// Satu field yang berubah pada satu entri riwayat. [before] null bila field
/// sebelumnya kosong; [after] null bila dikosongkan.
class FieldChange {
  const FieldChange({
    required this.field,
    required this.label,
    this.before,
    this.after,
  });

  final String field;
  final String label;
  final String? before;
  final String? after;
}

/// Satu baris riwayat (satu baris `audit_logs`).
class HistoryEntry {
  const HistoryEntry({
    required this.ts,
    required this.memberEmail,
    required this.action,
    this.changes = const [],
    this.deleteReasonLabel,
    this.deleteNote,
  });

  final DateTime ts;
  final String memberEmail;

  /// `create` | `update` | `delete` | `pocket_move`.
  final String action;
  final List<FieldChange> changes;

  /// Label alasan hapus; hanya terisi untuk `delete`.
  final String? deleteReasonLabel;
  final String? deleteNote;
}

// Kunci JSON (snake_case, lihat `transactionToMap`) -> label tampilan.
const _fields = <(String, String)>[
  ('amount', 'Nominal'),
  ('type', 'Jenis'),
  ('category_id', 'Kategori'),
  ('date', 'Tanggal'),
  ('merchant', 'Merchant'),
  ('note', 'Catatan'),
  ('account', 'Rekening'),
  ('goal_id', 'Tujuan'),
];

Map<String, Object?> _decode(String? json) {
  if (json == null || json.isEmpty) return const {};
  try {
    final v = jsonDecode(json);
    if (v is Map) return v.cast<String, Object?>();
  } on FormatException {
    // JSON rusak diperlakukan kosong: riwayat tetap tampil tanpa perubahan.
  }
  return const {};
}

Object? _norm(Object? v) => (v is String && v.isEmpty) ? null : v;

String? _display(
  String key,
  Object? v,
  Map<String, String> categoryNames,
  Map<String, String> goalNames,
) {
  v = _norm(v);
  if (v == null) return null;
  switch (key) {
    case 'amount':
      return v is num ? formatRupiah(v) : v.toString();
    case 'type':
      return labelTipe(v.toString());
    case 'category_id':
      return categoryNames[v] ?? v.toString();
    case 'goal_id':
      return goalNames[v] ?? v.toString();
    case 'date':
      try {
        return formatTanggal(parseDateOnly(v.toString()));
      } on Object {
        return v.toString();
      }
    default:
      return v.toString();
  }
}

/// Bandingkan dua snapshot transaksi dan kembalikan hanya field yang berubah.
/// `updated_at`, `is_deleted` dan field yang sama diabaikan. Salah satu sisi
/// null (mis. entri `create`) berarti tidak ada perbandingan.
List<FieldChange> diffTransactionJson(
  String? beforeJson,
  String? afterJson, {
  Map<String, String> categoryNames = const {},
  Map<String, String> goalNames = const {},
}) {
  if (beforeJson == null || afterJson == null) return const [];
  final b = _decode(beforeJson);
  final a = _decode(afterJson);
  final out = <FieldChange>[];
  for (final (key, label) in _fields) {
    final bv = _norm(b[key]);
    final av = _norm(a[key]);
    if (bv == av) continue;
    if (bv is num && av is num && bv == av) continue;
    out.add(FieldChange(
      field: key,
      label: label,
      before: _display(key, bv, categoryNames, goalNames),
      after: _display(key, av, categoryNames, goalNames),
    ));
  }
  return out;
}

/// Membaca riwayat edit satu transaksi dari `audit_logs`.
class EditHistory {
  EditHistory(this._db);

  final AppDatabase _db;

  /// Riwayat terbaru di atas. Bila [policy] diberikan, hanya transaksi yang
  /// boleh dilihatnya yang menghasilkan riwayat (selain itu kosong).
  Future<List<HistoryEntry>> historyFor(
    String txnId, {
    AccessPolicy? policy,
  }) async {
    if (policy != null) {
      final txn = await _db.transactionById(txnId);
      if (txn == null || !policy.canView(txn).allowed) return const [];
    }
    final rows = await (_db.select(_db.auditLogs)
          ..where((l) => l.txnId.equals(txnId))
          ..orderBy([(l) => OrderingTerm.desc(l.ts)]))
        .get();
    final cats = {
      for (final c in await _db.select(_db.categories).get()) c.id: c.name
    };
    final goals = {
      for (final g in await _db.select(_db.goals).get()) g.id: g.name
    };
    return [
      for (final r in rows) _entry(r, cats, goals),
    ];
  }

  HistoryEntry _entry(
    AuditLog r,
    Map<String, String> cats,
    Map<String, String> goals,
  ) {
    String? reasonLabel;
    String? note;
    if (r.action == 'delete') {
      final after = _decode(r.afterJson);
      final code = _norm(after['delete_reason']);
      reasonLabel = DeleteReason.fromCode(code as String?)?.label;
      final n = _norm(after['delete_note']);
      note = n?.toString();
    }
    return HistoryEntry(
      ts: r.ts,
      memberEmail: r.memberEmail,
      action: r.action,
      changes: r.action == 'update'
          ? diffTransactionJson(
              r.beforeJson,
              r.afterJson,
              categoryNames: cats,
              goalNames: goals,
            )
          : const [],
      deleteReasonLabel: reasonLabel,
      deleteNote: note,
    );
  }
}
