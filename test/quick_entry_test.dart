import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/quick_entry.dart';

var _n = 0;
final _now = DateTime(2026, 11, 28, 12);

Transaction _t(
  double amount, {
  String? merchant,
  String? note,
  String? cat = 'makan',
  String type = TransactionType.outFlow,
  String? goalId,
  int daysAgo = 1,
}) {
  final at = _now.subtract(Duration(days: daysAgo));
  return Transaction(
    id: 't${_n++}',
    date: at,
    type: type,
    amount: amount,
    categoryId: cat,
    account: '',
    merchant: merchant,
    note: note,
    memberEmail: 'a@example.com',
    source: TransactionSource.manual,
    goalId: goalId,
    createdAt: at,
    updatedAt: at,
    isDeleted: false,
    isPrivate: false,
  );
}

void main() {
  group('frequentEntries', () {
    List<FrequentEntry> run(List<Transaction> rows,
            {Set<String> cats = const {'makan', 'transport'}}) =>
        frequentEntries(rows, now: _now, categoryIds: cats);

    test('mengurutkan dari yang paling sering, sekali saja tidak masuk', () {
      final r = run([
        _t(5000, merchant: 'Parkir', cat: 'transport'),
        _t(5000, merchant: 'parkir ', cat: 'transport', daysAgo: 2),
        _t(5000, merchant: 'Parkir', cat: 'transport', daysAgo: 3),
        _t(25000, merchant: 'Sayur'),
        _t(25000, merchant: 'Sayur', daysAgo: 4),
        _t(90000, merchant: 'Pizza'),
      ]);
      expect(r.map((e) => e.label), ['Parkir', 'Sayur']);
      expect(r.first.amount, 5000);
      expect(r.first.categoryId, 'transport');
      expect(r.first.count, 3);
    });

    test('nominal berbeda = pilihan berbeda; sama sering → terbaru dulu', () {
      final r = run([
        _t(10000, merchant: 'Kopi', daysAgo: 9),
        _t(10000, merchant: 'Kopi', daysAgo: 8),
        _t(20000, merchant: 'Kopi', daysAgo: 3),
        _t(20000, merchant: 'Kopi', daysAgo: 2),
      ]);
      expect(r.map((e) => e.amount), [20000, 10000]);
    });

    test('tanpa nama tempat memakai catatan, lalu kosong', () {
      final r = run([
        _t(8000, note: 'Jajan anak'),
        _t(8000, note: 'Jajan anak'),
        _t(7000),
        _t(7000),
        _t(7000),
      ]);
      expect(r.map((e) => e.label), [null, 'Jajan anak']);
    });

    test('hanya pengeluaran biasa di kategori aktif, 60 hari terakhir', () {
      expect(
        run([
          for (var i = 0; i < 2; i++) ...[
            _t(1, merchant: 'Gaji', type: TransactionType.inFlow),
            _t(2, merchant: 'Tujuan', goalId: 'g'),
            _t(3, merchant: 'Tanpa kategori', cat: null),
            _t(4, merchant: 'Nonaktif', cat: 'lama'),
            _t(5, merchant: 'Dulu', daysAgo: 61),
          ],
        ]),
        isEmpty,
      );
    });

    test('paling banyak empat', () {
      expect(
        run([
          for (var i = 1; i <= 6; i++) ...[
            _t(i * 1000, merchant: 'M$i'),
            _t(i * 1000, merchant: 'M$i'),
          ],
        ]),
        hasLength(4),
      );
    });
  });

  group('quickAmounts', () {
    test('tanpa riwayat memakai nominal umum, urut naik', () {
      expect(quickAmounts(const [], 'makan'),
          [10000, 20000, 25000, 50000, 75000, 100000, 200000]);
    });

    test('nominal yang sering dipakai di kategori ini ikut, tetap tujuh', () {
      final r = quickAmounts([
        _t(18000),
        _t(18000),
        _t(35000),
        _t(35000),
        _t(999, cat: 'transport'),
        _t(999, cat: 'transport'),
      ], 'makan');
      expect(r, hasLength(7));
      expect(r, containsAll([18000, 35000]));
      expect(r, isNot(contains(999)));
      expect(r, [...r]..sort());
    });
  });
}
