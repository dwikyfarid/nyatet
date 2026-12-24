// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_repository.dart';
import 'package:nyatet/domain/wishlist_math.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/goals_screen.dart';
import 'package:nyatet/ui/screens/wish_form_screen.dart';

import 'helpers/screen_harness.dart';
import 'helpers/tetes_fixture.dart';

Future<void> _seed(AppDatabase db) async {
  await seedTetes()(db);
  Future<void> income(DateTime at, double amount) =>
      db.into(db.transactions).insert(TransactionsCompanion.insert(
            id: 'gaji-${at.month}',
            date: at,
            type: 'in',
            amount: amount,
            merchant: const Value('Gaji'),
            memberEmail: 'bapak@example.com',
            source: 'manual',
            createdAt: at,
            updatedAt: at,
          ));
  for (final (month, masuk, keluar) in const [
    (8, 9000000.0, 7380000.0),
    (9, 9000000.0, 6660000.0),
    (10, 9000000.0, 8460000.0),
  ]) {
    await income(DateTime(2026, month, 1, 9), masuk);
    await addTxn(
        db, 'lama$month', 'belanja', keluar, DateTime(2026, month, 9, 9));
  }
  await income(DateTime(2026, 11, 1, 9), 9500000);
  await addTxn(db, 'konser', 'hibur', 600000, DateTime(2026, 11, 20, 19));

  Future<void> goal(String id, String name, double price, double each) =>
      db.into(db.goals).insert(GoalsCompanion.insert(
            id: id,
            name: name,
            targetAmount: price,
            monthlyAllocation: each,
            rhythmAmount: Value(each),
            updatedAt: DateTime(2026, 11),
          ));
  await goal('sekolah', 'Dana sekolah', 10000000, 400000);
  await goal('darurat', 'Dana darurat', 20000000, 1000000);
  await goal('libur', 'Liburan keluarga', 3000000, 0);
  final pockets = PocketRepository(db, FamilySettingsRepository(db));
  Future<void> pour(String goal, double amount) => pockets.move(
        policy: tetesAdmin,
        from: const Unallocated(),
        to: GoalPocket(goal),
        amount: amount,
      );
  await pour('sekolah', 400000);
  await pour('libur', 3000000);
  // Jam nyata dipindah ke bulan yang dipakai tes.
  await db.customStatement(
      'UPDATE pocket_moves SET date = ? WHERE to_pocket LIKE ?',
      [DateTime(2026, 10, 28, 10).millisecondsSinceEpoch ~/ 1000, 'goal:%']);
}

Future<HarnessHandle> _open(WidgetTester t, int tab, {double s = 1}) async {
  final h = await pumpScreen(t, const HomeShell(),
      textScale: s,
      seed: false,
      session: bapak,
      seedExtra: _seed,
      overrides: [devToolsEnabledProvider.overrideWithValue(false)]);
  h.container.read(homeTabProvider.notifier).state = tab;
  await settleScreen(t, h);
  return h;
}

Future<void> _hold(WidgetTester t, HarnessHandle h, Key key) async {
  await t.ensureVisible(find.byKey(key));
  await settleScreen(t, h);
  final g = await t.startGesture(t.getCenter(find.byKey(key)));
  await t.pump(const Duration(milliseconds: 100));
  await t.pump(const Duration(milliseconds: 600));
  await g.up();
  await settleScreen(t, h);
}

