/// Alamat backend Neon (project `nyatet`, Singapura) dan client ID Google.
/// Bukan rahasia: aksesnya dijaga RLS + JWT per pengguna.
library;

/// Neon Auth (Better Auth terkelola).
final Uri kNeonAuthBase = Uri.parse(
  'https://ep-fragrant-lab-bi2myoq7.neonauth.c-5.ap-southeast-1.aws.neon.tech/nyatet/auth',
);

/// Neon Data API (PostgREST).
final Uri kNeonDataApiBase = Uri.parse(
  'https://ep-fragrant-lab-bi2myoq7.apirest.c-5.ap-southeast-1.aws.neon.tech/nyatet/rest/v1',
);

/// OAuth Web client (Google Cloud "Nyatet") = `serverClientId` di
/// google_sign_in, supaya ID token cocok dengan Neon Auth.
const String kGoogleServerClientId =
    '123628447971-vjqolmdnu77l1k46m8e5bt9qprvcu8jr.apps.googleusercontent.com';
