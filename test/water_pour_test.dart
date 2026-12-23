// ignore_for_file: deprecated_member_use
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/ui/widgets/pocket_glass.dart';
import 'package:nyatet/ui/widgets/water_pour.dart';

PourSimulation _sim({double from = 0.2, double to = 0.6}) => PourSimulation(
      from: from,
      to: to,
      size: const Size(60, 62),
      random: Random(7),
    );

void _run(PourSimulation s, double seconds) {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    s.advance(1 / 60);
  }
}

Widget _tile(double balance, {bool reduce = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: Material(
          child: Center(
            child: SizedBox(
              width: 80,
              child: PocketGlassTile(
                id: const CategoryPocket('makan'),
                name: 'Makan',
                balance: balance,
                monthAllocation: 1000000,
                spent: 0,
              ),
            ),
          ),
        ),
      ),
    );

Finder _pouring() => find.byKey(const Key('gelas-diguyur'));

void main() {
  group('PourSimulation', () {
    test('pancuran turun dari atas gelas sebelum air di dalam bergerak', () {
      final s = _sim();
      _run(s, 0.05);
      expect(s.streamPath.getBounds().top, lessThan(0));
      expect(s.streamPath.getBounds().bottom, lessThan(s.surfaceAt(0)));
      expect(s.level, closeTo(0.2, 1e-9));
    });

    test('permukaan cekung di titik jatuh dan ada tetes memercik', () {
      final s = _sim();
      var deepest = 0.0;
      var splash = 0;
      for (var i = 0; i < 60; i++) {
        s.advance(1 / 60);
        deepest = max(deepest, s.surfaceAt(0.3) - s.surfaceAt(0.95));
        splash = max(splash, s.dropCount);
      }
      expect(deepest, greaterThan(2));
      expect(splash, greaterThan(4));
    });

    test('permukaan akhir datar di tinggi tujuan, lalu selesai', () {
      final s = _sim();
      _run(s, PourSimulation.life - 0.02);
      expect(s.level, closeTo(0.6, 1e-9));
      for (final x in [0.0, 0.3, 0.6, 1.0]) {
        expect(s.surfaceAt(x), closeTo(62 * 0.4, 0.5));
      }
      _run(s, 0.1);
      expect(s.done, isTrue);
    });

    test('jeda panjang tidak melompati animasi', () {
      final s = _sim()..advance(30);
      expect(s.done, isFalse);
    });
  });

  testWidgets('isi gelas bertambah → diguyur, lalu tenang', (t) async {
    await t.pumpWidget(_tile(200000));
    expect(_pouring(), findsNothing);
    await t.pumpWidget(_tile(600000));
    await t.pump(const Duration(milliseconds: 16));
    expect(_pouring(), findsOneWidget);
    await t.pumpAndSettle();
    expect(_pouring(), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('isi gelas berkurang → tidak diguyur, nominal melayang',
      (t) async {
    await t.pumpWidget(_tile(600000));
    await t.pumpWidget(_tile(575000));
    await t.pump(const Duration(milliseconds: 100));
    expect(_pouring(), findsNothing);
    expect(find.text('−25 rb'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('−25 rb'), findsNothing);
  });

  testWidgets('kurangi gerakan: tanpa animasi sama sekali', (t) async {
    await t.pumpWidget(_tile(200000, reduce: true));
    await t.pumpWidget(_tile(600000, reduce: true));
    await t.pump(const Duration(milliseconds: 16));
    expect(_pouring(), findsNothing);
    await t.pumpWidget(_tile(500000, reduce: true));
    await t.pump(const Duration(milliseconds: 16));
    expect(find.text('−100 rb'), findsNothing);
  });
}
