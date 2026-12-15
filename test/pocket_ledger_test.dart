import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/domain/pocket/pocket_ledger.dart';

final _cutover = DateTime.utc(2026, 12, 1);
final _day = DateTime.utc(2026, 12, 5);

Transaction _t(
  String type,
  double amount, {
  String? cat,
  String? goal,
  DateTime? date,
  bool deleted = false,
}) =>
    Transaction(
      id: 't${amount}_$type${cat ?? ''}${goal ?? ''}',
      date: date ?? _day,
      type: type,
      amount: amount,
      categoryId: cat,
      account: '',
      memberEmail: 'a@x.id',
      source: 'manual',
      goalId: goal,
      createdAt: _day,
      updatedAt: _day,
      isDeleted: deleted,
      isPrivate: false,
    );

PocketMove _m(double amount, PocketId from, PocketId to,
        {DateTime? date, bool deleted = false}) =>
    PocketMove(
      id: 'm$amount${to.encode()}',
      date: date ?? _day,
      amount: amount,
      fromPocket: from.encode(),
      toPocket: to.encode(),
      memberEmail: 'a@x.id',
      createdAt: _day,
      updatedAt: _day,
      isDeleted: deleted,
      isPrivate: false,
    );

PocketBalances _calc(List<Transaction> t, [List<PocketMove> m = const []]) =>
    computePockets(txns: t, moves: m, openingBalance: 0, cutover: _cutover);

void main() {
  const makan = CategoryPocket('makan');

  test('income lands in unallocated', () {
    final b = _calc([_t('in', 10000000)]);
    expect(b.unallocated, 10000000);
    expect(b.totalKas, 10000000);
  });

  test('move and spend', () {
    final b = _calc(
      [_t('in', 10000000), _t('out', 500000, cat: 'makan')],
      [_m(2000000, const Unallocated(), makan)],
    );
    expect(b.byPocket[makan], 1500000);
    expect(b.unallocated, 8000000);
  });

  test('goal spending uses goal pocket', () {
    final b = _calc([_t('out', 100000, goal: 'g1', cat: 'makan')]);
    expect(b.byPocket[const GoalPocket('g1')], -100000);
    expect(b.byPocket.containsKey(makan), isFalse);
  });

  test('out without category goes to empty-id pocket', () {
    final b = _calc([_t('out', 100)]);
    expect(b.byPocket[const CategoryPocket('')], -100);
  });

  test('transfer ignored', () {
    final b = _calc([
      _t('transfer', 5000),
      _t('goal_deposit', 5000),
      _t('goal_withdrawal', 5000),
    ]);
    expect(b.totalKas, 0);
    expect(b.unallocated, 0);
    expect(b.byPocket, isEmpty);
  });

  test('pre-cutover transactions ignored', () {
    final old = DateTime.utc(2026, 11, 30);
    final b = _calc([_t('in', 1000, date: old)]);
    expect(b.totalKas, 0);
    expect(b.byPocket, isEmpty);
  });

  test('moves count regardless of date (created after setup)', () {
    final old = DateTime.utc(2026, 11, 30);
    final b = _calc([], [_m(500, const Unallocated(), makan, date: old)]);
    expect(b.byPocket[makan], 500);
    expect(b.unallocated, -500);
  });

  test('same-day transaction counts only if created after setup', () {
    final setup = DateTime.utc(2026, 12, 5, 10);
    final day = DateTime.utc(2026, 12, 5);
    Transaction at(double amount, DateTime created) => Transaction(
          id: 'x$amount',
          date: day,
          type: 'in',
          amount: amount,
          account: '',
          memberEmail: 'a@x.id',
          source: 'manual',
          createdAt: created,
          updatedAt: created,
          isDeleted: false,
          isPrivate: false,
        );
    final b = computePockets(
      txns: [
        at(1000, DateTime.utc(2026, 12, 5, 9)),
        at(20, DateTime.utc(2026, 12, 5, 11)),
      ],
      moves: [],
      openingBalance: 0,
      cutover: setup,
    );
    expect(b.totalKas, 20);
    expect(countsSinceCutover(at(1, DateTime.utc(2026, 12, 5, 9)), setup),
        isFalse);
  });

  test('deleted rows ignored', () {
    final b = _calc(
      [_t('in', 1000, deleted: true)],
      [_m(500, const Unallocated(), makan, deleted: true)],
    );
    expect(b.totalKas, 0);
    expect(b.byPocket, isEmpty);
  });

  test('opening balance goes to unallocated', () {
    final b = computePockets(
        txns: [], moves: [], openingBalance: 700, cutover: _cutover);
    expect(b.totalKas, 700);
    expect(b.unallocated, 700);
  });

  test('invariant holds after income edited down', () {
    final b = _calc(
      [_t('in', 600000)],
      [_m(1000000, const Unallocated(), makan)],
    );
    expect(b.unallocated, -400000);
    final sum = b.byPocket.values.fold<double>(0, (a, c) => a + c);
    expect(b.totalKas, b.unallocated + sum);
  });

  test('PocketId round-trips encode/decode', () {
    for (final id in <PocketId>[
      const Unallocated(),
      const CategoryPocket('c1'),
      const CategoryPocket(''),
      const GoalPocket('g1'),
    ]) {
      expect(PocketId.decode(id.encode()), id);
      expect(PocketId.decode(id.encode()).hashCode, id.hashCode);
    }
    expect(const Unallocated().encode(), 'unallocated');
    expect(const CategoryPocket('c1').encode(), 'cat:c1');
    expect(const GoalPocket('g1').encode(), 'goal:g1');
  });
}
