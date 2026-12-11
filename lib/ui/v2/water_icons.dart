// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

/// Logo "n geometris" (LOGO-SPEC, 11 Des 2026): lengkung #6F8BD1, kaki kiri
/// #39579C, kaki kanan #9FB4EA, tetes emas #E8A93A. Kanvas 96×96.
class NyatetLogoMark extends StatelessWidget {
  const NyatetLogoMark({super.key, this.size = 26});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size.square(size),
          painter: const _LogoPainter(),
        ),
      );
}

/// Logo + wordmark "nyatet" untuk judul Beranda.
class NyatetLogo extends StatelessWidget {
  const NyatetLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'nyatet',
      header: true,
      excludeSemantics: true,
      // AppBar sempit (skala teks besar): cukup tanda logo, wordmark tidak
      // dipotong.
      child: LayoutBuilder(
        builder: (context, c) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const NyatetLogoMark(),
            if (c.maxWidth >=
                34 + MediaQuery.textScalerOf(context).scale(72)) ...[
              const SizedBox(width: 6),
              Text(
                'nyatet',
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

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
      stroke(arch),
    );
    canvas.drawLine(const Offset(30, 48), const Offset(30, 76), stroke(stem));
    canvas.drawCircle(const Offset(30, 76), 7, Paint()..color = stem);
    canvas.drawLine(const Offset(66, 48), const Offset(66, 56), stroke(leg));
    canvas.drawCircle(const Offset(66, 56), 7, Paint()..color = leg);
    canvas.drawPath(_dropPath(66, 67, 6.5, 78.5), Paint()..color = drop);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
        // Tiga gelas dengan permukaan air: kantong-kantong di Beranda.
        for (final (x, top, w, water) in const [
          (3.0, 8.0, 5.0, 15.0),
          (10.0, 4.0, 5.0, 12.0),
          (17.0, 11.0, 4.0, 16.0),
        ]) {
          canvas.drawPath(_glass(x, top, w, 20), p);
          canvas.drawLine(Offset(x, water), Offset(x + w, water), p);
        }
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

  static Path _glass(double x, double top, double w, double bottom) => Path()
    ..moveTo(x, top)
    ..lineTo(x, bottom - 1)
    ..quadraticBezierTo(x, bottom, x + 1, bottom)
    ..lineTo(x + w - 1, bottom)
    ..quadraticBezierTo(x + w, bottom, x + w, bottom - 1)
    ..lineTo(x + w, top);

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
