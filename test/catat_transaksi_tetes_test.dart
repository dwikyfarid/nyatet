// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/pocket_detail_screen.dart';
import 'package:nyatet/ui/screens/quick_add_screen.dart';
import 'package:nyatet/ui/widgets/tetes.dart';
import 'package:nyatet/ui/widgets/tetes_controls.dart';

import 'helpers/screen_harness.dart';
import 'helpers/tetes_fixture.dart';

Future<HarnessHandle> _home(WidgetTester t, {double s = 1, bool seed = true}) =>
    pumpScreen(t, const HomeShell(), textScale: s, seed: false, session: bapak,
        seedExtra: (db) async {
      if (!seed) return;
      await seedTetes(drafts: 0)(db);
      await db.into(db.categories).insert(
          CategoriesCompanion.insert(id: 'gaji', name: 'Gaji', type: 'in'));
      for (final (id, type, cat, amount, merchant, day) in const [
        ('gaji1', 'in', 'gaji', 6500000.0, 'Gaji Bapak', 25),
        ('isi', 'transfer', null, 200000.0, 'Isi saldo GoPay', 26),
        ('konser', 'out', 'hibur', 600000.0, 'Tiket konser', 28),
      ]) {
        final at = DateTime(2026, 11, day, 10, 42);
        await db.into(db.transactions).insert(TransactionsCompanion.insert(
              id: id,
              date: at,
              type: type,
              amount: amount,
              categoryId: Value(cat),
              merchant: Value(merchant),
              txnNo: Value('TRX-2026-$id'),
              memberEmail: 'bapak@example.com',
              source: 'notif',
              createdAt: at,
              updatedAt: at,
            ));
      }
      for (final (i, (from, to, amount, private)) in const [
        ('unallocated', 'cat:makan', 500000.0, false),
        ('unallocated', 'cat:trans', 150000.0, false),
        ('cat:hibur', 'cat:listrik', 100000.0, false),
        // Tuang di dompet Pribadi tidak boleh muncul di Keluarga.
        ('unallocated', 'cat:makan', 7000.0, true),
      ].indexed) {
        final at = DateTime(2026, 11, 20 + i, 9);
        await db.into(db.pocketMoves).insert(PocketMovesCompanion.insert(
              id: 'm$i',
              date: at,
              fromPocket: from,
              toPocket: to,
              amount: amount,
              isPrivate: Value(private),
              memberEmail: 'bapak@example.com',
              createdAt: at,
              updatedAt: at,
            ));
      }
    }, overrides: [devToolsEnabledProvider.overrideWithValue(false)]);

Future<void> _openTab(WidgetTester t, HarnessHandle h, int tab) async {
  h.container.read(homeTabProvider.notifier).state = tab;
  await settleScreen(t, h);
}

/// Tetes di layar yang sedang tampil.
TetesMood _mood(WidgetTester t) =>
    t.widget<Tetes>(find.byType(Tetes).first).mood;

Future<List<Transaction>> _rows(WidgetTester t, HarnessHandle h) async =>
    (await t.runAsync(() => h.db.select(h.db.transactions).get()))!;

