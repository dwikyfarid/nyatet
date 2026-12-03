// ignore_for_file: deprecated_member_use
// Menjaga harness itu sendiri: overflow harus benar-benar menggagalkan tes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/screen_harness.dart';

void main() {
  setUpScreenHarness();

  testWidgets('harness: RenderFlex overflow menggagalkan pumpScreen',
      (t) async {
    Object? failure;
    try {
      await pumpScreen(
        t,
        Scaffold(
          body: Row(children: [
            for (var i = 0; i < 4; i++) const SizedBox(width: 120, height: 20),
          ]),
        ),
        seed: false,
      );
    } on TestFailure catch (e) {
      failure = e;
    }
    expect(failure, isNotNull, reason: 'overflow harus terdeteksi');
    expect(failure.toString(), contains('overflowed'));
  });

  testWidgets('harness: data seed deterministik (200 transaksi, Nov 2026)',
      (t) async {
    final h = await pumpScreen(t, const Scaffold(), seed: true);
    final rows = await t.runAsync(() => h.db.select(h.db.transactions).get());
    expect(rows!.length, 200);
    expect(rows.where((r) => r.date.month == 11 && r.date.year == 2026),
        isNotEmpty);
  });
}
