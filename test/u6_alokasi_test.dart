// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/allocation_screen.dart';

import 'helpers/screen_harness.dart';

/// Data tetap: Nov 2026 masuk Rp 10.000.000; Okt 2026 punya alokasi sendiri.
Future<void> _seed(
  AppDatabase db, {
  bool novAllocations = true,
  bool octAllocations = true,
}) async {
  final cats = await db.select(db.categories).get();
  String id(String name) => cats.firstWhere((c) => c.name == name).id;
  final repo = TransactionRepository(db);
  Future<void> tx(String type, double amount, String? cat) async {
    await repo.create(
      date: DateTime(2026, 11, 10, 12),
      type: type,
      amount: amount,
      memberEmail: 'bapak@example.com',
      source: TransactionSource.manual,
      categoryId: cat,
    );
  }

  await tx(TransactionType.inFlow, 10000000, id('Gaji'));
  await tx(TransactionType.outFlow, 2080000, id('Makan'));
  await tx(TransactionType.outFlow, 860000, id('Transport'));
  await tx(TransactionType.outFlow, 1120000, id('Sekolah'));
  await tx(TransactionType.outFlow, 150000, id('Kesehatan'));
  await tx(TransactionType.outFlow, 399000, id('Hiburan'));
  await tx(TransactionType.goalDeposit, 500000, null);

  Future<void> alloc(String month, String cat, double v) =>
      db.into(db.budgets).insert(
            BudgetsCompanion.insert(
              id: 'b-$month-$cat',
              month: month,
              categoryId: id(cat),
              type: const Value(BudgetType.allocation),
              allocatedAmount: Value(v),
              updatedAt: Value(DateTime.utc(2026, 11, 1)),
            ),
          );
  if (novAllocations) {
    await alloc('2026-11', 'Makan', 2000000);
    await alloc('2026-11', 'Transport', 1000000);
    await alloc('2026-11', 'Sekolah', 2500000);
    await alloc('2026-11', 'Kesehatan', 700000);
    await alloc('2026-11', 'Hiburan', 500000);
  }
  if (octAllocations) {
    await alloc('2026-10', 'Makan', 1800000);
    await alloc('2026-10', 'Transport', 900000);
  }
}

Future<String> _catId(HarnessHandle h, WidgetTester t, String name) async {
  final cats = await t.runAsync(() => h.db.select(h.db.categories).get());
  return cats!.firstWhere((c) => c.name == name).id;
}