void main() {
  setUpScreenHarness();
  setUpScreenshots();

  testWidgetsScaled('Catat: isi, tahan, Glek, lalu Batal', (t, s) async {
    final h = await _home(t, s: s);
    final before = (await _rows(t, h)).length;
    await t.tap(find.byTooltip('Catat'));
    await settleScreen(t, h);
    expect(_mood(t), TetesMood.tidur);
    await snapshot(t, 'catat-kosong-$s');

    await tapDigits(t, ['3', '5', '000']);
    await t.tap(find.bySemanticsLabel('Gelas Makan'));
    await settleScreen(t, h);
    expect(find.text('Rp 35.000'), findsOneWidget);
    expect(_mood(t), TetesMood.senang);
    await snapshot(t, 'catat-$s');

    // Ketukan biasa tidak mencatat.
    await t.tap(find.byKey(const Key('catat-simpan')));
    await settleScreen(t, h);
    expect(await _rows(t, h), hasLength(before));

    await holdToSave(t);
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('glek')), findsOneWidget);
    expect(find.text('Makan 35 rb tercatat'), findsOneWidget);
    await snapshot(t, 'glek-$s');
    await t.tap(find.byKey(const Key('glek')));
    await settleScreen(t, h);
    expect(find.byType(QuickAddScreen), findsNothing);
    expect(await _rows(t, h), hasLength(before + 1));

    await t.tap(find.text('Batal'));
    await settleScreen(t, h);
    final row = (await _rows(t, h)).singleWhere((r) => r.amount == 35000);
    expect(row.isDeleted, isTrue);
  });

  testWidgetsScaled('Catat tanpa nominal: Tetes cemas, tidak tersimpan',
      (t, s) async {
    final h = await _home(t, s: s);
    final before = (await _rows(t, h)).length;
    await t.tap(find.byTooltip('Catat'));
    await settleScreen(t, h);
    await holdToSave(t);
    await settleScreen(t, h);
    expect(find.text('Nominal wajib diisi'), findsOneWidget);
    expect(_mood(t), TetesMood.cemas);
    expect(await _rows(t, h), hasLength(before));
    await t.tap(find.byKey(const Key('catat-jenis-Pindah')));
    await settleScreen(t, h);
    expect(find.bySemanticsLabel('Gelas Makan'), findsNothing);
    await snapshot(t, 'catat-pindah-$s');
  });

  testWidgets('Catat muat di HP kecil', (t) async {
    final h = await _home(t, s: 1.3);
    t.view.physicalSize = const Size(320 * 3, 568 * 3);
    await settleScreen(t, h);
    await t.tap(find.byTooltip('Catat'));
    await settleScreen(t, h);
    await tapDigits(t, ['1', '2', '3', '000', '000']);
    await settleScreen(t, h);
    await snapshot(t, 'catat-hp-kecil');
  });

  testWidgetsScaled('Transaksi: total per tab dan asal angkanya', (t, s) async {
    final h = await _home(t, s: s);
    await _openTab(t, h, 1);
    // 6 hari × (5.000 + 18.000 + 12.000 + 30.000) + konser 600.000.
    expect(find.text('Rp 990.000'), findsOneWidget);
    expect(find.text('25 transaksi'), findsOneWidget);
    await snapshot(t, 'transaksi-$s');
    await t.tap(find.byKey(const Key('tx-result-summary')));
    await settleScreen(t, h);
    expect(find.text('Hiburan'), findsOneWidget);
    await snapshot(t, 'transaksi-asal-$s');
    await t.tapAt(const Offset(180, 10));
    await settleScreen(t, h);

    await t.drag(find.byType(CustomScrollView), const Offset(0, -420));
    await settleScreen(t, h);
    expect(t.getTopLeft(find.byKey(const Key('tx-tab-Semua'))).dy, lessThan(20),
        reason: 'tab tetap terlihat saat menggulir');
    await snapshot(t, 'transaksi-gulir-$s');
    await t.drag(find.byType(CustomScrollView), const Offset(0, 900));
    await settleScreen(t, h);

    await t.tap(find.byKey(const Key('tx-tab-Masuk')));
    await settleScreen(t, h);
    expect(find.text('+Rp 6.500.000'), findsWidgets);
    await t.tap(find.byKey(const Key('tx-tab-Tuang')));
    await settleScreen(t, h);
    await snapshot(t, 'tuang-$s');
    expect(find.byKey(const Key('tuang-list')), findsOneWidget);
    expect(find.text('Rp 650.000'), findsOneWidget);
    expect(find.text('Rp 7.000'), findsNothing);
  });

  testWidgetsScaled('Filter gelas dan Pindah', (t, s) async {
    final h = await _home(t, s: s);
    await _openTab(t, h, 1);
    await t.tap(find.byKey(const Key('tx-filter')));
    await settleScreen(t, h);
    await t.tap(find.widgetWithText(TetesChip, 'Makan'));
    await settleScreen(t, h);
    expect(find.text('Lihat 6 transaksi'), findsOneWidget);
    await snapshot(t, 'filter-$s');
    await t.tap(find.text('Reset'));
    await settleScreen(t, h);
    await t.tap(find.widgetWithText(TetesChip, 'Pindah'));
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('filter-lihat')));
    await settleScreen(t, h);
    expect(find.text('Rp 200.000'), findsNWidgets(2), reason: 'total + baris');
    expect(find.text('Pindah, Nov 2026'), findsOneWidget);
  });

  testWidgetsScaled('Detail: gelas ke riwayatnya, hapus dengan alasan',
      (t, s) async {
    final h = await _home(t, s: s);
    await _openTab(t, h, 1);
    await t.tap(find.text('Tiket konser'));
    await settleScreen(t, h);
    expect(find.text('−Rp 600.000'), findsOneWidget);
    await snapshot(t, 'detail-$s');
    await t.tap(find.text('Hiburan'));
    await settleScreen(t, h);
    expect(find.byType(PocketDetailScreen), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await settleScreen(t, h);

    await t.tap(find.byTooltip('Ubah transaksi'));
    await settleScreen(t, h);
    await snapshot(t, 'ubah-$s');
    await t.tapAt(const Offset(180, 10));
    await settleScreen(t, h);

    await t.tap(find.text('Hapus'));
    await settleScreen(t, h);
    await t.tap(find.text('Dobel'));
    await settleScreen(t, h);
    await snapshot(t, 'hapus-$s');
    await t.tap(find.widgetWithText(FilledButton, 'Hapus').last);
    await settleScreen(t, h);
    expect(find.text('Tiket konser'), findsNothing);
    final row = (await _rows(t, h)).singleWhere((r) => r.id == 'konser');
    expect((row.isDeleted, row.deleteReason), (true, 'duplicate'));
  });

  testWidgetsScaled('Bulan kosong: Tetes tidur', (t, s) async {
    final h = await _home(t, s: s, seed: false);
    await _openTab(t, h, 1);
    expect(find.text('Tetes masih tidur'), findsOneWidget);
    expect(_mood(t), TetesMood.tidur);
    await snapshot(t, 'transaksi-kosong-$s');
  });
}
