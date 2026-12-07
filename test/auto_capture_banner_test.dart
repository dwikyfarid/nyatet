import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/onboarding/onboarding_store.dart';
import 'package:nyatet/ui/onboarding/step_screens.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/cockpit_screen.dart';

import 'helpers/screen_harness.dart';

class _Probe implements OnboardingProbe {
  _Probe(this.notif);
  bool notif;
  @override
  Future<bool> isSignedIn() async => true;
  @override
  Future<bool> hasFamily() async => true;
  @override
  Future<bool> hasHouseholdSetup() async => true;
  @override
  Future<bool> hasNotificationAccess() async => notif;
}

void main() {
  setUpScreenHarness();

  testWidgetsScaled('Tetap manual → banner Catat otomatis mati di Beranda',
      (t, scale) async {
    var opened = 0;
    final probe = _Probe(false);
    final h = await pumpScreen(t, const CockpitScreen(),
        textScale: scale,
        onboardingGate: true,
        prefs: {
          OnboardingStore.tutorialKey: true,
          OnboardingStore.declinedKey: true,
        },
        overrides: [
          onboardingProbeProvider.overrideWithValue(probe),
          openNotificationSettingsProvider
              .overrideWithValue(() async => opened++),
        ]);
    expect(find.text('Catat otomatis mati · Aktifkan'), findsOneWidget);
    probe.notif = true;
    await t.tap(find.text('Catat otomatis mati · Aktifkan'));
    await settleScreen(t, h);
    expect(opened, 1);
    expect(find.text('Catat otomatis mati · Aktifkan'), findsNothing);
  });

  testWidgets('izin menyala → tanpa banner', (t) async {
    await pumpScreen(t, const CockpitScreen(),
        onboardingGate: true,
        prefs: {OnboardingStore.tutorialKey: true},
        overrides: [onboardingProbeProvider.overrideWithValue(_Probe(true))]);
    expect(find.text('Catat otomatis mati · Aktifkan'), findsNothing);
  });
}
