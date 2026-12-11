// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../v2/tokens.dart';

/// Tempayan wishlist: air setinggi [ratio] (terkumpul ÷ harga), persen di
/// tengah bila [showPercent].
class WishJar extends StatelessWidget {
  const WishJar({
    super.key,
    required this.ratio,
    this.width = 56,
    this.height = 72,
    this.showPercent = false,
  });

  final double ratio;
  final double width;
  final double height;
  final bool showPercent;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final r = ratio.clamp(0.0, 1.0).toDouble();
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _JarPainter(r, t.primary, t.water),
          child: showPercent
              ? Align(
                  alignment: const Alignment(0, -0.1),
                  child: Text(
                    '${(r * 100).round()}%',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: width / 5.2,
                      fontWeight: FontWeight.w700,
                      color: t.deepWater,
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _JarPainter extends CustomPainter {
  const _JarPainter(this.ratio, this.line, this.water);

  final double ratio;
  final Color line;
  final Color water;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final neck = w * 0.18;
    final shoulder = h * 0.16;
    final r = w * 0.26;
    final sw = (w / 28).clamp(2.0, 3.0).toDouble();
    final body = Path()
      ..moveTo(neck, 0)
      ..lineTo(w - neck, 0)
      ..lineTo(w - neck, shoulder * 0.5)
      ..quadraticBezierTo(w - sw / 2, shoulder, w - sw / 2, shoulder * 2)
      ..lineTo(w - sw / 2, h - r)
      ..arcToPoint(Offset(w - r, h - sw / 2), radius: Radius.circular(r - sw))
      ..lineTo(r, h - sw / 2)
      ..arcToPoint(Offset(sw / 2, h - r), radius: Radius.circular(r - sw))
      ..lineTo(sw / 2, shoulder * 2)
      ..quadraticBezierTo(sw / 2, shoulder, neck, shoulder * 0.5)
      ..close();
    canvas.save();
    canvas.clipPath(body);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    if (ratio > 0) {
      final top = h * (1 - ratio);
      final path = Path()..moveTo(0, top);
      final step = w / 4;
      for (var x = 0.0; x < w; x += step) {
        path.quadraticBezierTo(x + step / 2, top - 2.5, x + step, top);
      }
      path
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(path, Paint()..color = water);
    }
    canvas.restore();
    canvas.drawPath(
      body,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_JarPainter o) =>
      o.ratio != ratio || o.line != line || o.water != water;
}
