import 'neon_auth_client.dart';
import 'platform/browser_nav.dart';

/// Web: bila halaman dibuka kembali dari Google (URL berisi
/// [kSessionVerifierParam]), selesaikan sesi lalu bersihkan URL.
/// Mengembalikan galat bila gagal, `null` bila berhasil atau bukan kembalian.
Future<Object?> completeWebSignInIfReturning(NeonAuthClient auth) async {
  final url = currentPageUrl();
  final verifier = url.queryParameters[kSessionVerifierParam];
  if (verifier == null) return null;
  final rest = Map.of(url.queryParameters)..remove(kSessionVerifierParam);
  replacePageUrl(Uri(
    scheme: url.scheme,
    host: url.host,
    port: url.port,
    path: url.path,
    queryParameters: rest.isEmpty ? null : rest,
  ));
  try {
    await auth.completeBrowserSignIn(verifier);
    return null;
  } on Object catch (e) {
    return e;
  }
}
