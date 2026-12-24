// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/ui/widgets/hold_button.dart';

void main() {
  late int held;
  late int short;

  Widget app({bool reduce = false}) => MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: ListView(
              children: [
                HoldButton(
                  semanticLabel: 'Catat Kopi',
                  onHeld: () async => held++,
                  onShortTap: () => short++,
                  child: const Text('Tahan'),
                ),
                const SizedBox(height: 3000),
              ],
            ),
          ),
        ),
      );

  setUp(() => held = short = 0);

  Future<TestGesture> press(WidgetTester t, int ms) async {
    final g = await t.startGesture(t.getCenter(find.text('Tahan')));
    for (var i = 0; i < ms; i += 20) {
      await t.pump(const Duration(milliseconds: 20));
    }
    return g;
  }

  testWidgets('ketukan cepat tidak mencatat, hanya memberi petunjuk',
      (t) async {
    await t.pumpWidget(app());
    await (await press(t, 200)).up();
    await t.pumpAndSettle();
    expect((held, short), (0, 1));
  });

  testWidgets('ditahan setengah detik mencatat tepat sekali', (t) async {
    await t.pumpWidget(app());
    final g = await press(t, 1500);
    expect(held, 1);
    await g.up();
    await t.pumpAndSettle();
    expect((held, short), (1, 0));
  });

  testWidgets('menggulir dari atas tombol tidak mencatat', (t) async {
    await t.pumpWidget(app());
    final g = await press(t, 200);
    await g.moveBy(const Offset(0, -60));
    await t.pump(const Duration(seconds: 1));
    await g.up();
    await t.pumpAndSettle();
    expect((held, short), (0, 0));
  });

  testWidgets('kurangi gerakan di HP tidak memperpendek waktu tahan',
      (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpWidget(app(reduce: true));
    await (await press(t, 300)).up();
    await t.pumpAndSettle();
    expect(held, 0);
  });

  testWidgets('pembaca layar mengaktifkan dengan ketuk biasa', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(app());
    t.semantics.tap(find.semantics.byLabel('Catat Kopi'));
    await t.pumpAndSettle();
    expect(held, 1);
    handle.dispose();
  });
}
