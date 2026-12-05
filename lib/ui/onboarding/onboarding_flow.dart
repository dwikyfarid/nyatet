import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import 'step_screens.dart';

/// Apakah jalur tol aktif. Sementara hanya build non-rilis: langkah Masuk
/// dan Keluarga masih tiruan sampai login Supabase (tahap 2) terbit, dan
/// build rilis tidak boleh memuat tombol tiruan.
final onboardingGateEnabledProvider = Provider<bool>((ref) => !kReleaseMode);

/// Satu pintu masuk jalur tol: tampilkan langkah pertama yang belum beres,
/// dan [child] (aplikasi) hanya bila semua beres.
class OnboardingFlow extends ConsumerStatefulWidget {
  const OnboardingFlow({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends ConsumerState<OnboardingFlow>
    with WidgetsBindingObserver {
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
    if (state == AppLifecycleState.resumed) {
      ref.read(onboardingStatusProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(onboardingGateEnabledProvider)) return widget.child;
    final status = ref.watch(onboardingStatusProvider);
    return switch (status) {
      AsyncData(:final value) => switch (nextStep(value)) {
          null => widget.child,
          final step => StepScreen(key: ValueKey(step), step: step),
        },
      AsyncError() => const StepScreen(step: OnboardingStep.signIn),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}
