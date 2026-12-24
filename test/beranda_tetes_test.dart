// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/v2/svg_path.dart';
import 'package:nyatet/ui/widgets/tetes.dart';
import 'package:nyatet/ui/widgets/vessel.dart';

import 'helpers/screen_harness.dart';
import 'helpers/tetes_fixture.dart';

Future<HarnessHandle> _home(
  WidgetTester t, {
  double s = 1,
  Session session = bapak,
  Future<void> Function(AppDatabase)? seed,
}) =>
    pumpScreen(t, const HomeShell(),
        textScale: s,
        seed: false,
        session: session,
        seedExtra: seed ?? seedTetes(),
        overrides: [devToolsEnabledProvider.overrideWithValue(false)]);

TetesMood _mood(WidgetTester t) => t.widget<Tetes>(find.byType(Tetes)).mood;

void main() {
  setUpScreenHarness();
  setUpScreenshots();

  testWidgetsScaled('Beranda: jatah hari ini, asal angkanya, dan gelas',
      (t, s) async {
    final h = await _home(t, s: s);
    // Makan 2.000 + Belanja 408.000 + Transport 110.000 + Hiburan 210.000,
    // dibagi 3 hari (28–30 Nov).
    expect(find.text('Rp 243.300'), findsOneWidget);
    expect(_mood(t), TetesMood.senang);
    await snapshot(t, 'beranda-$s');
    await t.tap(find.byKey(const Key('jatah-hari-ini')));
    await settleScreen(t, h);
    expect(find.text('Jatah hari ini · 3 hari lagi'), findsOneWidget);
    expect(find.text('Dibagi 3 hari'), findsOneWidget);
    expect(find.text('Listrik'), findsOneWidget, reason: 'hanya di gelas');
    await snapshot(t, 'jatah-$s');
    await t.tapAt(const Offset(180, 20));
    await settleScreen(t, h);
    await t.drag(find.byType(ListView).first, const Offset(0, -600));
    await settleScreen(t, h);
    await snapshot(t, 'beranda-bawah-$s');
  });

  testWidgetsScaled('lewat jatah: Tetes cemas, angka minus', (t, s) async {
    await _home(t, s: s, seed: seedTetes(jajan: 400000, opening: 3000000));
    expect(_mood(t), TetesMood.cemas);
    expect(find.byKey(const Key('pindahkan')), findsOneWidget);
    expect(find.text('Belum dibagi, minus'), findsOneWidget);
    await snapshot(t, 'beranda-minus-$s');
  });

  testWidgetsScaled('tanpa draf dan dompet Pribadi', (t, s) async {
    final h = await _home(t, s: s, seed: seedTetes(drafts: 0));
    expect(find.text('Semua sudah dicatat!'), findsOneWidget);
    await snapshot(t, 'beranda-tanpa-draf-$s');
    await t.tap(find.byTooltip('Dompet Pribadi'));
    await settleScreen(t, h);
    expect(find.byKey(const Key('private-start')), findsOneWidget);
    await snapshot(t, 'pribadi-mulai-$s');
    await t.enterText(find.byKey(const Key('private-opening')), '750000');
    await t.tap(find.byKey(const Key('private-start-button')));
    await settleScreen(t, h);
    expect(find.byType(Tetes), findsOneWidget);
    expect(find.text('Cuma kamu yang lihat.'), findsOneWidget);
    await snapshot(t, 'pribadi-$s');
  });

  testWidgetsScaled('beberapa draf: sisanya satu ketukan', (t, s) async {
    await _home(t, s: s, seed: seedTetes(drafts: 3));
    expect(find.text('2 draf lagi ›'), findsOneWidget);
    await snapshot(t, 'beranda-3-draf-$s');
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
    await snapshot(t, 'streak');
  });

  testWidgets('Tetes melompat saat ada catatan baru, lalu tenang', (t) async {
    final h = await _home(t);
    TetesPainter painter() => t
        .widget<CustomPaint>(find.descendant(
            of: find.byType(Tetes), matching: find.byType(CustomPaint)))
        .painter! as TetesPainter;
    expect(painter().mood, TetesMood.senang);
    await t.runAsync(
        () => addTxn(h.db, 'baru', 'makan', 1000, DateTime(2026, 11, 28, 11)));
    h.container.refreshMoneyProviders();
    for (var i = 0; i < 4; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(painter().mood, TetesMood.girang);
    await snapshot(t, 'melompat');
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
    await snapshot(t, 'lembar-gelas');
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
