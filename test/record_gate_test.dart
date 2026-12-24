// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/onboarding/onboarding_store.dart';
import 'package:nyatet/ui/onboarding/onboarding_flow.dart';
import 'package:nyatet/ui/onboarding/record_gate.dart';
import 'package:nyatet/ui/providers.dart';

import 'helpers/screen_harness.dart';

class FakeProbe implements OnboardingProbe {
  FakeProbe(
      {this.signedIn = true,
      this.family = true,
      this.household = true,
      this.notif = true});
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

/// Tombol uji yang meniru pintu catat: lolos gerbang → buka layar "CATAT".
class _RecordButton extends ConsumerWidget {
  const _RecordButton();
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: () async {
              if (!await ensureReadyToRecord(context)) return;
              if (!context.mounted) return;
              await Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('CATAT'))));
            },
            child: const Text('Catat'),
          ),
        ),
      );
}

Future<HarnessHandle> _pump(WidgetTester t, FakeProbe probe,
        {Map<String, Object> prefs = const {}}) =>
    pumpScreen(t, const _RecordButton(),
        seed: false,
        onboardingGate: true,
        prefs: {
          OnboardingStore.tutorialKey: true,
          ...prefs
        },
        overrides: [
          onboardingProbeProvider.overrideWithValue(probe),
        ]);

void main() {
  setUpScreenHarness();

  testWidgets('keluarga belum → Selesaikan dulu, Catat tidak terbuka',
      (t) async {
    final h = await _pump(t, FakeProbe(family: false));
    await t.tap(find.text('Catat'));
    await settleScreen(t, h);
    expect(find.text('Selesaikan dulu: Keluarga'), findsOneWidget);
    expect(find.text('CATAT'), findsNothing);
  });

  testWidgets('selesaikan langkah dari sheet → Catat terbuka otomatis',
      (t) async {
    // Probe lokal asli: tombol tiruan "Buat keluarga" menyetel flag.
    final h = await pumpScreen(t, const _RecordButton(),
        seed: false,
        onboardingGate: true,
        prefs: {
          OnboardingStore.tutorialKey: true,
          OnboardingStore.declinedKey: true,
          LocalOnboardingProbe.signedInKey: true,
          LocalOnboardingProbe.householdKey: true,
        },
        overrides: [
          onboardingProbeProvider
              .overrideWithValue(const LocalOnboardingProbe()),
        ]);
    await t.tap(find.text('Catat'));
    await settleScreen(t, h);
    await t.tap(find.text('Lanjutkan'));
    await settleScreen(t, h);
    expect(find.bySemanticsLabel('Langkah 2 dari 5'), findsOneWidget);
    await t.tap(find.text('Buat keluarga'));
    await settleScreen(t, h);
    expect(find.text('CATAT'), findsOneWidget);
  });

  testWidgets('dua ketukan cepat → hanya satu sheet', (t) async {
    final h = await _pump(t, FakeProbe(family: false));
    await t.tap(find.text('Catat'));
    await t.tap(find.text('Catat'), warnIfMissed: false);
    await settleScreen(t, h);
    expect(find.text('Selesaikan dulu: Keluarga'), findsOneWidget);
  });

  testWidgets('izin dicabut (belum pernah ditolak) → Selesaikan dulu',
      (t) async {
    final h = await _pump(t, FakeProbe(notif: false));
    await t.tap(find.text('Catat'));
    await settleScreen(t, h);
    expect(find.text('Selesaikan dulu: Catat otomatis'), findsOneWidget);
  });

  testWidgets('izin ditolak (Tetap manual) → Catat langsung terbuka',
      (t) async {
    final h = await _pump(t, FakeProbe(notif: false),
        prefs: {OnboardingStore.declinedKey: true});
    await t.tap(find.text('Catat'));
    await settleScreen(t, h);
    expect(find.text('CATAT'), findsOneWidget);
  });

  testWidgets('semua siap → Catat langsung tanpa sheet', (t) async {
    final h = await _pump(t, FakeProbe());
    await t.tap(find.text('Catat'));
    await settleScreen(t, h);
    expect(find.textContaining('Selesaikan dulu'), findsNothing);
    expect(find.text('CATAT'), findsOneWidget);
  });

  testWidgets(
      'di bawah gerbang akar: langkah terlewat → dituntun, Catat tetap terbuka',
      (t) async {
    final probe = FakeProbe();
    final h = await pumpScreen(t, const OnboardingFlow(child: _RecordButton()),
        seed: false,
        onboardingGate: true,
        prefs: {OnboardingStore.tutorialKey: true},
        overrides: [onboardingProbeProvider.overrideWithValue(probe)]);
    expect(find.text('Catat'), findsOneWidget);
    // Izin dicabut tanpa peristiwa resume (mis. multi-window).
    probe.notif = false;
    await t.tap(find.text('Catat'));
    await settleScreen(t, h);
    expect(find.text('Selesaikan dulu: Catat otomatis'), findsOneWidget);
    await t.tap(find.text('Lanjutkan'));
    await settleScreen(t, h);
    expect(find.bySemanticsLabel('Langkah 4 dari 5'), findsOneWidget);
    probe.notif = true;
    await t.tap(find.text('Aktifkan'));
    await settleScreen(t, h);
    expect(find.text('CATAT'), findsOneWidget);
  });

  testWidgets('izin dicabut lalu resume → penuntun di atas beranda', (t) async {
    final probe = FakeProbe();
    final h = await pumpScreen(t, const OnboardingFlow(child: _RecordButton()),
        seed: false,
        onboardingGate: true,
        prefs: {OnboardingStore.tutorialKey: true},
        overrides: [onboardingProbeProvider.overrideWithValue(probe)]);
    probe.notif = false;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settleScreen(t, h);
    expect(find.text('Biar Tetes yang baca'), findsOneWidget);
    await t.tap(find.text('Catat manual saja'));
    await settleScreen(t, h);
    await t.tap(find.text('Tetap manual'));
    await settleScreen(t, h);
    expect(find.text('Catat'), findsOneWidget);
  });
}
