// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/pocket/pocket_id.dart';
import '../format.dart';
import '../v2/tokens.dart';
import 'pocket_tile.dart';

/// Nominal ringkas tanpa "Rp" untuk label gelas: 1,2 jt · 450 rb.
String glassAmount(double v) => formatShortRupiah(v).replaceFirst('Rp ', '');

/// Status kantong untuk gelas: label teks selalu tampil (bukan hanya warna).
enum GlassState { aman, hampir, minus, kosong, wishlist }

GlassState glassState({
  required PocketId id,
  required double balance,
  required double monthAllocation,
}) {
  if (balance < -0.005) return GlassState.minus;
  if (id is GoalPocket) return GlassState.wishlist;
  if (balance.abs() < 0.005) {
    return monthAllocation > 0 ? GlassState.kosong : GlassState.aman;
  }
  return switch (pocketStatus(
    id: id,
    balance: balance,
    monthAllocation: monthAllocation,
  )) {
    PocketStatus.hampirHabis => GlassState.hampir,
    _ => GlassState.aman,
  };
}

String glassTag(GlassState s) => switch (s) {
      GlassState.minus => 'MINUS',
      GlassState.hampir => 'HAMPIR',
      GlassState.kosong => 'KOSONG',
      GlassState.wishlist => 'WISHLIST',
      GlassState.aman => '',
    };

String glassStatusText(GlassState s) => switch (s) {
      GlassState.minus => 'Minus',
      GlassState.hampir => 'Hampir habis',
      GlassState.kosong => 'Kosong',
      GlassState.wishlist => 'Wishlist',
      GlassState.aman => 'Aman',
    };

/// Satu gelas kantong di Beranda (mockup tema air): tinggi gelas =
/// alokasi bulan ini, air = saldo kantong, arsir di atas air = yang sudah
/// keluar bulan ini.
class PocketGlassTile extends StatelessWidget {
  const PocketGlassTile({
    super.key,
    required this.id,
    required this.name,
    required this.balance,
    required this.monthAllocation,
    required this.spent,
    this.stars = 0,
    this.onTap,
  });

  final PocketId id;
  final String name;
  final double balance;
  final double monthAllocation;

  /// Pengeluaran kantong ini pada bulan terpilih (arsir).
  final double spent;

  /// Bulan beruntun gelas ini aman (gamifikasi), 0 = tanpa bintang.
  final int stars;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final state = glassState(
      id: id,
      balance: balance,
      monthAllocation: monthAllocation,
    );
    // Kapasitas gelas: alokasi; tanpa alokasi, gelas seukuran isinya.
    final double capacity = math.max(
      monthAllocation,
      math.max(balance, 0.0) + math.max(spent, 0.0),
    );
    final level =
        capacity <= 0 ? 0.0 : (balance / capacity).clamp(0.0, 1.0).toDouble();
    final out = capacity <= 0
        ? 0.0
        : ((math.max(balance, 0.0) + spent) / capacity)
            .clamp(0.0, 1.0)
            .toDouble();
    final (edge, water, tagColor, numColor) = switch (state) {
      GlassState.minus => (t.redText, t.water, t.redText, t.redText),
      GlassState.hampir => (
          t.amberText,
          const Color(0xFFF2D58A),
          t.amberText,
          null
        ),
      GlassState.kosong => (t.controlLine, t.water, t.label, t.label),
      GlassState.wishlist => (
          t.primary,
          const Color(0xFFE0E2EC),
          t.label,
          null
        ),
      GlassState.aman => (t.primary, t.water, t.label, null),
    };
    final tag = glassTag(state);
    final double alloc = monthAllocation > 0 ? monthAllocation : capacity;
    final semantic = '$name, sisa ${formatRupiah(balance)}'
        '${monthAllocation > 0 ? ' dari ${id is GoalPocket ? 'setoran' : 'alokasi'} ${formatRupiah(monthAllocation)}' : ''}'
        ', ${glassStatusText(state)}'
        '${stars > 0 ? ', $stars bintang' : ''}';

