// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import 'svg_path.dart';
import 'tetes_style.dart';

/// Logo "n geometris" (LOGO-SPEC, 11 Des 2026): lengkung #6F8BD1, kaki kiri
/// #39579C, kaki kanan #9FB4EA, tetes emas #E8A93A. Kanvas 96×96.
class NyatetLogoMark extends StatelessWidget {
  const NyatetLogoMark({super.key, this.size = 26, this.onSky = false});

  final double size;

  /// Di atas langit biru: huruf putih, tetes tetap emas.
  final bool onSky;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size.square(size),
          painter: _LogoPainter(onSky: onSky),
        ),
      );
}

/// Logo + wordmark "nyatet" untuk judul Beranda.
class NyatetLogo extends StatelessWidget {
  const NyatetLogo({super.key, this.onSky = false});

  final bool onSky;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'nyatet',
      header: true,
      excludeSemantics: true,
      // AppBar sempit (skala teks besar): cukup tanda logo, wordmark tidak
      // dipotong.
      child: LayoutBuilder(
        builder: (context, c) {
          final word = TextSpan(
            text: 'nyatet',
            style: onSky
                ? TetesStyle.title(22, color: Colors.white)
                : TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
          );
          final width = TextPainter.computeWidth(
            text: word,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          );
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NyatetLogoMark(onSky: onSky),
              if (c.maxWidth >= 26 + 6 + width) ...[
                const SizedBox(width: 6),
                Text.rich(word, maxLines: 1, softWrap: false),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter({this.onSky = false});

  final bool onSky;

  static const arch = Color(0xFF6F8BD1);
  static const stem = Color(0xFF39579C);
  static const leg = Color(0xFF9FB4EA);
  static const drop = Color(0xFFE8A93A);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 96, size.height / 96);
    Paint stroke(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14;
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(48, 48), radius: 18),
      3.141592653589793,
      3.141592653589793,
      false,
      stroke(onSky ? Colors.white : arch),
    );
    canvas.drawLine(const Offset(30, 48), const Offset(30, 76),
        stroke(onSky ? Colors.white : stem));
    canvas.drawCircle(
        const Offset(30, 76), 7, Paint()..color = onSky ? Colors.white : stem);
    canvas.drawLine(const Offset(66, 48), const Offset(66, 56),
        stroke(onSky ? Colors.white : leg));
    canvas.drawCircle(
        const Offset(66, 56), 7, Paint()..color = onSky ? Colors.white : leg);
    canvas.drawPath(_dropPath(66, 67, 6.5, 78.5),
        Paint()..color = onSky ? TetesStyle.gold : drop);
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => oldDelegate.onSky != onSky;
}

/// Tetes air: puncak (cx, top), badan lingkaran berjari-jari [r] berpusat di
/// (cx, cy).
Path _dropPath(double cx, double top, double r, double cy) => Path()
  ..moveTo(cx, top)
  ..cubicTo(cx, top, cx - r, cy - 4, cx - r, cy)
  ..arcToPoint(Offset(cx + r, cy), radius: Radius.circular(r), clockwise: false)
  ..cubicTo(cx + r, cy - 4, cx, top, cx, top)
  ..close();

/// Ikon menu bawah bertema air (mockup tema air, 11 Des 2026). Garis 2dp,
/// kanvas 24×24, warna mengikuti [IconTheme].
enum WaterGlyph { beranda, transaksi, laporan, wishlist }

class WaterIcon extends StatelessWidget {
  const WaterIcon(this.glyph, {super.key, this.size});

  final WaterGlyph glyph;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(s),
        painter: _GlyphPainter(glyph, theme.color ?? Colors.black),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final WaterGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (glyph) {
      case WaterGlyph.beranda:
        // Gelas berwajah, seperti gelas di Beranda.
        canvas.drawPath(_face, p);
      case WaterGlyph.transaksi:
        // Tetes + panah keluar/masuk.
        canvas.drawPath(
          Path()
            ..moveTo(9, 3)
            ..cubicTo(6.5, 6.5, 4, 9, 4, 12)
            ..arcToPoint(const Offset(14, 12),
                radius: const Radius.circular(5), clockwise: false)
            ..cubicTo(14, 9, 11.5, 6.5, 9, 3)
            ..close(),
          p,
        );
        canvas.drawPath(
          Path()
            ..moveTo(16, 8)
            ..lineTo(21, 8)
            ..moveTo(19, 6)
            ..lineTo(21, 8)
            ..lineTo(19, 10)
            ..moveTo(21, 16)
            ..lineTo(16, 16)
            ..moveTo(18, 14)
            ..lineTo(16, 16)
            ..lineTo(18, 18),
          p,
        );
      case WaterGlyph.laporan:
        // Dua gelombang di atas garis dasar.
        canvas.drawLine(const Offset(3, 20), const Offset(21, 20), p);
        for (final y in const [15.0, 9.0]) {
          final path = Path()..moveTo(3, y);
          for (var x = 3.0; x < 21; x += 6) {
            path
              ..quadraticBezierTo(x + 1.5, y - 2, x + 3, y)
              ..quadraticBezierTo(x + 4.5, y + 2, x + 6, y);
          }
          canvas.drawPath(path, p);
        }
      case WaterGlyph.wishlist:
        // Tempayan dengan bintang.
        canvas.drawPath(
          Path()
            ..moveTo(7, 3)
            ..lineTo(17, 3)
            ..lineTo(17, 5)
            ..quadraticBezierTo(20, 6.5, 20, 10)
            ..lineTo(20, 18)
            ..arcToPoint(const Offset(17, 21), radius: const Radius.circular(3))
            ..lineTo(7, 21)
            ..arcToPoint(const Offset(4, 18), radius: const Radius.circular(3))
            ..lineTo(4, 10)
            ..quadraticBezierTo(4, 6.5, 7, 5)
            ..close(),
          p,
        );
        canvas.drawPath(
          Path()
            ..moveTo(12, 10.5)
            ..lineTo(13.2, 12.9)
            ..lineTo(15.8, 13.2)
            ..lineTo(13.9, 15)
            ..lineTo(14.4, 17.6)
            ..lineTo(12, 16.3)
            ..lineTo(9.6, 17.6)
            ..lineTo(10.1, 15)
            ..lineTo(8.2, 13.2)
            ..lineTo(10.8, 12.9)
            ..close(),
          p..strokeWidth = 1.6,
        );
    }
  }

  static final Path _face =
      svgPath('M4 4 H20 L18.2 19 Q17.9 21.2 15.7 21.2 H8.3 Q6.1 21.2 5.8 19Z '
          'M9.5 11.5 V12 M14.5 11.5 V12 M10 16 Q12 17.8 14 16');

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
