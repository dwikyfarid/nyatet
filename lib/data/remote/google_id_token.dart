import 'package:google_sign_in/google_sign_in.dart';

import '../../config/neon_config.dart';

/// Sumber ID token Google; dibungkus supaya tes tidak butuh plugin.
abstract interface class GoogleIdTokenSource {
  /// ID token akun yang dipilih, atau `null` bila pengguna membatalkan.
  Future<String?> signIn();
  Future<void> signOut();
}

bool _ready = false;

/// Siapkan google_sign_in sekali (hanya HP; web memakai alur redirect
/// Neon Auth, lihat `NeonAuthClient.startBrowserSignIn`).
Future<void> initGoogleSignIn() async {
  if (_ready) return;
  await GoogleSignIn.instance.initialize(serverClientId: kGoogleServerClientId);
  _ready = true;
}

/// Implementasi google_sign_in 7 (Credential Manager di Android).
class PluginGoogleIdTokenSource implements GoogleIdTokenSource {
  @override
  Future<String?> signIn() async {
    await initGoogleSignIn();
    try {
      final account = await GoogleSignIn.instance
          .authenticate(scopeHint: const ['email', 'profile']);
      return account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await initGoogleSignIn();
    await GoogleSignIn.instance.signOut();
  }
}
