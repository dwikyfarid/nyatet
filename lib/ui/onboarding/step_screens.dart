// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/onboarding/onboarding_store.dart';
import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import 'family_step.dart';
import 'sign_in_step.dart';

/// Membuka layar "Akses notifikasi" Android. Tahap 0: belum ada jembatan
/// native, jadi tanpa aksi; tahap baca notifikasi mengganti provider ini.
final openNotificationSettingsProvider =
    Provider<Future<void> Function()>((ref) => () async {});

/// Isi langkah setup kantong. Slot: layar aslinya dibuat di thread kantong
/// (ganti provider ini); bawaan = tombol tiruan tahap 0.
final householdSetupScreenProvider = Provider<Widget?>((ref) => null);

/// Judul langkah (dipakai juga oleh gerbang catat: "Selesaikan dulu: …").
String stepTitle(OnboardingStep step) => switch (step) {
      OnboardingStep.signIn => 'Masuk',
      OnboardingStep.family => 'Keluarga',
      OnboardingStep.householdSetup => 'Tujuan & kantong',
      OnboardingStep.notificationAccess => 'Catat otomatis',
      OnboardingStep.tutorial => 'Cara pakai',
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
    final (body, actions) = switch (step) {
      OnboardingStep.signIn => (
          'Masuk dengan akun Google untuk menyimpan catatan keluarga.',
          [
            FilledButton(
              onPressed: () => ctrl.markLocal(LocalOnboardingProbe.signedInKey),
              child: const Text('Masuk dengan Google'),
            ),
          ],
        ),
      OnboardingStep.family => (
          'Buat buku keluarga baru, atau gabung dengan kode dari admin.',
          [
            FilledButton(
              onPressed: () => ctrl.markLocal(LocalOnboardingProbe.familyKey),
              child: const Text('Buat buku keluarga baru'),
            ),
            OutlinedButton(
              onPressed: () => ctrl.markLocal(LocalOnboardingProbe.familyKey),
              child: const Text('Gabung dengan kode'),
            ),
          ],
        ),
      OnboardingStep.householdSetup => (
          'Isi perkiraan pemasukan dan uang sekarang, buat satu tujuan, '
              'lalu bagi alokasi ke kantong.',
          [
            FilledButton(
              onPressed: () =>
                  ctrl.markLocal(LocalOnboardingProbe.householdKey),
              child: const Text('Mulai atur'),
            ),
          ],
        ),
      OnboardingStep.notificationAccess => (
          'Nyatet hanya membaca notifikasi dari aplikasi bank: nominal, '
              'masuk/keluar, dan waktu. Teks notifikasi tidak disimpan.',
          [
            FilledButton(
              onPressed: () async {
                await ref.read(openNotificationSettingsProvider)();
                await ctrl.refresh();
              },
              child: const Text('Buka Pengaturan'),
            ),
            TextButton(
              onPressed: () => _confirmManual(context, ref),
              child: const Text('Catat manual saja'),
            ),
          ],
        ),
      OnboardingStep.tutorial => (
          'Kenali Beranda, Catat, Transaksi, Alokasi, dan Tujuan.',
          [
            FilledButton(
              onPressed: ctrl.completeTutorial,
              child: const Text('Selesai'),
            ),
          ],
        ),
    };
    return StepScaffold(step: step, body: body, actions: actions);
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

/// Kerangka layar langkah: "Langkah N dari M", judul, teks, aksi.
class StepScaffold extends StatelessWidget {
  const StepScaffold({
    super.key,
    required this.step,
    required this.body,
    required this.actions,
    this.content,
  });

  final OnboardingStep step;
  final String body;
  final List<Widget> actions;

  /// Isian tambahan (mis. formulir) di antara teks dan aksi.
  final Widget? content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Langkah ${stepNumber(step)} dari $kStepCount',
                  style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Text(stepTitle(step), style: theme.textTheme.headlineSmall),
              const SizedBox(height: 16),
              Text(body, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 24),
              if (content != null) ...[content!, const SizedBox(height: 24)],
              for (final a in actions) ...[a, const SizedBox(height: 12)],
            ],
          ),
        ),
      ),
    );
  }
}
