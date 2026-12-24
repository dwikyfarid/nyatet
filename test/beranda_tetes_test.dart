// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/v2/svg_path.dart';
import 'package:nyatet/ui/widgets/tetes.dart';
import 'package:nyatet/ui/widgets/vessel.dart';

import 'helpers/screen_harness.dart';

const _admin = AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
const _bapak = Session(email: 'bapak@example.com', role: 'admin');

/// `flutter test --dart-define=WRITE_SCREENSHOTS=true test/beranda_tetes_test.dart`
/// menulis PNG ke folder proyek.
const _writeScreenshots = bool.fromEnvironment('WRITE_SCREENSHOTS');

Future<void> _snapshot(WidgetTester t, String name) async {
  if (!_writeScreenshots) return;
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

const _cats = [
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

Future<void> _txn(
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

Future<void> Function(AppDatabase) _seed({
  double opening = 6000000,
  double jajan = 0,
  int drafts = 1,
}) =>
    (db) async {
      await db.delete(db.categories).go();
      for (final (id, name, cap, _) in _cats) {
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
      await repo.moveMany(_admin, {
        for (final (id, _, _, sisa) in _cats)
          if (sisa > 0) CategoryPocket(id): sisa,
      });
      for (var i = 0; i < 6; i++) {
        final d = DateTime(2026, 11, 27 - i, 9);
        await _txn(db, 'p$i', 'trans', 5000, d, merchant: 'Parkir');
        await _txn(db, 'k$i', 'makan', 18000, d, merchant: 'Kopi');
        await _txn(db, 's$i', 'belanja', 12000, d, merchant: 'Sayur');
        await _txn(db, 'b$i', 'trans', 30000, d, merchant: 'Bensin');
      }
      if (jajan > 0) {
        await _txn(db, 'today', 'makan', jajan, DateTime(2026, 11, 28, 8),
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

Future<HarnessHandle> _home(
  WidgetTester t, {
  double s = 1,
  Session session = _bapak,
  Future<void> Function(AppDatabase)? seed,
}) =>
    pumpScreen(t, const HomeShell(),
        textScale: s,
        seed: false,
        session: session,
        seedExtra: seed ?? _seed(),
        overrides: [devToolsEnabledProvider.overrideWithValue(false)]);

TetesMood _mood(WidgetTester t) => t.widget<Tetes>(find.byType(Tetes)).mood;

void main() {
  setUpScreenHarness();
  if (_writeScreenshots) {
    setUpAll(() async {
      final icons = File('/opt/flutter/bin/cache/artifacts/material_fonts/'
              'MaterialIcons-Regular.otf')
          .readAsBytesSync();
      await (FontLoader('MaterialIcons')
            ..addFont(Future.value(ByteData.sublistView(icons))))
          .load();
    });
  }

  testWidgetsScaled('Beranda: jatah hari ini, asal angkanya, dan gelas',
      (t, s) async {
    final h = await _home(t, s: s);
    // Makan 2.000 + Belanja 408.000 + Transport 110.000 + Hiburan 210.000,
    // dibagi 3 hari (28–30 Nov).
    expect(find.text('Rp 243.300'), findsOneWidget);
    expect(_mood(t), TetesMood.senang);
    await _snapshot(t, 'beranda-$s');
    await t.tap(find.byKey(const Key('jatah-hari-ini')));
    await settleScreen(t, h);
    expect(find.text('Jatah hari ini · 3 hari lagi'), findsOneWidget);
    expect(find.text('Dibagi 3 hari'), findsOneWidget);
    expect(find.text('Listrik'), findsOneWidget, reason: 'hanya di gelas');
    await _snapshot(t, 'jatah-$s');
    await t.tapAt(const Offset(180, 20));
    await settleScreen(t, h);
    await t.drag(find.byType(ListView).first, const Offset(0, -600));
    await settleScreen(t, h);
    await _snapshot(t, 'beranda-bawah-$s');
  });

  testWidgetsScaled('lewat jatah: Tetes cemas, angka minus', (t, s) async {
    await _home(t, s: s, seed: _seed(jajan: 400000, opening: 3000000));
    expect(_mood(t), TetesMood.cemas);
    expect(find.byKey(const Key('pindahkan')), findsOneWidget);
    expect(find.text('Belum dibagi, minus'), findsOneWidget);
    await _snapshot(t, 'beranda-minus-$s');
  });

  testWidgetsScaled('tanpa draf dan dompet Pribadi', (t, s) async {
    final h = await _home(t, s: s, seed: _seed(drafts: 0));
    expect(find.text('Semua sudah dicatat!'), findsOneWidget);
    await _snapshot(t, 'beranda-tanpa-draf-$s');
    await t.tap(find.byTooltip('Dompet Pribadi'));
    await settleScreen(t, h);
    expect(find.byKey(const Key('private-start')), findsOneWidget);
    await _snapshot(t, 'pribadi-mulai-$s');
    await t.enterText(find.byKey(const Key('private-opening')), '750000');
    await t.tap(find.byKey(const Key('private-start-button')));
    await settleScreen(t, h);
    expect(find.byType(Tetes), findsOneWidget);
    expect(find.text('Cuma kamu yang lihat.'), findsOneWidget);
    await _snapshot(t, 'pribadi-$s');
  });

  testWidgetsScaled('beberapa draf: sisanya satu ketukan', (t, s) async {
    await _home(t, s: s, seed: _seed(drafts: 3));
    expect(find.text('2 draf lagi ›'), findsOneWidget);
    await _snapshot(t, 'beranda-3-draf-$s');
  });

  testWidgets('streak: angka dan tujuh hari terakhirnya', (t) async {
    final h = await _home(t);
    final streak = find.byKey(const Key('streak'));
    expect(
        find.descendant(of: streak, matching: find.text('6')), findsOneWidget);
    await t.tap(streak);
    await settleScreen(t, h);
    expect(find.text('6 hari berturut-turut'), findsOneWidget);
    expect(find.bySemanticsLabel('Hari ini, tidak mencatat'), findsOneWidget);
    await _snapshot(t, 'streak');
  });

  testWidgets('Tetes melompat saat ada catatan baru, lalu tenang', (t) async {
    final h = await _home(t);
    TetesPainter painter() => t
        .widget<CustomPaint>(find.descendant(
            of: find.byType(Tetes), matching: find.byType(CustomPaint)))
        .painter! as TetesPainter;
    expect(painter().mood, TetesMood.senang);
    await t.runAsync(
        () => _txn(h.db, 'baru', 'makan', 1000, DateTime(2026, 11, 28, 11)));
    h.container.refreshMoneyProviders();
    for (var i = 0; i < 4; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(painter().mood, TetesMood.girang);
    await _snapshot(t, 'melompat');
    await settleScreen(t, h);
    expect(painter().mood, TetesMood.senang);
  });

  testWidgets('kurangi gerakan: Tetes diam', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _home(t);
    await t.pump(const Duration(seconds: 7));
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('lembar gelas', (t) async {
    final h = await _home(t);
    await t.ensureVisible(find.text('Belanja'));
    await settleScreen(t, h);
    await t.tap(find.text('Belanja'));
    await settleScreen(t, h);
    expect(find.text('sisa dari Rp 560.000'), findsOneWidget);
    await _snapshot(t, 'lembar-gelas');
  });

  test('bentuk gelas mengikuti nama', () {
    expect({
      for (final n in [
        'Makan',
        'Kopi',
        'Belanja bulanan',
        'Bensin',
        'Listrik & air',
        'Cicilan rumah',
        'Kesehatan',
        'SPP Sekolah',
        'Cairan',
        'Lain-lain',
      ])
        n: Vessel.forName(n),
    }, {
      'Makan': Vessel.mangkuk,
      'Kopi': Vessel.kopi,
      'Belanja bulanan': Vessel.keranjang,
      'Bensin': Vessel.jeriken,
      'Listrik & air': Vessel.lampu,
      'Cicilan rumah': Vessel.rumah,
      'Kesehatan': Vessel.botol,
      'SPP Sekolah': Vessel.tas,
      'Cairan': Vessel.gelas,
      'Lain-lain': Vessel.gelas,
    });
    expect(Vessel.forName('Dana darurat', wish: true), Vessel.tameng);
    expect(Vessel.forName('Bali', wish: true), Vessel.koper);
  });

  test('semua bentuk tergambar utuh di kanvas 100x100', () {
    for (final v in Vessel.values) {
      final b = v.body.getBounds();
      expect(const Rect.fromLTRB(0, 0, 100, 100).contains(b.topLeft), isTrue);
      expect(b.right <= 100 && b.bottom <= 100, isTrue, reason: v.name);
      expect(v.body.contains(v.face), isTrue, reason: v.name);
    }
    expect(() => svgPath('M0 0 A1 1'), throwsFormatException);
  });
}
