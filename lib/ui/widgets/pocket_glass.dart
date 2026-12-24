// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../domain/pocket/pocket_id.dart';
import '../format.dart';
import '../v2/tokens.dart';
import 'pocket_tile.dart';
import 'water_pour.dart';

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
              _LiveGlass(
                balance: balance,
                level: level,
                out: out,
                edge: edge,
                water: water,
                dashed: state == GlassState.kosong,
                tag: tag,
                tagColor: tagColor,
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

/// Gambar gelas yang bereaksi pada perubahan saldo: bertambah = diguyur dari
/// atas, berkurang = air turun dan nominalnya melayang. Diam bila pengguna
/// meminta kurangi gerakan.
class _LiveGlass extends StatefulWidget {
  const _LiveGlass({
    required this.balance,
    required this.level,
    required this.out,
    required this.edge,
    required this.water,
    required this.dashed,
    required this.tag,
    required this.tagColor,
  });

  final double balance;
  final double level;
  final double out;
  final Color edge;
  final Color water;
  final bool dashed;
  final String tag;
  final Color tagColor;

  @override
  State<_LiveGlass> createState() => _LiveGlassState();
}

class _LiveGlassState extends State<_LiveGlass> with TickerProviderStateMixin {
  static const Size _size = Size(60, 62);

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  PourSimulation? _pour;

  late final AnimationController _drop;
  double _dropFrom = 0;
  double _spent = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _drop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
      value: 1,
    );
  }

  @override
  void didUpdateWidget(_LiveGlass old) {
    super.didUpdateWidget(old);
    final diff = widget.balance - old.balance;
    if (diff.abs() < 0.005) return;
    _stopPour();
    _drop.value = 1;
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (diff > 0) {
      _pour = PourSimulation(from: old.level, to: widget.level, size: _size);
      _last = Duration.zero;
      _ticker.start();
    } else {
      _dropFrom = old.level;
      _spent = -diff;
      _drop.forward(from: 0);
    }
  }

  void _tick(Duration elapsed) {
    final pour = _pour!;
    pour.advance((elapsed - _last).inMicroseconds / 1e6);
    _last = elapsed;
    if (pour.done) setState(_stopPour);
  }

  void _stopPour() {
    _ticker.stop();
    _pour?.dispose();
    _pour = null;
  }

  @override
  void dispose() {
    _stopPour();
    _ticker.dispose();
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final pour = _pour;
    return SizedBox.fromSize(
      size: _size,
      child: AnimatedBuilder(
        animation: _drop,
        builder: (context, tag) {
          final p = _drop.value;
          final settle = Curves.easeOutBack.transform(math.min(1, p / 0.75));
          final level =
              (_dropFrom + (widget.level - _dropFrom) * settle).clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: GlassPainter(
                    level: p < 1 ? level : widget.level,
                    out: widget.out,
                    edge: widget.edge,
                    water: widget.water,
                    hatch: t.divider,
                    hatchLine: t.controlLine,
                    dashed: widget.dashed,
                    pour: pour,
                  ),
                ),
              ),
              if (tag != null) tag,
              if (pour != null)
                Positioned.fill(
                  key: const Key('gelas-diguyur'),
                  child: CustomPaint(
                    painter: PourPainter(
                      pour,
                      stream: t.waterMid,
                      drops: Color.lerp(t.waterMid, t.primary, 0.45)!,
                    ),
                  ),
                ),
              if (p < 1)
                Positioned(
                  left: -12,
                  right: -12,
                  top: 8 - 30 * p,
                  child: Opacity(
                    opacity: math.min(1, (1 - p) * 2),
                    child: Text(
                      '−${glassAmount(_spent)}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: t.deepWater,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
        child: widget.tag.isEmpty
            ? null
            : Positioned(
                left: 0,
                right: 0,
                top: 4,
                child: Text(
                  widget.tag,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: widget.tagColor,
                  ),
                ),
              ),
      ),
    );
  }
}

/// Gelas terbuka di atas, dasar membulat. [level] = tinggi air, [out] =
/// batas atas arsir (air + yang sudah keluar), keduanya 0..1.
class GlassPainter extends CustomPainter {
  GlassPainter({
    required this.level,
    required this.out,
    required this.edge,
    required this.water,
    required this.hatch,
    required this.hatchLine,
    this.dashed = false,
    this.wave = true,
    this.pour,
  }) : super(repaint: pour);

  final double level;
  final double out;
  final Color edge;
  final Color water;
  final Color hatch;
  final Color hatchLine;
  final bool dashed;
  final bool wave;

  /// Selama diguyur, permukaan air mengikuti simulasi, bukan [level].
  final PourSimulation? pour;

  @override
  void paint(Canvas canvas, Size size) {
    final level = pour?.level ?? this.level;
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
    if (pour case final pour?) {
      canvas.drawPath(pour.waterPath, Paint()..color = water);
    } else if (level > 0) {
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
      o.pour != pour ||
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
