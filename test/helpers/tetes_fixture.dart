// ignore_for_file: deprecated_member_use
/// Data keluarga contoh dan pengambil gambar untuk layar gaya Tetes.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/ui/providers.dart';

const tetesAdmin =
    AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
const bapak = Session(email: 'bapak@example.com', role: 'admin');

/// `flutter test --dart-define=WRITE_SCREENSHOTS=true test/beranda_tetes_test.dart`
/// menulis PNG ke folder proyek.
const writeScreenshots = bool.fromEnvironment('WRITE_SCREENSHOTS');

Future<void> snapshot(WidgetTester t, String name) async {
  if (!writeScreenshots) return;
  // Lapisan layar, supaya lembar bawah ikut terambil.
  final view = t.binding.renderViews.first;
  await t.runAsync(() async {
    final layer = view.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & const Size(1080, 2280),
        pixelRatio: 2 / 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('/mnt/project-files/tema-lucu/app/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

const tetesCats = [
  ('makan', 'Makan', 500000.0, 110000.0),
  ('belanja', 'Belanja', 560000.0, 480000.0),
  ('trans', 'Transport', 620000.0, 320000.0),
  ('hibur', 'Hiburan', 920000.0, 210000.0),
  ('listrik', 'Listrik', 680000.0, 520000.0),
  ('cicilan', 'Cicilan', 860000.0, 860000.0),
  ('sehat', 'Kesehatan', 800000.0, 640000.0),
  ('sekolah', 'Sekolah', 740000.0, 0.0),
  ('lain', 'Lain-lain', 0.0, 0.0),
];

Future<void> addTxn(
        AppDatabase db, String id, String cat, double amount, DateTime at,
        {String? merchant}) =>
    db.into(db.transactions).insert(TransactionsCompanion.insert(
          id: id,
          date: at,
          type: 'out',
          amount: amount,
          categoryId: Value(cat),
          merchant: Value(merchant),
          memberEmail: 'bapak@example.com',
          source: 'manual',
          createdAt: at,
          updatedAt: at,
        ));

Future<void> Function(AppDatabase) seedTetes({
  double opening = 6000000,
  double jajan = 0,
  int drafts = 1,
}) =>
    (db) async {
      await db.delete(db.categories).go();
      for (final (id, name, cap, _) in tetesCats) {
        await db.into(db.categories).insert(
            CategoriesCompanion.insert(id: id, name: name, type: 'out'));
        if (cap == 0) continue;
        await db.into(db.budgets).insert(BudgetsCompanion.insert(
              id: '$id-2026-11',
              month: '2026-11',
              categoryId: id,
              type: const Value(BudgetType.allocation),
              allocatedAmount: Value(cap),
            ));
      }
      final repo = PocketRepository(db, FamilySettingsRepository(db));
      await repo.startCutover(
          openingBalance: opening, at: DateTime(2026, 11, 1));
      await repo.moveMany(tetesAdmin, {
        for (final (id, _, _, sisa) in tetesCats)
          if (sisa > 0) CategoryPocket(id): sisa,
      });
      for (var i = 0; i < 6; i++) {
        final d = DateTime(2026, 11, 27 - i, 9);
        await addTxn(db, 'p$i', 'trans', 5000, d, merchant: 'Parkir');
        await addTxn(db, 'k$i', 'makan', 18000, d, merchant: 'Kopi');
        await addTxn(db, 's$i', 'belanja', 12000, d, merchant: 'Sayur');
        await addTxn(db, 'b$i', 'trans', 30000, d, merchant: 'Bensin');
      }
      if (jajan > 0) {
        await addTxn(db, 'today', 'makan', jajan, DateTime(2026, 11, 28, 8),
            merchant: 'Warung');
      }
      for (var i = 0; i < drafts; i++) {
        await db.into(db.transactionDrafts).insert(
            TransactionDraftsCompanion.insert(
                id: 'd$i',
                bankGroup: 'gopay',
                packageName: 'com.gojek.app',
                amount: 48000,
                type: 'out',
                merchant: const Value('Kopi Kenangan'),
                categoryId: const Value('makan'),
                occurredAt: DateTime(2026, 11, 28, 9),
                receivedAt: DateTime(2026, 11, 28, 9)));
      }
    };

/// Ikon Material hanya dimuat saat menulis gambar.
void setUpScreenshots() {
  if (!writeScreenshots) return;
  setUpAll(() async {
    final icons = File('/opt/flutter/bin/cache/artifacts/material_fonts/'
            'MaterialIcons-Regular.otf')
        .readAsBytesSync();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons))))
        .load();
  });
}