void main() {
  setUpScreenHarness();
  setUpScreenshots();

  testWidgetsScaled('Laporan: persen, asal angka, dan rincian', (t, s) async {
    final h = await _open(t, 2, s: s);
    // 390.000 + 600.000 dari 9.500.000.
    expect(find.text('10%'), findsNWidgets(2));
    await snapshot(t, 'laporan-$s');
    await t.tap(find.byKey(const Key('laporan-persen')));
    await settleScreen(t, h);
    expect(find.text('Rp 990.000'), findsWidgets);
    expect(find.text('dibagi Masuk'), findsOneWidget);
    await snapshot(t, 'laporan-asal-$s');
    await t.tapAt(const Offset(20, 20));
    await settleScreen(t, h);

    await t.scrollUntilVisible(find.byKey(const Key('laporan-rincian')), 200,
        scrollable: find
            .descendant(
                of: find.byType(ListView), matching: find.byType(Scrollable))
            .first);
    await settleScreen(t, h);
    await snapshot(t, 'laporan-bawah-$s');
    await t.tap(find.byKey(const Key('laporan-rincian')));
    await settleScreen(t, h);
    await snapshot(t, 'rincian-$s');
    await t.tap(find.text('Tahun'));
    await settleScreen(t, h);
    await snapshot(t, 'rincian-tahun-$s');
    await t.tap(find.text('Hari'));
    await settleScreen(t, h);
    await snapshot(t, 'rincian-hari-$s');
    await t.tap(find.text('Bulan'));
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('dash-tile-Keluar')));
    await settleScreen(t, h);
    expect(find.text('25 transaksi, keluar Rp 990.000'), findsOneWidget);
    await snapshot(t, 'rincian-daftar-$s');
    await t.tap(find.byKey(const Key('level-filter')));
    await settleScreen(t, h);
    await snapshot(t, 'rincian-filter-$s');
  });

  testWidgets('Ditimba menghitung timba lewat gelas, sama di dua layar',
      (t) async {
    final h = await _open(t, 2);
    h.container.read(selectedMonthProvider.notifier).state = '2026-10';
    await settleScreen(t, h);
    expect(find.text('3,4 jt'), findsOneWidget);
    await t.tap(find.byKey(const Key('laporan-ditimba')));
    await settleScreen(t, h);
    expect(find.text('Rp 3.400.000'), findsOneWidget);
    expect(find.text('Dana sekolah'), findsOneWidget);
    expect(find.textContaining('2 kali timba'), findsOneWidget);
    await t.tapAt(const Offset(20, 20));
    await settleScreen(t, h);
    await t.ensureVisible(find.byKey(const Key('laporan-rincian')));
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('laporan-rincian')));
    await settleScreen(t, h);
    expect(find.text('Rp 3.400.000'), findsOneWidget);
    // 9.000.000 − 8.460.000 − 3.400.000.
    expect(find.textContaining('2.860.000'), findsOneWidget);
  });

  testWidgetsScaled('Wishlist: kartu, detail, tahan untuk timba, Batal',
      (t, s) async {
    final h = await _open(t, 3, s: s);
    expect(find.text('Rp 3.400.000'), findsOneWidget);
    expect(find.text('Tercapai!'), findsOneWidget);
    await snapshot(t, 'wishlist-$s');
    await t.tap(find.text('Dana sekolah'));
    await settleScreen(t, h);
    expect(find.text('4%'), findsOneWidget);
    expect(find.text('Ditimba'), findsOneWidget);
    await snapshot(t, 'impian-$s');

    // Ketukan biasa tidak menuang.
    await t.tap(find.byKey(const Key('wish-timba')));
    await settleScreen(t, h);
    expect(find.text('Rp 400.000'), findsOneWidget);
    await _hold(t, h, const Key('wish-timba'));
    expect(find.text('Rp 800.000'), findsOneWidget);
    expect(find.text('Dana sekolah +400 rb'), findsOneWidget);
    await snapshot(t, 'impian-ditimba-$s');
    await t.tap(find.text('Batal'));
    await settleScreen(t, h);
    expect(find.text('Rp 400.000'), findsOneWidget);
  });

  testWidgetsScaled('Impian baru: sekali timba dan bulan saling menghitung',
      (t, s) async {
    final h = await _open(t, 3, s: s);
    await t.tap(find.byTooltip('Tambah impian'));
    await settleScreen(t, h);
    expect(t.widget<FilledButton>(find.byKey(const Key('wish-save'))).onPressed,
        isNull);
    await t.tap(find.bySemanticsLabel('Umroh'));
    await settleScreen(t, h);
    await t.enterText(find.byKey(const Key('wish-price')), '35000000');
    await t.ensureVisible(find.byKey(const Key('wish-rhythm-amount')));
    await t.enterText(find.byKey(const Key('wish-rhythm-amount')), '1000000');
    await settleScreen(t, h);
    // 35 bulan setelah Nov 2026.
    expect(find.text('Okt 2029', skipOffstage: false), findsOneWidget);
    await snapshot(t, 'impian-baru-$s');
    await t.tap(find.byKey(const Key('wish-save')));
    await settleScreen(t, h);
    expect(find.byType(WishFormScreen), findsNothing);
    final g = await t.runAsync(() => (h.db.select(h.db.goals)
          ..where((g) => g.name.equals('Umroh')))
        .getSingle());
    expect((g!.targetAmount, g.rhythmAmount, g.dueDate),
        (35000000, 1000000, null));
  });

  testWidgets('Ubah impian: harga baru tersimpan, uang terkumpul tetap',
      (t) async {
    final h = await _open(t, 3);
    await t.tap(find.text('Dana sekolah'));
    await settleScreen(t, h);
    await t.tap(find.byTooltip('Ubah impian'));
    await settleScreen(t, h);
    await t.enterText(find.byKey(const Key('wish-price')), '800000');
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('wish-save')));
    await settleScreen(t, h);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('Rp 400.000'), findsOneWidget);
    final queued = await t.runAsync(() => (h.db.select(h.db.syncQueue)
          ..where((q) => q.rowId.equals('sekolah')))
        .get());
    expect(queued!.map((q) => q.action), ['update']);
  });

  testWidgetsScaled('Wishlist kosong', (t, s) async {
    final h = await pumpScreen(t, const GoalsScreen(),
        textScale: s, seed: false, session: bapak);
    await snapshot(t, 'wishlist-kosong-$s');
    await t.tap(find.text('Tulis impian'));
    await settleScreen(t, h);
    expect(find.byType(WishFormScreen), findsOneWidget);
  });

  testWidgets('Laporan dan Wishlist muat di HP kecil', (t) async {
    final h = await _open(t, 2, s: 1.3);
    t.view.physicalSize = const Size(320 * 3, 568 * 3);
    await settleScreen(t, h);
    await t.ensureVisible(find.byKey(const Key('laporan-rincian')));
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('laporan-rincian')));
    await settleScreen(t, h);
    await snapshot(t, 'rincian-hp-kecil');
    await t.pageBack();
    h.container.read(homeTabProvider.notifier).state = 3;
    await settleScreen(t, h);
    await t.tap(find.text('Dana sekolah'));
    await settleScreen(t, h);
    await snapshot(t, 'impian-hp-kecil');
    await t.tap(find.byTooltip('Ubah impian'));
    await settleScreen(t, h);
  });

  test('nominal sekali timba dari bulan target', () {
    final now = DateTime(2026, 11, 28);
    double each(TimbaRhythm r) => timbaAmountFor(
          remaining: 6000000,
          rhythm: r,
          target: DateTime(2027, 5),
          now: now,
        );
    expect(each(TimbaRhythm.monthly), 1000000);
    // 185 hari sampai akhir Mei = 26 minggu.
    expect(each(TimbaRhythm.weekly), 231000);
    expect(each(TimbaRhythm.daily), 33000);
    for (final r in TimbaRhythm.values) {
      final c = timbaCountdown(
          remaining: 6000000,
          rhythm: r,
          rhythmAmount: each(r),
          monthlyAllocation: 0)!;
      expect(c.finishMonth(now).isAfter(DateTime(2027, 5)), isFalse);
    }
  });
}