    return Semantics(
      button: onTap != null,
      label: semantic,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 60,
                height: 62,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: GlassPainter(
                          level: level,
                          out: out,
                          edge: edge,
                          water: water,
                          hatch: t.divider,
                          hatchLine: t.controlLine,
                          dashed: state == GlassState.kosong,
                        ),
                      ),
                    ),
                    if (tag.isNotEmpty)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 4,
                        child: Text(
                          tag,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: tagColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text.rich(
                TextSpan(
                  text: name,
                  children: [
                    if (stars > 0)
                      TextSpan(
                        text: ' ★$stars',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: t.amberText,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, height: 1.25),
              ),
              Text.rich(
                TextSpan(
                  text: state == GlassState.kosong ? '0' : glassAmount(balance),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: numColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  children: [
                    // Wishlist tidak berbatas bulanan: cukup saldonya.
                    if (id is! GoalPocket)
                      TextSpan(
                        text: ' /${glassAmount(alloc)}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w400,
                          color: t.label,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gelas terbuka di atas, dasar membulat. [level] = tinggi air, [out] =
/// batas atas arsir (air + yang sudah keluar), keduanya 0..1.
class GlassPainter extends CustomPainter {
  const GlassPainter({
    required this.level,
    required this.out,
    required this.edge,
    required this.water,
    required this.hatch,
    required this.hatchLine,
    this.dashed = false,
    this.wave = true,
  });

  final double level;
  final double out;
  final Color edge;
  final Color water;
  final Color hatch;
  final Color hatchLine;
  final bool dashed;
  final bool wave;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final r = math.min(14.0, w / 3);
    final body = RRect.fromLTRBAndCorners(
      0,
      0,
      w,
      h,
      topLeft: const Radius.circular(3),
      topRight: const Radius.circular(3),
      bottomLeft: Radius.circular(r),
      bottomRight: Radius.circular(r),
    );
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

    // Arsir "sudah keluar" di atas air.
    if (out > level) {
      final top = h * (1 - out);
      final bottom = h * (1 - level);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, top, w, bottom));
      final p = Paint()
        ..color = hatch
        ..strokeWidth = 2.2;
      for (var x = -h; x < w + h; x += 6) {
        canvas.drawLine(Offset(x, h), Offset(x + h, 0), p);
      }
      canvas.restore();
      _dashedLine(
          canvas,
          Offset(0, top),
          Offset(w, top),
          Paint()
            ..color = hatchLine
            ..strokeWidth = 1.5);
    }

    // Air dengan permukaan bergelombang halus.
    if (level > 0) {
      final top = h * (1 - level);
      final path = Path()..moveTo(0, top);
      if (wave && level < 0.995) {
        const amp = 1.6;
        for (var x = 0.0; x < w; x += w / 4) {
          path.quadraticBezierTo(x + w / 8, top - amp, x + w / 4, top);
        }
      } else {
        path.lineTo(w, top);
      }
      path
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(path, Paint()..color = water);
    }
    canvas.restore();

    // Dinding gelas (tanpa bibir atas).
    final wall = Path()
      ..moveTo(1, 0)
      ..lineTo(1, h - r)
      ..arcToPoint(Offset(r, h - 1),
          radius: Radius.circular(r - 1), clockwise: false)
      ..lineTo(w - r, h - 1)
      ..arcToPoint(Offset(w - 1, h - r),
          radius: Radius.circular(r - 1), clockwise: false)
      ..lineTo(w - 1, 0);
    final paint = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    if (dashed) {
      for (final metric in wall.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += 7) {
          canvas.drawPath(metric.extractPath(d, d + 4), paint);
        }
      }
    } else {
      canvas.drawPath(wall, paint);
    }
  }

  static void _dashedLine(Canvas c, Offset a, Offset b, Paint p) {
    final len = (b - a).distance;
    final dir = (b - a) / len;
    for (var d = 0.0; d < len; d += 6) {
      c.drawLine(a + dir * d, a + dir * math.min(d + 3, len), p);
    }
  }

  @override
  bool shouldRepaint(GlassPainter o) =>
      o.level != level ||
      o.out != out ||
      o.edge != edge ||
      o.water != water ||
      o.dashed != dashed;
}

/// Kartu "Belum dibagi" bertema air: tinggi air = Belum dibagi ÷ Total kas.
class UnallocatedWaterCard extends StatelessWidget {
  const UnallocatedWaterCard({
    super.key,
    required this.ratio,
    required this.child,
    this.minus = false,
  });

  final double ratio;
  final bool minus;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: minus ? t.redBg : t.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F000000), blurRadius: 2, offset: Offset(0, 1)),
          BoxShadow(
              color: Color(0x0D000000), blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            if (!minus && ratio > 0)
              Positioned.fill(
                child: CustomPaint(
                  painter: _CardWaterPainter(
                    ratio.clamp(0.0, 1.0).toDouble(),
                    t.water,
                  ),
                ),
              ),
            child,
          ],
        ),
      ),
    );
  }
}

class _CardWaterPainter extends CustomPainter {
  const _CardWaterPainter(this.ratio, this.color);

  final double ratio;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height * (1 - ratio);
    final path = Path()..moveTo(0, top);
    final step = size.width / 8;
    for (var x = 0.0; x < size.width; x += step) {
      path.quadraticBezierTo(x + step / 2, top - 5, x + step, top);
    }
    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CardWaterPainter o) =>
      o.ratio != ratio || o.color != color;
}