void main() {
  setUpScreenHarness();

  testWidgetsScaled(
      'urut rasio, tag hanya ≥80%, Sisa/Lewat, tanpa kategori masuk',
      (t, scale) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: scale, seed: false, seedExtra: _seed);

    expect(find.text('Nov 2026 ▾'), findsOneWidget);
    expect(find.byTooltip('Kategori & budget'), findsOneWidget);
    expect(find.text('Salin dari Okt 2026'), findsOneWidget);

    // Kategori masuk (Gaji) tidak muncul.
    expect(find.text('Gaji'), findsNothing);

    // Urutan: Makan 104% > Transport 86% > Hiburan 79,8% > Sekolah 44,8% >
    // Kesehatan 21,4% (kategori tanpa alokasi di bawah).
    Future<double> top(String name) async => t
        .getTopLeft(find.byKey(Key('alokasi-row-${await _catId(h, t, name)}')))
        .dy;
    final ys = [
      for (final n in ['Makan', 'Transport', 'Hiburan', 'Sekolah', 'Kesehatan'])
        await top(n),
    ];
    // Hanya pastikan urutan relatif; baris di luar layar tetap terukur.
    expect(ys, orderedEquals([...ys]..sort()));

    // Tag: Makan merah, Transport amber, sisanya tanpa tag.
    expect(find.text('▲ 104%'), findsOneWidget);
    expect(find.text('▲ 86%'), findsOneWidget);
    expect(find.textContaining('79%'), findsNothing);
    expect(find.textContaining('%'), findsNWidgets(2));

    // Sisa / Lewat lengkap.
    expect(find.text('Lewat Rp 80.000'), findsOneWidget);
    expect(find.text('Sisa Rp 140.000'), findsOneWidget);
    expect(find.text('2.080.000 / 2.000.000'), findsOneWidget);

    // Kartu atas: Masuk, belum dialokasikan = masuk − Σ alokasi (D-19).
    expect(find.text('Masuk Rp 10.000.000'), findsOneWidget);
    expect(find.text('Belum Rp 2,8 jt'), findsOneWidget);
    expect(find.text('Tujuan Rp 500 rb'), findsOneWidget);
    expect(find.byKey(const Key('bar-alokasi')), findsOneWidget);
    expect(find.byKey(const Key('bar-tujuan')), findsOneWidget);
    expect(find.byKey(const Key('bar-belum')), findsOneWidget);
    expect(find.textContaining('Lewat'), findsOneWidget); // sub Makan
    expect(find.byKey(const Key('alokasi-rencana')), findsNothing);

    // alokasi + tujuan + belum = masuk (SPEC), bar sesuai angka label.
    expect(6700000 + 500000 + 2800000, 10000000);
    final bar = find.byKey(const Key('alokasi-bar'));
    double w(String k) =>
        t.getSize(find.byKey(Key(k))).width / t.getSize(bar).width;
    expect(w('bar-alokasi'), closeTo(0.67, 0.01));
    expect(w('bar-tujuan'), closeTo(0.05, 0.01));
    expect(w('bar-belum'), closeTo(0.28, 0.01));
  });

  testWidgetsScaled('belum negatif: Lewat merah dengan ▲, tanpa segmen kosong',
      (t, scale) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: scale, seed: false, seedExtra: (db) async {
      await _seed(db);
      final cats = await db.select(db.categories).get();
      await db.into(db.budgets).insert(
            BudgetsCompanion.insert(
              id: 'over',
              month: '2026-11',
              categoryId: cats.firstWhere((c) => c.name == 'Cicilan').id,
              type: const Value(BudgetType.allocation),
              allocatedAmount: const Value(4000000),
              updatedAt: Value(DateTime.utc(2026, 11, 1)),
            ),
          );
    });
    // 10 jt − 10,7 jt − 0,5 jt = −1,2 jt
    expect(find.text('▲ Lewat Rp 1,2 jt'), findsOneWidget);
    expect(find.byKey(const Key('bar-belum')), findsNothing);
    h.expectNoErrors();
  });

  testWidgetsScaled(
      'total > masuk: menurunkan tetap bisa disimpan, menaikkan tidak',
      (t, scale) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: scale, seed: false, seedExtra: (db) async {
      await _seed(db);
      final cats = await db.select(db.categories).get();
      await db.into(db.budgets).insert(
            BudgetsCompanion.insert(
              id: 'over',
              month: '2026-11',
              categoryId: cats.firstWhere((c) => c.name == 'Cicilan').id,
              type: const Value(BudgetType.allocation),
              allocatedAmount: const Value(4000000),
              updatedAt: Value(DateTime.utc(2026, 11, 1)),
            ),
          );
    });
    final id = await _catId(h, t, 'Makan');
    FilledButton save() => t.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Simpan alokasi'));

    await t.longPress(find.byKey(Key('alokasi-row-$id')));
    await settleScreen(t, h);
    // Menaikkan (2 jt → 2,5 jt) saat total sudah > masuk: ditolak.
    await t.enterText(find.byType(TextField), '2500000');
    await settleScreen(t, h);
    expect(find.byKey(const Key('alokasi-dialog-over')), findsOneWidget);
    expect(save().onPressed, isNull);
    // Menurunkan (2 jt → 1,5 jt): total masih 10,2 jt > 10 jt, tetap boleh.
    await t.enterText(find.byType(TextField), '1500000');
    await settleScreen(t, h);
    expect(find.byKey(const Key('alokasi-dialog-over')), findsOneWidget);
    expect(save().onPressed, isNotNull);
    await t.tap(find.text('Simpan alokasi'));
    await settleScreen(t, h);
    expect(find.text('2.080.000 / 1.500.000'), findsOneWidget);
  });

  testWidgetsScaled('masuk 0 dengan alokasi: label Rencana', (t, scale) async {
    await pumpScreen(t, const AllocationScreen(), textScale: scale, seed: false,
        seedExtra: (db) async {
      await _seed(db);
      await (db.delete(db.transactions)
            ..where((x) => x.type.equals(TransactionType.inFlow)))
          .go();
    });
    expect(find.byKey(const Key('alokasi-rencana')), findsOneWidget);
  });

  test('sortAllocationLines: rasio menurun, tanpa alokasi terakhir', () {
    Category c(String n) => Category(
          id: n,
          name: n,
          type: TransactionType.outFlow,
          updatedAt: DateTime.utc(2026),
          icon: '',
          isActive: true,
        );
    final sorted = sortAllocationLines([
      AllocationLine(category: c('B'), allocation: 100, spent: 10),
      AllocationLine(category: c('Z'), allocation: null, spent: 999),
      AllocationLine(category: c('A'), allocation: 100, spent: 150),
      AllocationLine(category: c('C'), allocation: 100, spent: 80),
    ]);
    expect(sorted.map((l) => l.category.name), ['A', 'C', 'B', 'Z']);
    expect(sorted[1].showTag, isTrue);
    expect(sorted[2].showTag, isFalse);
    expect(
      AllocationLine(category: c('X'), allocation: 1000, spent: 996).percent,
      99,
    );
  });

  testWidgetsScaled(
      'ketuk baris = sheet asal-usul, Buka di Transaksi bawa filter',
      (t, scale) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    final id = await _catId(h, t, 'Makan');
    await t.tap(find.byKey(Key('alokasi-row-$id')));
    await settleScreen(t, h);
    expect(find.textContaining('terpakai = Σ trx Makan'), findsOneWidget);
    expect(find.text('Buka di Transaksi'), findsOneWidget);

    await t.tap(find.text('Buka di Transaksi'));
    await settleScreen(t, h);
    expect(h.container.read(txCategoryFilterProvider), id);
    expect(h.container.read(txTypeFilterProvider), TransactionType.outFlow);
    expect(h.container.read(homeTabProvider), 1);
    expect(h.container.read(selectedMonthProvider), kHarnessMonth);
  });

  testWidgetsScaled('tekan lama → dialog → simpan → angka berubah',
      (t, scale) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    final id = await _catId(h, t, 'Makan');
    expect(find.text('2.080.000 / 2.000.000'), findsOneWidget);

    await t.longPress(find.byKey(Key('alokasi-row-$id')));
    await settleScreen(t, h);
    expect(find.text('Alokasi Makan'), findsOneWidget);

    // Total di atas masuk → peringatan eksplisit sebelum simpan.
    await t.enterText(find.byType(TextField), '6000000');
    await settleScreen(t, h);
    expect(find.byKey(const Key('alokasi-dialog-over')), findsOneWidget);
    expect(
        find.textContaining('▲ Total alokasi melebihi masuk'), findsOneWidget);
    expect(
      t
          .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Simpan alokasi'))
          .onPressed,
      isNull,
    );

    await t.enterText(find.byType(TextField), '2500000');
    await settleScreen(t, h);
    expect(find.byKey(const Key('alokasi-dialog-over')), findsNothing);
    expect(
      t
          .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Simpan alokasi'))
          .onPressed,
      isNotNull,
    );
    await t.tap(find.text('Simpan alokasi'));
    await settleScreen(t, h);

    expect(find.text('2.080.000 / 2.500.000'), findsOneWidget);
    expect(find.text('Sisa Rp 420.000'), findsOneWidget);
    // Makan 83% → amber; Belum = 10 jt − 7,2 jt − 0,5 jt.
    expect(find.text('▲ 83%'), findsOneWidget);
    expect(find.text('Belum Rp 2,3 jt'), findsOneWidget);
  });

  testWidgetsScaled('salin dari bulan lalu: bulan kosong → langsung tersalin',
      (t, scale) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: scale,
        seed: false,
        seedExtra: (db) => _seed(db, novAllocations: false));
    expect(find.text('Belum Rp 9,5 jt'), findsOneWidget);
    await t.tap(find.byKey(const Key('alokasi-salin')));
    await settleScreen(t, h);
    expect(find.textContaining('Timpa alokasi'), findsNothing);
    expect(find.text('2 alokasi disalin dari Okt 2026'), findsOneWidget);
    expect(find.text('2.080.000 / 1.800.000'), findsOneWidget);
    expect(find.text('860.000 / 900.000'), findsOneWidget);
    // 10 jt − 2,7 jt − 0,5 jt
    expect(find.text('Belum Rp 6,8 jt'), findsOneWidget);
  });

  testWidgetsScaled('salin: bulan sudah punya alokasi → konfirmasi timpa',
      (t, scale) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: scale, seed: false, seedExtra: _seed);
    await t.tap(find.byKey(const Key('alokasi-salin')));
    await settleScreen(t, h);
    expect(find.text('Timpa alokasi Nov 2026?'), findsOneWidget);

    // Batal = tidak ada perubahan.
    await t.tap(find.text('Batal'));
    await settleScreen(t, h);
    expect(find.text('2.080.000 / 2.000.000'), findsOneWidget);

    await t.tap(find.byKey(const Key('alokasi-salin')));
    await settleScreen(t, h);
    await t.tap(find.text('Timpa'));
    await settleScreen(t, h);
    expect(find.text('2.080.000 / 1.800.000'), findsOneWidget);
    // Kategori lain di bulan ini dibiarkan.
    expect(find.text('1.120.000 / 2.500.000'), findsOneWidget);
  });

  testWidgetsScaled('salin melebihi masuk: ditolak, tidak ada yang ditulis',
      (t, scale) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: scale, seed: false, seedExtra: (db) async {
      await _seed(db, novAllocations: false, octAllocations: false);
      final cats = await db.select(db.categories).get();
      await db.into(db.budgets).insert(
            BudgetsCompanion.insert(
              id: 'big',
              month: '2026-10',
              categoryId: cats.firstWhere((c) => c.name == 'Makan').id,
              type: const Value(BudgetType.allocation),
              allocatedAmount: const Value(12000000),
              updatedAt: Value(DateTime.utc(2026, 10, 1)),
            ),
          );
    });
    await t.tap(find.byKey(const Key('alokasi-salin')));
    await settleScreen(t, h);
    expect(find.textContaining('Tidak disalin — alokasi lebih Rp 2.000.000'),
        findsOneWidget);
    expect(find.text('2.080.000 / –'), findsOneWidget);
    expect(find.text('Belum Rp 9,5 jt'), findsOneWidget);
  });

  testWidgetsScaled('anak: read-only, tanpa salin/edit', (t, scale) async {
    final h = await pumpScreen(
      t,
      const AllocationScreen(),
      textScale: scale,
      seed: false,
      seedExtra: _seed,
      session: const Session(email: 'anak@example.com', role: 'member'),
    );
    expect(find.byKey(const Key('alokasi-salin')), findsNothing);
    expect(find.byTooltip('Kategori & budget'), findsNothing);
    expect(find.text('Hanya admin yang bisa mengubah alokasi'), findsOneWidget);
    final id = await _catId(h, t, 'Makan');
    await t.longPress(find.byKey(Key('alokasi-row-$id')));
    await settleScreen(t, h);
    expect(find.text('Alokasi Makan'), findsNothing);
  });
}
