// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../domain/pocket/pocket_id.dart';
import '../format.dart';
import '../v2/tetes_style.dart';
import '../v2/tokens.dart';
import 'pocket_tile.dart';
import 'vessel.dart';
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

String glassStatusText(GlassState s) => switch (s) {
      GlassState.minus => 'Minus',
      GlassState.hampir => 'Hampir habis',
      GlassState.kosong => 'Kosong',
      GlassState.wishlist => 'Wishlist',
      GlassState.aman => 'Aman',
    };

/// Satu gelas kantong di Beranda: wadah sesuai keperluannya, air = saldo
/// dibanding alokasi bulan ini, mukanya mengikuti keadaannya.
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
    this.look,
  });

  final PocketId id;
  final String name;
  final double balance;
  final double monthAllocation;

  /// Pengeluaran kantong ini pada bulan terpilih.
  final double spent;

  /// Bulan beruntun gelas ini aman (gamifikasi), 0 = tanpa bintang.
  final int stars;
  final VoidCallback? onTap;

  /// null = rupa bawaan dari [name].
  final GlassLook? look;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final state = glassState(
      id: id,
      balance: balance,
      monthAllocation: monthAllocation,
    );
    final level = glassLevel(
      balance: balance,
      monthAllocation: monthAllocation,
      spent: spent,
    );
    final warning = switch (state) {
      GlassState.minus => t.redText,
      GlassState.hampir => t.amberText,
      _ => null,
    };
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
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LiveVessel(
                look: look ??
                    (id is GoalPocket
                        ? GlassLooks.wish(name)
                        : GlassLook.of(Vessel.forName(name))),
                balance: balance,
                level: level,
                face: vesselFace(state, level),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TetesStyle.body(14),
                    ),
                  ),
                  if (stars > 0) ...[
                    const SizedBox(width: 3),
                    const Icon(Icons.star_rounded,
                        size: 16, color: TetesStyle.goldDeep),
                    Text('$stars', style: TetesStyle.body(13, heavy: true)),
                  ],
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (warning != null)
                    Icon(Icons.arrow_drop_down_rounded,
                        size: 22, color: warning),
                  Flexible(
                    child: Text(
                      glassAmount(balance),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TetesStyle.title(18, color: warning),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Isi gelas 0..1. Kapasitasnya alokasi; tanpa alokasi, seukuran isinya.
double glassLevel({
  required double balance,
  required double monthAllocation,
  required double spent,
}) {
  final capacity = math.max(
    monthAllocation,
    math.max(balance, 0.0) + math.max(spent, 0.0),
  );
  return capacity <= 0 ? 0 : (balance / capacity).clamp(0.0, 1.0);
}

VesselFace vesselFace(GlassState state, double level) => switch (state) {
      GlassState.minus || GlassState.hampir => VesselFace.cemas,
      _ when level <= 0 => VesselFace.tidur,
      _ when level >= 0.85 => VesselFace.senang,
      _ => VesselFace.biasa,
    };

/// Wadah yang bereaksi pada perubahan saldo: bertambah = diguyur dari atas,
/// berkurang = air turun, wadah bergoyang, dan nominalnya melayang. Diam bila
/// pengguna meminta kurangi gerakan.
class _LiveVessel extends StatefulWidget {
  const _LiveVessel({
    required this.look,
    required this.balance,
    required this.level,
    required this.face,
  });

  final GlassLook look;
  final double balance;
  final double level;
  final VesselFace face;

  @override
  State<_LiveVessel> createState() => _LiveVesselState();
}

class _LiveVesselState extends State<_LiveVessel>
    with TickerProviderStateMixin {
  static const double _size = 92;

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
  void didUpdateWidget(_LiveVessel old) {
    super.didUpdateWidget(old);
    final diff = widget.balance - old.balance;
    if (diff.abs() < 0.005) return;
    _stopPour();
    _drop.value = 1;
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (diff > 0) {
      _pour = PourSimulation(
        from: old.level,
        to: widget.level,
        size: Size(100, widget.look.vessel.depth),
      );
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
    final pour = _pour;
    final look = widget.look;
    final v = look.vessel;
    return SizedBox.square(
      dimension: _size,
      child: AnimatedBuilder(
        animation: _drop,
        builder: (context, _) {
          final p = _drop.value;
          final settle = Curves.easeOutBack.transform(math.min(1, p / 0.75));
          final level =
              (_dropFrom + (widget.level - _dropFrom) * settle).clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Transform.rotate(
                angle: 0.13 * math.sin(p * 4 * math.pi) * (1 - p),
                alignment: const Alignment(0, 0.9),
                child: CustomPaint(
                  size: const Size.square(_size),
                  painter: VesselPainter(
                    vessel: v,
                    level: p < 1 ? level : widget.level,
                    face: widget.face,
                    pour: pour,
                    tone: look.tone,
                  ),
                ),
              ),
              if (pour != null)
                Transform.scale(
                  key: const Key('gelas-diguyur'),
                  scale: _size / 100,
                  alignment: Alignment.topLeft,
                  child: Transform.translate(
                    offset: Offset(0, v.bottom - v.depth),
                    child: CustomPaint(
                      painter: PourPainter(pour,
                          stream: look.fill, drops: look.dark),
                    ),
                  ),
                ),
              if (p < 1)
                Positioned(
                  left: -12,
                  right: -12,
                  top: 14 - 30 * p,
                  child: Opacity(
                    opacity: math.min(1, (1 - p) * 2),
                    child: Center(
                      child: DecoratedBox(
                        decoration: const ShapeDecoration(
                          color: Colors.white,
                          shape: StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            '−${glassAmount(_spent)}',
                            maxLines: 1,
                            textScaler: TextScaler.noScaling,
                            style: TetesStyle.title(18, color: TetesStyle.ink),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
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
