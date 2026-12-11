import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/domain/wishlist_math.dart';

void main() {
  final now = DateTime(2026, 12, 11);

  test('kalender: dari timba pertama sampai bulan depan', () {
    final cal = timbaCalendar(
      fills: [DateTime(2026, 9, 3), DateTime(2026, 11, 2)],
      now: now,
    );
    expect(cal.map((m) => m.month.month), [9, 10, 11, 12, 1]);
    expect(cal.map((m) => m.state), [
      TimbaState.terisi,
      TimbaState.terlewat,
      TimbaState.terisi,
      TimbaState.sekarang,
      TimbaState.nanti,
    ]);
  });

  test('kalender tanpa timba: bulan ini + bulan depan', () {
    final cal = timbaCalendar(fills: const [], now: now);
    expect(cal.map((m) => m.state), [TimbaState.sekarang, TimbaState.nanti]);
  });

  test('kalender dibatasi 5 bulan ke belakang', () {
    final cal = timbaCalendar(fills: [DateTime(2025, 1, 1)], now: now);
    expect(cal.first.month, DateTime(2026, 7));
  });

  test('beruntun: bulan berjalan belum ditimba tidak memutus', () {
    final cal = timbaCalendar(
      fills: [DateTime(2026, 10, 1), DateTime(2026, 11, 1)],
      now: now,
    );
    expect(timbaStreak(cal), 2);
    final putus = timbaCalendar(
      fills: [
        DateTime(2026, 9, 1),
        DateTime(2026, 11, 1),
        DateTime(2026, 12, 1)
      ],
      now: now,
    );
    expect(timbaStreak(putus), 2);
  });

  test('perkiraan durasi', () {
    expect(roughDuration(5), isNull);
    expect(roughDuration(45), '± 3 tahun 9 bulan');
    expect(roughDuration(24), '± 2 tahun');
  });
}
