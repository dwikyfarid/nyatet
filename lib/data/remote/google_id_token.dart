import 'package:google_sign_in/google_sign_in.dart';

import '../../config/neon_config.dart';

/// Sumber ID token Google; dibungkus supaya tes tidak butuh plugin.
abstract interface class GoogleIdTokenSource {
  /// ID token akun yang dipilih, atau `null` bila pengguna membatalkan.
  Future<String?> signIn();
  Future<void> signOut();
}

/// Implementasi google_sign_in 7 (Credential Manager di Android).
class PluginGoogleIdTokenSource implements GoogleIdTokenSource {
  bool _ready = false;

  Future<void> _init() async {
    if (_ready) return;
    await GoogleSignIn.instance
        .initialize(serverClientId: kGoogleServerClientId);
    _ready = true;
  }

  @override
  Future<String?> signIn() async {
    await _init();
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
    await _init();
    await GoogleSignIn.instance.signOut();
  }
}
