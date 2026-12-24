// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/onboarding/onboarding_store.dart';
import 'package:nyatet/ui/onboarding/onboarding_flow.dart';
import 'package:nyatet/ui/providers.dart';

import 'helpers/screen_harness.dart';
import 'helpers/tetes_fixture.dart';

class FakeProbe implements OnboardingProbe {
  FakeProbe(
      {this.signedIn = false,
      this.family = false,
      this.household = false,
      this.notif = false});
  bool signedIn;
  bool family;
  bool household;
  bool notif;
  @override
  Future<bool> isSignedIn() async => signedIn;
  @override
  Future<bool> hasFamily() async => family;
  @override
  Future<bool> hasHouseholdSetup() async => household;
  @override
  Future<bool> hasNotificationAccess() async => notif;
}

const _home = Text('HOME');

void main() {
  setUpScreenHarness();
  setUpScreenshots();

  testWidgetsScaled('status kosong → langkah 1, tanpa beranda',
      (t, scale) async {
    await pumpScreen(t, const OnboardingFlow(child: _home),
        textScale: scale,
        seed: false,
        onboardingGate: true,
        overrides: [onboardingProbeProvider.overrideWithValue(FakeProbe())]);
    expect(find.bySemanticsLabel('Langkah 1 dari 5'), findsOneWidget);
    if (scale == 1) await snapshot(t, 'masuk');
    expect(find.text('HOME'), findsNothing);
  });

  testWidgetsScaled('langkah keluarga tanpa Nanti saja', (t, scale) async {
    await pumpScreen(t, const OnboardingFlow(child: _home),
        textScale: scale,
        seed: false,
        onboardingGate: true,
        overrides: [
          onboardingProbeProvider.overrideWithValue(FakeProbe(signedIn: true))
        ]);
    expect(find.bySemanticsLabel('Langkah 2 dari 5'), findsOneWidget);
    if (scale == 1) await snapshot(t, 'keluarga');
    expect(find.text('Nanti saja'), findsNothing);
  });

  testWidgetsScaled('izin: tombol Aktifkan, tolak → tutorial',
      (t, scale) async {
    final h = await pumpScreen(t, const OnboardingFlow(child: _home),
        textScale: scale,
        seed: false,
        onboardingGate: true,
        overrides: [
          onboardingProbeProvider.overrideWithValue(
              FakeProbe(signedIn: true, family: true, household: true))
        ]);
    expect(find.text('Biar Tetes yang baca'), findsOneWidget);
    expect(find.bySemanticsLabel('Langkah 4 dari 5'), findsOneWidget);
    expect(find.text('Aktifkan'), findsOneWidget);
    expect(find.text('Nanti saja'), findsNothing);
    if (scale == 1) await snapshot(t, 'izin');
    await t.tap(find.text('Catat manual saja'));
    await settleScreen(t, h);
    expect(find.text('Catat otomatis tidak aktif'), findsOneWidget);
    await t.tap(find.text('Tetap manual'));
    await settleScreen(t, h);
    expect(find.text('Siap!'), findsOneWidget);
    if (scale == 1) await snapshot(t, 'siap');
  });

  testWidgets('izin menyala lalu app resumed → tutorial', (t) async {
    final probe = FakeProbe(signedIn: true, family: true, household: true);
    final h = await pumpScreen(t, const OnboardingFlow(child: _home),
        seed: false,
        onboardingGate: true,
        overrides: [onboardingProbeProvider.overrideWithValue(probe)]);
    expect(find.text('Biar Tetes yang baca'), findsOneWidget);
    probe.notif = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settleScreen(t, h);
    expect(find.text('Siap!'), findsOneWidget);
  });

  testWidgets('semua beres → beranda', (t) async {
    await pumpScreen(t, const OnboardingFlow(child: _home),
        seed: false,
        onboardingGate: true,
        prefs: {
          OnboardingStore.tutorialKey: true
        },
        overrides: [
          onboardingProbeProvider.overrideWithValue(FakeProbe(
              signedIn: true, family: true, household: true, notif: true))
        ]);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('gerbang mati (build rilis tahap 0) → langsung beranda',
      (t) async {
    await pumpScreen(t, const OnboardingFlow(child: _home),
        seed: false,
        onboardingGate: false,
        overrides: [
          onboardingProbeProvider.overrideWithValue(FakeProbe()),
        ]);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgetsScaled('admin baru: setelah keluarga → langkah setup kantong',
      (t, scale) async {
    await pumpScreen(t, const OnboardingFlow(child: _home),
        textScale: scale,
        seed: false,
        onboardingGate: true,
        overrides: [
          onboardingProbeProvider
              .overrideWithValue(FakeProbe(signedIn: true, family: true))
        ]);
    expect(find.bySemanticsLabel('Langkah 3 dari 5'), findsOneWidget);
    expect(find.text('Isi gelas pertamamu'), findsOneWidget);
    expect(find.text('Nanti saja'), findsNothing);
  });

  test('gerbang: non-rilis aktif; rilis hanya dengan ONBOARDING=true', () {
    expect(resolveOnboardingGate(releaseMode: false), isTrue);
    expect(resolveOnboardingGate(releaseMode: true, flag: false), isFalse);
    expect(resolveOnboardingGate(releaseMode: true, flag: true), isTrue);
  });
}
