// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/onboarding/onboarding_store.dart';
import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import 'family_step.dart';
import 'sign_in_step.dart';

/// Membuka layar "Akses notifikasi" Android.
final openNotificationSettingsProvider = Provider<Future<void> Function()>(
    (ref) => ref.watch(notificationBridgeProvider).openSettings);

/// Isi langkah setup kantong. Slot: layar aslinya dibuat di thread kantong
/// (ganti provider ini); bawaan = tombol tiruan tahap 0.
final householdSetupScreenProvider = Provider<Widget?>((ref) => null);

/// Judul langkah (dipakai juga oleh gerbang catat: "Selesaikan dulu: …").
String stepTitle(OnboardingStep step) => switch (step) {
      OnboardingStep.signIn => 'Masuk',
      OnboardingStep.family => 'Keluarga',
      OnboardingStep.householdSetup => 'Impian & gelas',
      OnboardingStep.notificationAccess => 'Catat otomatis',
      OnboardingStep.tutorial => 'Siap!',
    };

/// Layar satu langkah tol.
class StepScreen extends ConsumerWidget {
  const StepScreen({super.key, required this.step});

  final OnboardingStep step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (step == OnboardingStep.householdSetup) {
      final real = ref.watch(householdSetupScreenProvider);
      if (real != null) return real;
    }
    if (ref.watch(neonBackendEnabledProvider)) {
      if (step == OnboardingStep.signIn) return const SignInStep();
      if (step == OnboardingStep.family) return const FamilyStep();
    }
    final ctrl = ref.read(onboardingStatusProvider.notifier);
    return switch (step) {
      OnboardingStep.signIn => SignInScene(
          onSignIn: () => ctrl.markLocal(LocalOnboardingProbe.signedInKey),
        ),
      OnboardingStep.family => FamilyChoice(
          onCreate: () => ctrl.markLocal(LocalOnboardingProbe.familyKey),
          onJoin: () => ctrl.markLocal(LocalOnboardingProbe.familyKey),
        ),
      OnboardingStep.householdSetup => SkyScene(
          step: step,
          title: 'Isi gelas pertamamu',
          text: 'Uang masuk, satu impian, lalu gelas-gelasnya.',
          actions: [
            FilledButton(
              onPressed: () =>
                  ctrl.markLocal(LocalOnboardingProbe.householdKey),
              child: const Text('Mulai atur'),
            ),
          ],
        ),
      OnboardingStep.notificationAccess => SkyScene(
          step: step,
          top: const _SampleNotification(),
          title: 'Biar Tetes yang baca',
          text: 'Dari notifikasi myBCA, Livin\' by Mandiri, dan GoPay: hanya '
              'nominal, masuk atau keluar, tempat, dan waktu. Teksnya tidak '
              'disimpan.',
          actions: [
            FilledButton(
              onPressed: () async {
                await ref.read(openNotificationSettingsProvider)();
                await ctrl.refresh();
              },
              child: const Text('Aktifkan'),
            ),
            TextButton(
              onPressed: () => _confirmManual(context, ref),
              child: const Text('Catat manual saja'),
            ),
          ],
        ),
      OnboardingStep.tutorial => SkyScene(
          step: step,
          mood: TetesMood.girang,
          title: 'Siap!',
          text: 'Catat yang pertama, yuk.',
          actions: [
            FilledButton(
              onPressed: ctrl.completeTutorial,
              child: const Text('Mulai mencatat'),
            ),
          ],
        ),
    };
  }

  Future<void> _confirmManual(BuildContext context, WidgetRef ref) async {
    final ctrl = ref.read(onboardingStatusProvider.notifier);
    final openSettings = ref.read(openNotificationSettingsProvider);
    final manual = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Catat otomatis tidak aktif'),
        content: const Text(
          'Nyatet dibuat untuk mencatat otomatis dari notifikasi bank. '
          'Tanpa izin ini aplikasi tidak berjalan maksimal, semua transaksi '
          'harus dicatat manual.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Aktifkan'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tetap manual'),
          ),
        ],
      ),
    );
    if (manual == true) {
      await ctrl.declineNotification();
    } else if (manual == false) {
      await openSettings();
      await ctrl.refresh();
    }
  }
}

/// Contoh draf yang dibaca Tetes dari notifikasi.
class _SampleNotification extends StatelessWidget {
  const _SampleNotification();

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 22,
              backgroundColor: TetesStyle.cream,
              child:
                  Icon(Icons.notifications_none_rounded, color: TetesStyle.ink),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Rp 24.000', style: TetesStyle.title(20)),
                  Text('Contoh: Kopi Kenangan',
                      style: TetesStyle.body(14, color: TetesStyle.grey)),
                ],
              ),
            ),
          ],
        ),
      );
}

/// Kemajuan langkah: satu tetes kecil per langkah, tanpa tulisan.
class StepDrops extends ConsumerWidget {
  const StepDrops(this.step, {super.key});

  final OnboardingStep step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps =
        stepsFor(captureAvailable: ref.watch(autoCaptureAvailableProvider));
    return Semantics(
      container: true,
      label: 'Langkah ${steps.indexOf(step) + 1} dari ${steps.length}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final s in steps)
            Icon(
              Icons.water_drop_rounded,
              size: 18,
              color: s.index <= step.index
                  ? TetesStyle.gold
                  : SkyColors.of(context).back,
            ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

/// Layar penuh: Tetes mengapung di langit, judul dan tombol di dalam air.
class SkyScene extends StatelessWidget {
  const SkyScene({
    super.key,
    required this.step,
    required this.title,
    required this.text,
    required this.actions,
    this.top,
    this.mood = TetesMood.senang,
  });

  final OnboardingStep step;
  final String title;
  final String text;
  final List<Widget> actions;
  final Widget? top;
  final TetesMood mood;

  @override
  Widget build(BuildContext context) => TetesPage(
        body: Builder(
          builder: (context) {
            final sky = SkyColors.of(context);
            final back = ModalRoute.of(context)?.canPop ?? false;
            return ColoredBox(
              color: sky.deep,
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ColoredBox(
                          color: sky.sky,
                          child: Column(
                            children: [
                              SizedBox(
                                height: 60,
                                child: Row(
                                  children: [
                                    if (back)
                                      const BackButton(color: Colors.white),
                                    const Spacer(),
                                    StepDrops(step),
                                  ],
                                ),
                              ),
                              SizedBox(
                                height:
                                    box.maxHeight * (top == null ? .1 : .02),
                              ),
                              if (top case final card?) ...[
                                card,
                                const SizedBox(height: 28),
                              ],
                              Tetes(mood: mood, width: top == null ? 172 : 140),
                              SizedBox(
                                height: 22,
                                width: double.infinity,
                                child: WaveEdge(color: sky.deep),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                          child: Column(
                            children: [
                              Text(
                                title,
                                textAlign: TextAlign.center,
                                style:
                                    TetesStyle.title(30, color: Colors.white),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                text,
                                textAlign: TextAlign.center,
                                style: TetesStyle.body(16,
                                    color: TetesStyle.onSky),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                          child: TextButtonTheme(
                            data: TextButtonThemeData(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                minimumSize: const Size(48, 52),
                                textStyle: TetesStyle.title(16),
                              ),
                            ),
                            child: Column(
                              spacing: 8,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: actions,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
}
