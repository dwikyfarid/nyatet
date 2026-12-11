import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/domain/gamification.dart';

MonthBudget _m(Map<String, double> a, Map<String, double> s) =>
    MonthBudget(allocated: a, spent: s);

void main() {
  test('bintang = bulan beruntun aman (terbaru dulu), maks 5', () {
    final g = computeGamification([
      _m({'makan': 100, 'dapur': 200}, {'makan': 90, 'dapur': 250}),
      _m({'makan': 100, 'dapur': 200}, {'makan': 100, 'dapur': 100}),
      _m({'makan': 100}, {'makan': 150}),
    ]);
    expect(g.stars['makan'], 2);
    expect(g.stars.containsKey('dapur'), isFalse);
    expect(g.safeMonths, 1);
    expect(g.level, 1);
  });

  test('level naik tiap 2 bulan aman', () {
    final safe = _m({'makan': 100}, {'makan': 10});
    final g = computeGamification(List.filled(6, safe));
    expect(g.stars['makan'], 5);
    expect(g.safeMonths, 6);
    expect(g.level, 4);
  });

  test('bulan tanpa alokasi bukan bulan aman', () {
    final g = computeGamification([
      _m({}, {'makan': 10})
    ]);
    expect(g.safeMonths, 0);
    expect(g.stars, isEmpty);
  });

  test('misi bulanan', () {
    const m = MonthlyMission(safe: 9, total: 10);
    expect(m.progress, 0.9);
    expect(m.complete, isFalse);
    expect(const MonthlyMission(safe: 3, total: 3).complete, isTrue);
  });
}
