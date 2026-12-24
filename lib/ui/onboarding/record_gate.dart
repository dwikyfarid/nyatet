// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
import '../widgets/tetes.dart';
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
    // Ambil navigator sebelum await: konteks pemanggil boleh hilang.
    final navigator = Navigator.of(context);
    final notifier = container.read(onboardingStatusProvider.notifier);
    await notifier.refresh();
    final step =
        nextStep(container.read(onboardingStatusProvider).requireValue);
    if (step == null) return true;
    if (!context.mounted) return false;
    final go = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => TetesTheme(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: Tetes(mood: TetesMood.senang, width: 96)),
                const SizedBox(height: 12),
                Text(
                  'Selesaikan dulu: ${stepTitle(step)}',
                  textAlign: TextAlign.center,
                  style: TetesStyle.title(22),
                ),
                const SizedBox(height: 20),
                Builder(
                  builder: (context) => FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Lanjutkan'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (go != true) return false;
    return await _pushGuidance(navigator);
  } finally {
    _gateOpen[container] = false;
  }
}

/// Buka penuntun langkah di atas layar yang sedang tampil (dipakai saat
/// app kembali aktif dan ada langkah yang mundur, mis. izin dicabut).
/// Tidak membuka penuntun kedua bila gerbang sedang terbuka.
Future<void> openGuidance(NavigatorState navigator, ProviderContainer c) async {
  if (_gateOpen[c] == true) return;
  _gateOpen[c] = true;
  try {
    await _pushGuidance(navigator);
  } finally {
    _gateOpen[c] = false;
  }
}

Future<bool> _pushGuidance(NavigatorState navigator) async {
  final ready = await navigator.push<bool>(
    MaterialPageRoute(
      builder: (_) => const OnboardingFlow(child: _PopWhenReady()),
    ),
  );
  return ready == true;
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
