import 'dart:convert';

import '../../domain/notification_parser.dart';
import '../database/app_database.dart';
import '../repository/draft_repository.dart';
import 'notification_bridge.dart';

/// Aplikasi yang dibaca sejak awal (pilihan Dwiky, 24 Des 2026) dan grup
/// banknya. Aplikasi lain ditambah lewat baris aktif `config_parser`.
const Map<String, String> kCapturedApps = {
  'com.bca.mybca.omni.android': 'bca',
  'id.bmri.livin': 'mandiri',
  'com.gojek.gopay': 'gopay',
};

/// Mengubah notifikasi yang ditangkap Android menjadi draf menunggu (F3).
/// Teksnya hanya dibaca di sini dan tidak ikut disimpan di draf.
class NotificationCapture {
  NotificationCapture({
    required AppDatabase db,
    required DraftRepository drafts,
    required NotificationBridge bridge,
  })  : _db = db,
        _drafts = drafts,
        _bridge = bridge;

  final AppDatabase _db;
  final DraftRepository _drafts;
  final NotificationBridge _bridge;
  Future<void> _last = Future.value();

  /// Baca semua tangkapan; mengembalikan jumlah draf yang tersimpan,
  /// termasuk yang ditandai dobel.
  /// Panggilan bersamaan antre supaya aturan dobel melihat draf sebelumnya.
  Future<int> drain() {
    final run = _last.then((_) => _drain());
    _last = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<int> _drain() async {
    final rows = await (_db.select(_db.configParsers)
          ..where((c) => c.isActive.equals(true)))
        .get();
    final groups = {
      ...kCapturedApps,
      for (final r in rows)
        if (r.bankGroup.isNotEmpty) r.packageName: r.bankGroup,
    };
    await _bridge.setTargets(groups.keys.toSet());

    var added = 0;
    for (final n in await _bridge.pending()) {
      final group = groups[n.packageName];
      final parsed = group == null
          ? null
          : parseNotification(n.text, rules: _rulesFor(rows, n.packageName));
      if (group != null && parsed != null) {
        final isNew = await _drafts.addCaptured(
          id: 'notif-${n.id}',
          bankGroup: group,
          packageName: n.packageName,
          amount: parsed.amount,
          type: parsed.type,
          merchant: parsed.merchant,
          last4: parsed.last4,
          occurredAt: n.postedAt,
        );
        if (isNew) added++;
      }
      // Dihapus satu per satu: bila aplikasi mati di tengah, sisanya utuh.
      await _bridge.acknowledge([n.id]);
    }
    return added;
  }

  List<NotificationRule> _rulesFor(List<ConfigParser> rows, String package) {
    final rules = <NotificationRule>[];
    for (final r in rows) {
      final pattern = r.pattern;
      if (r.packageName != package || pattern == null) continue;
      try {
        final map = jsonDecode(r.fieldMap);
        if (map is Map<String, Object?>) {
          rules.add(NotificationRule(pattern: pattern, fieldMap: map));
        }
      } on FormatException {
        continue; // Baris rusak dilewati; aturan bawaan tetap jalan.
      }
    }
    return rules;
  }
}
