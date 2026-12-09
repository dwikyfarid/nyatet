import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../../data/remote/google_id_token.dart';
import '../../data/remote/neon_auth_client.dart';
import '../../data/remote/platform/google_button.dart';
import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import 'step_screens.dart';

/// Pesan gagal masuk, dengan kode singkat supaya penyebabnya bisa dilacak.
String signInFailureMessage(Object e) => switch (e) {
      http.ClientException() => 'Tidak ada internet. Coba lagi.',
      GoogleSignInException(:final code) =>
        'Gagal masuk (Google: ${code.name}). Coba lagi.',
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

class _SignInStepState extends ConsumerState<SignInStep> {
  bool _busy = false;
  StreamSubscription<String>? _webTokens;

  @override
  void initState() {
    super.initState();
    // Web: tombol resmi Google mengirim ID token lewat stream.
    if (kIsWeb) {
      _webTokens = googleWebIdTokens().listen(
        (token) => _signIn(idToken: token),
        onError: (Object e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(signInFailureMessage(e))),
          );
        },
      );
    }
  }

  @override
  void dispose() {
    _webTokens?.cancel();
    super.dispose();
  }

  Future<void> _signIn({String? idToken}) async {
    final google = ref.read(googleIdTokenSourceProvider);
    final auth = ref.read(neonAuthProvider);
    final ctrl = ref.read(onboardingStatusProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    String? message;
    try {
      final token = idToken ?? await google.signIn();
      if (token == null) return; // Dibatalkan: tanpa pesan.
      await auth.signInWithGoogle(token);
      await ctrl.refresh();
    } on Object catch (e) {
      message = signInFailureMessage(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => StepScaffold(
        step: OnboardingStep.signIn,
        body: 'Masuk dengan akun Google untuk menyimpan catatan keluarga.',
        actions: [
          if (kIsWeb)
            _busy
                ? const Center(child: CircularProgressIndicator())
                : Center(child: googleWebSignInButton())
          else
            FilledButton(
              onPressed: _busy ? null : _signIn,
              child: const Text('Masuk dengan Google'),
            ),
        ],
      );
}
