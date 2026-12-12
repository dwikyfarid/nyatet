import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/allocation_repository.dart';
import 'package:nyatet/domain/goal_math.dart';

void main() {
  final now = DateTime(2026, 11, 28, 12);

  group('monthsLeft', () {
    test('tenggat bulan ini → 1', () {
      expect(GoalMath.monthsLeft(DateTime(2026, 11, 30), now), 1);
    });
    test('tenggat lewat → 1', () {
      expect(GoalMath.monthsLeft(DateTime(2026, 3, 1), now), 1);
    });
    test('bulan depan → 2, Mar 2027 → 5 (inklusif)', () {
      expect(GoalMath.monthsLeft(DateTime(2026, 12, 1), now), 2);
      expect(GoalMath.monthsLeft(DateTime(2027, 3, 1), now), 5);
    });
  });

  group('neededPerMonth', () {
    test('kurang ÷ sisa bulan, dibulatkan ke atas', () {
      expect(
          GoalMath.neededPerMonth(
              remaining: 3800000, due: DateTime(2026, 12), now: now),
          1900000);
      expect(
          GoalMath.neededPerMonth(
              remaining: 10, due: DateTime(2027, 1), now: now),
          4); // 10 ÷ 3 = 3,33 → 4
    });
    test('tenggat bulan ini dan lewat memakai pembagi 1', () {
      expect(
          GoalMath.neededPerMonth(
              remaining: 500000, due: DateTime(2026, 11), now: now),
          500000);
      expect(
          GoalMath.neededPerMonth(
              remaining: 500000, due: DateTime(2026, 1), now: now),
          500000);
    });
    test('tanpa tenggat atau tercapai → null', () {
      expect(
          GoalMath.neededPerMonth(remaining: 1, due: null, now: now), isNull);
      expect(
          GoalMath.neededPerMonth(remaining: 0, due: DateTime(2027), now: now),
          isNull);
    });
  });

  test('sortForDisplay: belum tercapai, tenggat, tanpa tenggat, tercapai', () {
    GoalProgress p(String name, DateTime? due, double got) => GoalProgress(
          goal: Goal(
            id: name,
            name: name,
            targetAmount: 100,
            dueDate: due,
            monthlyAllocation: 0,
            rhythm: 'monthly',
            rhythmAmount: 0,
            status: 'active',
            updatedAt: DateTime(2026),
            isDeleted: false,
          ),
          collected: got,
          monthlyAllocation: 0,
        );
    final sorted = GoalMath.sortForDisplay([
      p('Selesai', DateTime(2026, 1), 100),
      p('Tanpa', null, 0),
      p('Akhir', DateTime(2027, 1), 0),
      p('Awal', DateTime(2026, 12), 0),
    ]);
    expect(
        sorted.map((e) => e.goal.name), ['Awal', 'Akhir', 'Tanpa', 'Selesai']);
  });
}
