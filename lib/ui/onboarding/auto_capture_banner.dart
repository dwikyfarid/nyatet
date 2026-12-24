// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: TetesStyle.cream,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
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
                  const Icon(Icons.notifications_off_outlined,
                      size: 20, color: TetesStyle.ink),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text('Catat otomatis mati',
                          style: TetesStyle.body(15,
                              heavy: true, color: TetesStyle.ink))),
                  Text('Aktifkan',
                      style: TetesStyle.title(16, color: TetesStyle.ink)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
