import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:nyatet/data/remote/neon_auth_client.dart';
import 'package:nyatet/ui/onboarding/sign_in_step.dart';

void main() {
  test('offline', () {
    expect(signInFailureMessage(http.ClientException('x')),
        'Tidak ada internet. Coba lagi.');
  });
  test('Google error shows its code', () {
    expect(
      signInFailureMessage(const GoogleSignInException(
          code: GoogleSignInExceptionCode.clientConfigurationError)),
      'Gagal masuk (Google: clientConfigurationError). Coba lagi.',
    );
  });
  test('server rejection shows status', () {
    expect(signInFailureMessage(const AuthRejected(401, 'no')),
        'Gagal masuk (server 401). Coba lagi.');
  });
  test('other error shows type', () {
    expect(signInFailureMessage(StateError('x')),
        'Gagal masuk (StateError). Coba lagi.');
  });
  test('server rejection shows Better Auth code', () {
    expect(
        signInFailureMessage(
            const AuthRejected(400, '{"code":"MISSING_ORIGIN","error":"x"}')),
        'Gagal masuk (server 400 MISSING_ORIGIN). Coba lagi.');
  });
}
