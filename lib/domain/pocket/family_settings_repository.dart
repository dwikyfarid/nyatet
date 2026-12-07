import 'package:drift/drift.dart';

import '../../data/database/app_database.dart';
import '../../data/database/mappers.dart';
import '../../data/sync/sync_transport.dart';

/// Setelan keluarga (key/value) yang ikut tersinkron: perkiraan pemasukan,
/// saldo pembuka kantong, dan tanggal mulai kantong (cutover).
class FamilySettingsRepository {
  /// Membuat repository di atas [db].
  FamilySettingsRepository(this._db);

  final AppDatabase _db;

  /// Kunci perkiraan pemasukan bulanan.
  static const String incomeEstimateKey = 'income_estimate';

  /// Kunci saldo pembuka.
  static const String openingBalanceKey = 'opening_balance';

  /// Kunci tanggal mulai kantong (ISO UTC).
  static const String cutoverKey = 'pocket_cutover';

  /// Perkiraan pemasukan bulanan, null bila belum diisi.
  Future<double?> incomeEstimate() async =>
      double.tryParse(await _read(incomeEstimateKey) ?? '');

  /// Saldo pembuka kas saat kantong dimulai (0 bila belum ada).
  Future<double> openingBalance() async =>
      double.tryParse(await _read(openingBalanceKey) ?? '') ?? 0;

  /// Waktu mulai kantong, null bila kantong belum diaktifkan.
  Future<DateTime?> cutover() async {
    final raw = await _read(cutoverKey);
    return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
  }

  /// Simpan hanya nilai yang diberikan; tiap nilai masuk antrean sinkron.
  Future<void> save({
    double? incomeEstimate,
    double? openingBalance,
    DateTime? cutover,
  }) async {
    final values = <String, String>{
      if (incomeEstimate != null) incomeEstimateKey: '$incomeEstimate',
      if (openingBalance != null) openingBalanceKey: '$openingBalance',
      if (cutover != null) cutoverKey: cutover.toUtc().toIso8601String(),
    };
    if (values.isEmpty) return;
    await _db.transaction(() async {
      final now = DateTime.now().toUtc();
      for (final e in values.entries) {
        await _db.into(_db.familySettings).insertOnConflictUpdate(
              FamilySettingsCompanion(
                key: Value(e.key),
                value: Value(e.value),
                updatedAt: Value(now),
              ),
            );
        final saved = await (_db.select(_db.familySettings)
              ..where((s) => s.key.equals(e.key)))
            .getSingle();
        await _db.enqueueSync(
          tableName: 'family_settings',
          rowId: e.key,
          action: SyncOp.update,
          payload: familySettingToMap(saved),
        );
      }
    });
  }

  Future<String?> _read(String key) async {
    final row = await (_db.select(_db.familySettings)
          ..where((s) => s.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }
}
