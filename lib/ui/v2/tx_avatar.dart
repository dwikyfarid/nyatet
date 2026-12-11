// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../data/database/app_database.dart';
import 'tokens.dart';

/// Ikon baris transaksi bertema air (mockup Transaksi, 11 Des 2026):
/// keluar = gelas kecil berisi air, masuk = air turun ke wadah, wishlist =
/// tempayan, transfer = panah tukar.
class WaterTxAvatar extends StatelessWidget {
  const WaterTxAvatar({super.key, required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: Color(0xFFF2F3FA),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: type == TransactionType.transfer
            ? Icon(Icons.swap_horiz, size: 20, color: t.primary)
            : CustomPaint(
                size: const Size.square(24),
                painter: _TxGlyph(type, t.primary, t.water, t.waterMid),
              ),
      ),
    );
  }
}

class _TxGlyph extends CustomPainter {
  const _TxGlyph(this.type, this.line, this.water, this.waterMid);

  final String type;
  final Color line;
  final Color water;
  final Color waterMid;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = water;
    switch (type) {
      case TransactionType.inFlow:
        // Air turun ke wadah.
        canvas.drawPath(
          Path()
            ..moveTo(3, 14)
            ..lineTo(21, 14)
            ..lineTo(21, 18)
            ..arcToPoint(const Offset(18, 21), radius: const Radius.circular(3))
            ..lineTo(6, 21)
            ..arcToPoint(const Offset(3, 18), radius: const Radius.circular(3))
            ..close(),
          fill,
        );
        canvas.drawPath(
          Path()
            ..moveTo(3, 14)
            ..lineTo(21, 14)
            ..lineTo(21, 18)
            ..arcToPoint(const Offset(18, 21), radius: const Radius.circular(3))
            ..lineTo(6, 21)
            ..arcToPoint(const Offset(3, 18), radius: const Radius.circular(3))
            ..close()
            ..moveTo(12, 2)
            ..lineTo(12, 11)
            ..moveTo(8, 7)
            ..lineTo(12, 11)
            ..lineTo(16, 7),
          stroke,
        );
      case TransactionType.goalDeposit || TransactionType.goalWithdrawal:
        // Tempayan wishlist dengan air di dasar.
        final jar = Path()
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
          ..close();
        canvas.save();
        canvas.clipPath(jar);
        canvas.drawRect(const Rect.fromLTRB(0, 15, 24, 24), fill);
        canvas.restore();
        canvas.drawPath(jar, stroke);
      default:
        // Gelas kantong yang dituang keluar.
        final glass = Path()
          ..moveTo(7, 3)
          ..lineTo(7, 18)
          ..arcToPoint(const Offset(10, 21),
              radius: const Radius.circular(3), clockwise: false)
          ..lineTo(14, 21)
          ..arcToPoint(const Offset(17, 18),
              radius: const Radius.circular(3), clockwise: false)
          ..lineTo(17, 3);
        canvas.save();
        canvas.clipPath(Path.from(glass)..close());
        canvas.drawRect(
            const Rect.fromLTRB(0, 11, 24, 24), Paint()..color = waterMid);
        canvas.restore();
        canvas.drawPath(glass, stroke);
    }
  }

  @override
  bool shouldRepaint(_TxGlyph o) =>
      o.type != type || o.line != line || o.water != water;
}

/// Teks pertama sub-baris: ke/dari gelas mana uangnya.
String waterTxPlace(String type, String? categoryName) => switch (type) {
      TransactionType.inFlow => 'masuk ke Belum dibagi',
      TransactionType.goalDeposit => 'tuang ke wishlist',
      TransactionType.goalWithdrawal => 'ambil dari wishlist',
      TransactionType.transfer => 'pindah',
      _ => categoryName == null ? 'tanpa gelas' : 'gelas $categoryName',
    };
