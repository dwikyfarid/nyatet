import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import 'record_gate.dart';
import 'step_screens.dart';

/// Apakah jalur tol aktif: selalu di build non-rilis; di build rilis hanya
/// bila dibangun dengan `--dart-define=ONBOARDING=true`. Login Google masih
/// mode Testing (hanya akun penguji), jadi rilis publik belum boleh dikunci.
final onboardingGateEnabledProvider =
    Provider<bool>((ref) => resolveOnboardingGate(releaseMode: kReleaseMode));

/// Aturan [onboardingGateEnabledProvider] (terpisah supaya teruji).
bool resolveOnboardingGate({
  required bool releaseMode,
  bool flag = const bool.fromEnvironment('ONBOARDING'),
}) =>
    !releaseMode || flag;

/// Satu pintu masuk jalur tol: tampilkan langkah pertama yang belum beres,
/// dan [child] (aplikasi) hanya bila semua beres.
///
/// Begitu sudah sampai di [child], layar tidak diganti lagi (supaya konteks
/// aplikasi tetap hidup); langkah yang mundur kemudian (mis. izin dicabut)
/// dituntun lewat rute di atasnya: saat app kembali aktif atau saat catat.
class OnboardingFlow extends ConsumerStatefulWidget {
  const OnboardingFlow({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends ConsumerState<OnboardingFlow>
    with WidgetsBindingObserver {
  bool _reachedApp = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Kembali dari Pengaturan Android, atau izin dicabut saat di latar.
    if (state == AppLifecycleState.resumed) _onResumed();
  }

  Future<void> _onResumed() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    await ref.read(onboardingStatusProvider.notifier).refresh();
    if (!mounted || !_reachedApp) return;
    final status = ref.read(onboardingStatusProvider).value;
    if (status != null && nextStep(status) != null) {
      await openGuidance(navigator, container);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(onboardingGateEnabledProvider)) return widget.child;
    if (_reachedApp) return widget.child;
    final status = ref.watch(onboardingStatusProvider);
    return switch (status) {
      AsyncData(:final value) => switch (nextStep(value)) {
          null => _enterApp(),
          final step => StepScreen(key: ValueKey(step), step: step),
        },
      AsyncError() => const StepScreen(step: OnboardingStep.signIn),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }

  Widget _enterApp() {
    _reachedApp = true;
    return widget.child;
  }
}
