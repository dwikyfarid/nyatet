// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import 'tokens.dart';

/// Gaya "lucu dan main-main" (disetujui 24 Des 2026), dipasang layar demi
/// layar. Layar yang belum dipasangi tetap memakai [NyatetTheme] biasa.
class TetesStyle {
  const TetesStyle._();

  static const Color ink = Color(0xFF1B1B21);
  static const Color grey = Color(0xFF55555F);
  static const Color gold = Color(0xFFF5B63C);
  static const Color goldDeep = Color(0xFFE0930F);
  static const Color cream = Color(0xFFFFE9BD);
  static const Color onSky = Color(0xFFD5DFFF);

  /// Latar foto nota dan Kamus Tetes.
  static const Color night = Color(0xFF131C39);
  static const Color line = Color(0xFFECEEF6);

  /// Judul dan angka.
  static TextStyle title(double size, {Color? color, double height = 1.2}) =>
      TextStyle(
        fontFamily: 'Fredoka',
        fontWeight: FontWeight.w600,
        fontSize: size,
        height: height,
        color: color,
        letterSpacing: 0,
      );

  /// Teks biasa.
  static TextStyle body(double size, {Color? color, bool heavy = false}) =>
      TextStyle(
        fontFamily: 'Nunito',
        fontWeight: heavy ? FontWeight.w800 : FontWeight.w700,
        fontSize: size,
        height: 1.3,
        color: color,
        letterSpacing: 0,
      );
}

/// Warna langit dan air di kepala layar, mengikuti palet dompet.
class SkyColors {
  const SkyColors(this.sky, this.back, this.deep);

  final Color sky;
  final Color back;
  final Color deep;

  static const SkyColors family =
      SkyColors(Color(0xFF4467BE), Color(0xFF6F8BD1), Color(0xFF2C4A91));

  static SkyColors of(BuildContext context) {
    final t = NyatetTokens.of(context);
    if (t.primary == NyatetTokens.light.primary) return family;
    return SkyColors(
      t.primary,
      Color.lerp(t.primary, t.waterMid, 0.45)!,
      Color.lerp(t.primary, t.deepWater, 0.45)!,
    );
  }
}

/// Huruf dan warna gaya Tetes untuk [child] (layar atau lembar bawah).
class TetesTheme extends StatelessWidget {
  const TetesTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final deep = SkyColors.of(context).deep;
    final text = base.textTheme.apply(
      fontFamily: 'Nunito',
      bodyColor: TetesStyle.ink,
      displayColor: TetesStyle.ink,
    );
    const pill = StadiumBorder();
    final label = TetesStyle.title(16);
    return Theme(
      data: base.copyWith(
        textTheme: text.copyWith(
          titleMedium: TetesStyle.title(20, color: TetesStyle.ink),
        ),
        scaffoldBackgroundColor: Colors.white,
        cardTheme: base.cardTheme.copyWith(
          color: const Color(0xFFF1F3FB),
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        bottomSheetTheme: base.bottomSheetTheme.copyWith(
          backgroundColor: Colors.white,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: TetesStyle.gold,
            foregroundColor: TetesStyle.ink,
            minimumSize: const Size(48, 52),
            shape: pill,
            textStyle: label,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: deep,
            minimumSize: const Size(44, 48),
            shape: pill,
            textStyle: label,
          ),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TetesStyle.body(14, color: TetesStyle.ink),
        child: child,
      ),
    );
  }
}
