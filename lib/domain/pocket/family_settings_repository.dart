import 'package:drift/drift.dart';

import '../../data/database/app_database.dart';
import '../../data/database/mappers.dart';
import '../../data/sync/sync_transport.dart';

/// Setelan keluarga (key/value) yang ikut tersinkron: perkiraan pemasukan,
/// saldo pembuka kantong, waktu mulai kantong (cutover), dan saklar
/// "tampilkan kantong ke anggota".
///
/// Dengan [isPrivate] = true, repository yang sama membaca/menulis setelan
/// dompet Pribadi pengguna ini (`private_settings`), sehingga kantong,
/// laporan, dan alokasi bisa memakai alur yang sama untuk kedua dompet.
class FamilySettingsRepository {
  /// Membuat repository di atas [db].
  FamilySettingsRepository(this._db, {this.isPrivate = false});

  final AppDatabase _db;

  /// Dompet Pribadi (bukan keluarga). Semua repository turunan ikut ini.
  final bool isPrivate;

  /// Kunci perkiraan pemasukan bulanan.
  static const String incomeEstimateKey = 'income_estimate';

  /// Kunci saldo pembuka.
  static const String openingBalanceKey = 'opening_balance';

  /// Kunci waktu mulai kantong (instan ISO UTC; nilai lama tanggal saja).
  static const String cutoverKey = 'pocket_cutover';

  /// Kunci saklar admin: anggota boleh melihat alokasi & saldo kantong
  /// (`'true'`/`'false'`).
  static const String showPocketsToMembersKey = 'show_pockets_to_members';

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

  /// Saklar "tampilkan kantong ke anggota"; null bila belum pernah diset.
  Future<bool?> showPocketsToMembers() async =>
      switch (await _read(showPocketsToMembersKey)) {
        'true' => true,
        'false' => false,
        _ => null,
      };

  /// Simpan hanya nilai yang diberikan; tiap nilai masuk antrean sinkron.
  Future<void> save({
    double? incomeEstimate,
    double? openingBalance,
    DateTime? cutover,
    bool? showPocketsToMembers,
  }) async {
    final values = <String, String>{
      if (incomeEstimate != null) incomeEstimateKey: '$incomeEstimate',
      if (openingBalance != null) openingBalanceKey: '$openingBalance',
      if (cutover != null) cutoverKey: cutover.toUtc().toIso8601String(),
      if (showPocketsToMembers != null)
        showPocketsToMembersKey: '$showPocketsToMembers',
    };
    if (values.isEmpty) return;
    await _db.transaction(() async {
      final now = DateTime.now().toUtc();
      for (final e in values.entries) {
        if (isPrivate) {
          // Saklar tampil-kantong hanya milik dompet keluarga.
          if (e.key == showPocketsToMembersKey) continue;
          await _db.into(_db.privateSettings).insertOnConflictUpdate(
                PrivateSettingsCompanion(
                  key: Value(e.key),
                  value: Value(e.value),
                  updatedAt: Value(now),
                ),
              );
          final saved = await (_db.select(_db.privateSettings)
                ..where((s) => s.key.equals(e.key)))
              .getSingle();
          await _db.enqueueSync(
            tableName: 'private_settings',
            rowId: e.key,
            action: SyncOp.update,
            payload: privateSettingToMap(saved),
          );
          continue;
        }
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
    if (isPrivate) {
      if (key == showPocketsToMembersKey) return null;
      final own = await (_db.select(_db.privateSettings)
            ..where((s) => s.key.equals(key)))
          .getSingleOrNull();
      return own?.value;
    }
    final row = await (_db.select(_db.familySettings)
          ..where((s) => s.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }
}
