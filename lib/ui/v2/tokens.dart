// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

/// Token UI v2 (D-70). Semua warna/radius lewat kelas ini — layar tidak boleh
/// memakai warna harfiah. Nilai kontras sudah diukur PM:
/// amber #7A5200 di #FFEFCF (6.1:1), primary #39579C (6.96:1), red #BA1A1A
/// (6.46:1), garis kontrol #767680, label chart #46464F.
@immutable
class NyatetTokens extends ThemeExtension<NyatetTokens> {
  const NyatetTokens({
    required this.primary,
    required this.surface,
    required this.divider,
    required this.controlLine,
    required this.label,
    required this.amberText,
    required this.amberBg,
    required this.redText,
    required this.redBg,
    required this.radius,
    required this.heroSize,
    required this.water,
    required this.waterMid,
    required this.deepWater,
    required this.background,
    required this.navBg,
    required this.gold,
  });

  final Color primary;
  final Color surface;
  final Color divider;
  final Color controlLine;
  final Color label;
  final Color amberText;
  final Color amberBg;
  final Color redText;
  final Color redBg;
  final double radius;
  final double heroSize;

  /// Air muda: isi gelas, indikator nav, FAB Catat.
  final Color water;

  /// Air sedang: isi gelas di mode Atur.
  final Color waterMid;

  /// Teks di atas air muda.
  final Color deepWater;

  /// Latar layar (kartu tetap putih).
  final Color background;

  /// Latar menu bawah.
  final Color navBg;

  /// Tetes emas logo; aksen gamifikasi.
  final Color gold;

  static const NyatetTokens light = NyatetTokens(
    primary: Color(0xFF39579C),
    surface: Color(0xFFFFFFFF),
    divider: Color(0xFFECECF4),
    controlLine: Color(0xFF767680),
    label: Color(0xFF46464F),
    amberText: Color(0xFF7A5200),
    amberBg: Color(0xFFFFEFCF),
    redText: Color(0xFFBA1A1A),
    redBg: Color(0xFFFFDAD6),
    radius: 16,
    heroSize: 26,
    water: Color(0xFFDCE1FF),
    waterMid: Color(0xFF9FB4EA),
    deepWater: Color(0xFF00164B),
    background: Color(0xFFFAF9FF),
    navBg: Color(0xFFECECF4),
    gold: Color(0xFFE8A93A),
  );

  static NyatetTokens of(BuildContext context) =>
      Theme.of(context).extension<NyatetTokens>() ?? light;

  @override
  NyatetTokens copyWith({
    Color? primary,
    Color? surface,
    Color? divider,
    Color? controlLine,
    Color? label,
    Color? amberText,
    Color? amberBg,
    Color? redText,
    Color? redBg,
    double? radius,
    double? heroSize,
    Color? water,
    Color? waterMid,
    Color? deepWater,
    Color? background,
    Color? navBg,
    Color? gold,
  }) =>
      NyatetTokens(
        primary: primary ?? this.primary,
        surface: surface ?? this.surface,
        divider: divider ?? this.divider,
        controlLine: controlLine ?? this.controlLine,
        label: label ?? this.label,
        amberText: amberText ?? this.amberText,
        amberBg: amberBg ?? this.amberBg,
        redText: redText ?? this.redText,
        redBg: redBg ?? this.redBg,
        radius: radius ?? this.radius,
        heroSize: heroSize ?? this.heroSize,
        water: water ?? this.water,
        waterMid: waterMid ?? this.waterMid,
        deepWater: deepWater ?? this.deepWater,
        background: background ?? this.background,
        navBg: navBg ?? this.navBg,
        gold: gold ?? this.gold,
      );

  @override
  NyatetTokens lerp(ThemeExtension<NyatetTokens>? other, double t) {
    if (other is! NyatetTokens) return this;
    return NyatetTokens(
      primary: Color.lerp(primary, other.primary, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      controlLine: Color.lerp(controlLine, other.controlLine, t)!,
      label: Color.lerp(label, other.label, t)!,
      amberText: Color.lerp(amberText, other.amberText, t)!,
      amberBg: Color.lerp(amberBg, other.amberBg, t)!,
      redText: Color.lerp(redText, other.redText, t)!,
      redBg: Color.lerp(redBg, other.redBg, t)!,
      radius: lerpDouble(radius, other.radius, t),
      heroSize: lerpDouble(heroSize, other.heroSize, t),
      water: Color.lerp(water, other.water, t)!,
      waterMid: Color.lerp(waterMid, other.waterMid, t)!,
      deepWater: Color.lerp(deepWater, other.deepWater, t)!,
      background: Color.lerp(background, other.background, t)!,
      navBg: Color.lerp(navBg, other.navBg, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
    );
  }

  static double lerpDouble(double a, double b, double t) => a + (b - a) * t;
}

/// Tema v2: satu kelas, dipakai MaterialApp light & dark.
class NyatetTheme {
  const NyatetTheme._();

  /// D-73: hanya tema terang; tidak ada mode gelap.
  static ThemeData light() => _build(NyatetTokens.light, Brightness.light);

  static ThemeData _build(NyatetTokens t, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: t.primary,
      brightness: brightness,
    ).copyWith(
      primary: t.primary,
      surface: t.surface,
      error: t.redText,
      outline: t.controlLine,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: t.background,
      dividerColor: t.divider,
      extensions: [t],
      appBarTheme: AppBarTheme(
        backgroundColor: t.background,
        surfaceTintColor: Colors.transparent,
        // Mockup v2: judul rata kiri, aksi di kanan.
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: t.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(t.radius),
          side: BorderSide(color: t.divider),
        ),
      ),
      // Tema air: menu bawah abu muda, indikator air muda.
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.navBg,
        indicatorColor: t.water,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 11,
            fontWeight:
                s.contains(WidgetState.selected) ? FontWeight.w500 : null,
            color: s.contains(WidgetState.selected)
                ? const Color(0xFF1B1B21)
                : t.label,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? const Color(0xFF1B1B21)
                : t.label,
          ),
        ),
      ),
      listTileTheme: const ListTileThemeData(minVerticalPadding: 12),
    );
  }
}

/// Warna chart Dashboard (SPEC v2 §9.1). Hanya dipakai `balance_chart.dart`;
/// layar tetap memakai [NyatetTokens].
class ChartTokens {
  const ChartTokens._();

  /// Bayangan masuk (gradasi 10% di garis nol → 42% di ujung).
  static const Color inShadow = Color(0xFF6F8BD6);

  /// Bayangan keluar = terpakai + disisihkan (10% → 40%).
  static const Color outShadow = Color(0xFF8A8A99);

  /// Bar balance ≥ 0; < 0 memakai [NyatetTokens.redText].
  static const Color balance = Color(0xFF2E4C93);

  /// Dua garis grid putus di ±maks.
  static const Color grid = Color(0xFFC6C5D0);

  /// Cincin bar balance supaya terbaca di atas bayangan.
  static const Color ring = Color(0xFFFFFFFF);
}
