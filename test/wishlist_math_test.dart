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

  group('ritme timba', () {
    test('padanan per bulan', () {
      expect(TimbaRhythm.monthly.monthlyEquivalent(500000), 500000);
      expect(TimbaRhythm.weekly.monthlyEquivalent(100000), 433334);
      expect(TimbaRhythm.daily.monthlyEquivalent(10000), 304167);
      expect(TimbaRhythm.parse('weekly'), TimbaRhythm.weekly);
      expect(TimbaRhythm.parse(null), TimbaRhythm.monthly);
      expect(TimbaRhythm.parse('aneh'), TimbaRhythm.monthly);
    });

    test('hitung mundur mingguan', () {
      final c = timbaCountdown(
        remaining: 6000000,
        rhythm: TimbaRhythm.weekly,
        rhythmAmount: 100000,
        monthlyAllocation: 433334,
      )!;
      expect(c.count, 60);
      expect(c.text, '60 minggu lagi (± 1 tahun 2 bulan)');
    });

    test('hitung mundur harian tanpa tahun', () {
      final c = timbaCountdown(
        remaining: 300000,
        rhythm: TimbaRhythm.daily,
        rhythmAmount: 20000,
        monthlyAllocation: 0,
      )!;
      expect(c.text, '15 hari lagi');
    });

    test('baris lama: pakai alokasi bulanan', () {
      final c = timbaCountdown(
        remaining: 3000000,
        rhythm: TimbaRhythm.monthly,
        rhythmAmount: 0,
        monthlyAllocation: 1000000,
      )!;
      expect(c.text, '3 bulan lagi');
      expect(
        timbaCountdown(
          remaining: 1,
          rhythm: TimbaRhythm.monthly,
          rhythmAmount: 0,
          monthlyAllocation: 0,
        ),
        isNull,
      );
    });
  });
}
