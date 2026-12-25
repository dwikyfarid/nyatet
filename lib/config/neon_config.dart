/// Alamat backend Neon (project `nyatet`, Singapura).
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

/// Halaman di domain tepercaya Neon Auth yang meneruskan hasil login ke app
/// (`site/masuk.html` → `com.nyatet.nyatet://masuk`). Neon Auth hanya mau
/// redirect ke http/https, tidak langsung ke skema app.
final Uri kSignInReturnPage =
    Uri.parse('https://dwikyfarid.github.io/nyatet/masuk.html');
