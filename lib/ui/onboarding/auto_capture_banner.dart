// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import 'onboarding_flow.dart';
import 'step_screens.dart';

/// Baris Beranda saat catat otomatis mati (izin notifikasi tidak menyala).
/// Ketuk → buka Pengaturan akses notifikasi, lalu baca ulang status.
class AutoCaptureBanner extends ConsumerWidget {
  const AutoCaptureBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(onboardingGateEnabledProvider)) {
      return const SizedBox.shrink();
    }
    final status = ref.watch(onboardingStatusProvider).value;
    if (status == null || !autoCaptureOff(status)) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final ctrl = ref.read(onboardingStatusProvider.notifier);
            await ref.read(openNotificationSettingsProvider)();
            await ctrl.refresh();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.notifications_off_outlined, size: 20),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('Catat otomatis mati · Aktifkan')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
