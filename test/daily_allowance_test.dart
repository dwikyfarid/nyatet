import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/domain/daily_allowance.dart';

DailyAllowance _a(double inGlasses, double spent, int days) => DailyAllowance(
      glasses: [(name: 'Makan', balance: inGlasses)],
      spentToday: spent,
      daysLeft: days,
    );

void main() {
  test('isi gelas harian dibagi sisa hari', () {
    final a = _a(1120000, 0, 8);
    expect((a.perDay, a.left, a.ratio), (140000, 140000, 1));
    expect(a.low, isFalse);
  });

  test('belanja hari ini mengurangi jatah hari ini, bukan jatah seharinya', () {
    // Sebelum belanja 1.120.000; 25.000 keluar hari ini.
    final a = _a(1095000, 25000, 8);
    expect((a.perDay, a.left), (140000, 115000));
    expect(a.low, isFalse);
    expect(_a(1000000, 120000, 8).low, isTrue);
  });

  test('lewat jatah = minus, air habis', () {
    final a = _a(920000, 200000, 8);
    expect((a.left, a.ratio, a.low), (-60000, 0, true));
  });

  test('dibulatkan ke bawah ke ratusan', () {
    expect(_a(100000, 0, 3).left, 33300);
    expect(_a(300, 0, 3).left, 100);
  });

  test('gelas kosong tidak membuat Tetes cemas sebelum ada belanja', () {
    final a = _a(0, 0, 8);
    expect((a.left, a.ratio, a.low), (0, 0, false));
  });

  test('sisa hari termasuk hari ini, Februari dan akhir bulan', () {
    expect(daysLeftInMonth(DateTime(2026, 12, 24)), 8);
    expect(daysLeftInMonth(DateTime(2026, 12, 31, 23)), 1);
    expect(daysLeftInMonth(DateTime(2028, 2, 1)), 29);
  });

  test('gelas tagihan bukan gelas harian', () {
    for (final n in ['Makan', 'Belanja', 'Transport', 'Hiburan', 'Cairan']) {
      expect(isDailyGlass(n), isTrue, reason: n);
    }
    for (final n in ['Listrik & air', 'Cicilan', 'Sekolah', 'Lain-lain']) {
      expect(isDailyGlass(n), isFalse, reason: n);
    }
  });

  group('streak', () {
    final now = DateTime(2026, 12, 24, 9);
    DateTime at(int day) => DateTime(2026, 12, day, 20);

    test('hari ini belum mencatat tidak memutus', () {
      expect(recordStreak([at(23), at(22), at(22), at(20)], now),
          (days: 2, today: false));
      expect(recordStreak([at(24), at(23)], now), (days: 2, today: true));
    });

    test('putus setelah sehari penuh tanpa catatan', () {
      expect(recordStreak([at(22)], now), (days: 0, today: false));
      expect(recordStreak([], now), (days: 0, today: false));
    });

    test('waktu UTC dihitung di hari lokal', () {
      expect(recordStreak([at(24).toUtc()], now), (days: 1, today: true));
    });
  });
}
