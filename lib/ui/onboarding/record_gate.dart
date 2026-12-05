// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import 'onboarding_flow.dart';
import 'step_screens.dart';

/// Gerbang yang sedang terbuka, per ProviderContainer (bukan global, supaya
/// tidak bocor antar-scope).
final _gateOpen = Expando<bool>('recordGateOpen');

/// Gerbang semua pintu catat (tombol Catat, simpan draf).
///
/// Mengembalikan `true` bila pemanggil boleh lanjut. Bila ada langkah tol
/// yang belum beres, tampilkan "Selesaikan dulu: …", tuntun langkah demi
/// langkah, lalu kembalikan `true` begitu semua beres sehingga pemanggil
/// langsung melanjutkan aksinya. Ketukan kedua saat gerbang terbuka →
/// `false` tanpa membuka sheet lagi.
Future<bool> ensureReadyToRecord(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  if (!container.read(onboardingGateEnabledProvider)) return true;
  if (_gateOpen[container] == true) return false;
  _gateOpen[container] = true;
  try {
    final notifier = container.read(onboardingStatusProvider.notifier);
    await notifier.refresh();
    final step =
        nextStep(container.read(onboardingStatusProvider).requireValue);
    if (step == null) return true;
    if (!context.mounted) return false;
    final go = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Selesaikan dulu: ${stepTitle(step)}',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text('Langkah ${stepNumber(step)} dari 4 belum selesai.'),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Lanjutkan'),
              ),
            ],
          ),
        ),
      ),
    );
    if (go != true || !context.mounted) return false;
    final ready = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const OnboardingFlow(child: _PopWhenReady()),
      ),
    );
    return ready == true;
  } finally {
    _gateOpen[container] = false;
  }
}

/// Ditampilkan oleh [OnboardingFlow] begitu semua langkah beres: tutup
/// rute penuntun dan laporkan siap.
class _PopWhenReady extends StatefulWidget {
  const _PopWhenReady();

  @override
  State<_PopWhenReady> createState() => _PopWhenReadyState();
}

class _PopWhenReadyState extends State<_PopWhenReady> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(true);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
