import 'package:flutter/foundation.dart' show kIsWeb;
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../config/neon_config.dart';
import '../../data/remote/neon_auth_client.dart';
import '../../data/remote/platform/browser_nav.dart';
import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
import '../widgets/tetes_controls.dart';
import 'step_screens.dart';

/// Pesan gagal masuk, dengan kode singkat supaya penyebabnya bisa dilacak.
String signInFailureMessage(Object e) => switch (e) {
      http.ClientException() => 'Tidak ada internet. Coba lagi.',
      AuthRejected(:final status, :final code) =>
        'Gagal masuk (server $status${code == null ? '' : ' $code'}). Coba lagi.',
      _ => 'Gagal masuk (${e.runtimeType}). Coba lagi.',
    };

/// Langkah 1: masuk dengan Google → sesi Neon Auth.
class SignInStep extends ConsumerStatefulWidget {
  const SignInStep({super.key});

  @override
  ConsumerState<SignInStep> createState() => _SignInStepState();
}

class _SignInStepState extends ConsumerState<SignInStep>
    with WidgetsBindingObserver {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) return;
    WidgetsBinding.instance.addObserver(this);
    // App bisa dimatikan Android selama pengguna di browser, lalu dibuka lagi
    // oleh halaman balik: hasilnya sudah menunggu saat langkah ini tampil.
    WidgetsBinding.instance.addPostFrameCallback((_) => _finishIfReturned());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _finishIfReturned();
  }

  /// Web: minta URL masuk ke Neon Auth lalu pindah ke halaman Google.
  /// Setelah kembali, `completeWebSignInIfReturning` menyelesaikan sesi.
  Future<void> _signInWeb() async {
    final auth = ref.read(neonAuthProvider);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final here = currentPageUrl();
      final callback = Uri(
          scheme: here.scheme,
          host: here.host,
          port: here.port,
          path: here.path);
      redirectPage(await auth.startBrowserSignIn(callback));
    } on Object catch (e) {
      if (mounted) setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(signInFailureMessage(e))));
    }
  }

  /// HP: buka halaman masuk Google di browser. Hasilnya diambil
  /// [_finishIfReturned] saat app aktif lagi.
  Future<void> _signIn() => _run(() async {
        final url = await ref
            .read(neonAuthProvider)
            .startBrowserSignIn(kSignInReturnPage);
        await ref.read(signInBrowserProvider).open(url);
      });

  Future<void> _finishIfReturned() async {
    if (!mounted) return;
    final auth = ref.read(neonAuthProvider);
    final ctrl = ref.read(onboardingStatusProvider.notifier);
    final verifier = await ref.read(signInBrowserProvider).takeVerifier();
    if (verifier == null || !mounted) return;
    await _run(() async {
      await auth.completeBrowserSignIn(verifier);
      await ctrl.refresh();
    });
  }

  /// Jalankan [action] dengan tombol nonaktif; galat jadi pesan singkat.
  Future<void> _run(Future<void> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(signInFailureMessage(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SignInScene(
        onSignIn: _busy ? null : (kIsWeb ? _signInWeb : _signIn),
      );
}

/// Tampilan masuk; [onSignIn] null = sedang masuk.
class SignInScene extends StatelessWidget {
  const SignInScene({super.key, required this.onSignIn});

  final VoidCallback? onSignIn;

  @override
  Widget build(BuildContext context) => SkyScene(
        step: OnboardingStep.signIn,
        title: 'nyatet',
        text: 'Catat uang keluarga, setetes demi setetes.',
        actions: [
          FilledButton(
            style: tetesPill(Colors.white, TetesStyle.ink),
            onPressed: onSignIn,
            child: const Text('Masuk dengan Google'),
          ),
        ],
      );
}
