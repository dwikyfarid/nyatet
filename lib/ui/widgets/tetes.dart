// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../v2/svg_path.dart';

enum TetesMood {
  senang('Tetes tersenyum', 'M22 116 Q6 118 4 106', 'M118 112 Q134 104 136 88',
      'M61 111 Q70 121 79 111'),
  girang('Tetes girang', 'M22 108 Q6 98 5 80', 'M118 108 Q134 98 135 80',
      'M42 99 Q51 87 60 99 M80 99 Q89 87 98 99'),
  cemas('Tetes cemas', 'M24 122 Q14 132 24 138', 'M116 122 Q126 132 116 138',
      'M59 118 Q64.5 111 70 116 Q75.5 121 81 115 M39 82 L55 77 M101 82 L85 77'),
  tidur('Tetes tidur', 'M22 120 Q10 128 16 136', 'M118 120 Q130 128 124 136',
      'M42 97 Q51 104 60 97 M80 97 Q89 104 98 97 M66 113 Q70 116 74 113');

  const TetesMood(this.label, this._left, this._right, this._lines);

  final String label;
  final String _left;
  final String _right;
  final String _lines;

  static final Map<TetesMood, (Path, Path)> _paths = {
    for (final m in values)
      m: (svgPath('${m._left} ${m._right}'), svgPath(m._lines)),
  };
}

/// Maskot Tetes: tetes emas dari logo. Kanvas 140x160.
class TetesPainter extends CustomPainter {
  const TetesPainter(this.mood, {this.blink = 0});

  final TetesMood mood;

  /// 1 = mata tertutup.
  final double blink;

  static final Path _body = svgPath(
      'M80 5 C75 28 123 58 123 102 C123 130 99 152 70 152 C41 152 17 130 17 102 '
      'C17 64 60 46 80 5Z');
  static final Path _shade =
      svgPath('M123 102 C123 130 99 152 70 152 C50 152 33 142 24 127 '
          'C62 144 104 126 106 66 C116 77 123 89 123 102Z');
  static final Path _shine = svgPath('M34 92 C36 78 45 67 56 58');
  static final Path _mouth = svgPath('M57 106 H83 C83 128 57 128 57 106Z');
  static final Path _tongue = svgPath('M62 119 Q70 113 78 119 Q70 125 62 119Z');
  static final Path _sweat =
      svgPath('M112 58 C112 58 105 67 105 72 C105 81 119 81 119 72 '
          'C119 67 112 58 112 58Z');

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 140, size.height / 160);
    Paint fill(int c) => Paint()..color = Color(c);
    Paint line(int c, double w) => fill(c)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final (arms, lines) = TetesMood._paths[mood]!;
    canvas
      ..drawPath(arms, line(0xFFD9921F, 11))
      ..drawPath(_body, fill(0xFFF5B63C))
      ..drawPath(_shade, fill(0xFFE39E28))
      ..drawPath(_shine, line(0xFFFFE3A1, 8));
    for (final (x, c) in const [(38.0, 0xFFF0805A), (102.0, 0xFFE8734E)]) {
      canvas.drawOval(
          Rect.fromCenter(center: Offset(x, 112), width: 16, height: 11),
          fill(c));
    }
    if (mood == TetesMood.senang || mood == TetesMood.cemas) {
      final open = 1 - 0.9 * blink;
      for (final x in const [51.0, 89.0]) {
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset(x, 97), width: 17, height: 21 * open),
            fill(0xFF2A1C12));
        if (blink < 0.4) {
          canvas.drawCircle(Offset(x + 3, 92.5), 3.4, fill(0xFFFFFFFF));
        }
      }
    }
    canvas.drawPath(lines, line(0xFF2A1C12, 5));
    if (mood == TetesMood.girang) {
      canvas
        ..drawPath(_mouth, fill(0xFF7A2E1D))
        ..drawPath(_tongue, fill(0xFFF0805A));
    }
    if (mood == TetesMood.cemas) canvas.drawPath(_sweat, fill(0xFFBFD0FF));
  }

  @override
  bool shouldRepaint(TetesPainter o) => o.mood != mood || o.blink != blink;
}

/// Tetes yang hidup: mengapung dan berkedip sesekali, lalu melompat girang
/// tiap [cheer] bertambah atau saat disentuh. Diam bila pengguna meminta
/// kurangi gerakan atau saat [awake] mati (tab lain terbuka).
class Tetes extends StatefulWidget {
  const Tetes({
    super.key,
    required this.mood,
    this.width = 124,
    this.cheer,
    this.awake = true,
  });

  final TetesMood mood;
  final double width;

  /// Jumlah catatan; null = belum diketahui.
  final int? cheer;
  final bool awake;

  @override
  State<Tetes> createState() => _TetesState();
}

class _TetesState extends State<Tetes> with TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 3600));
  late final AnimationController _hop = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))
    ..addStatusListener((s) {
      // Selesai melompat: wajah kembali seperti semula.
      if (s == AnimationStatus.completed) setState(() {});
    });
  Timer? _idle;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _schedule();
  }

  @override
  void didUpdateWidget(Tetes old) {
    super.didUpdateWidget(old);
    if (old.awake != widget.awake) _schedule();
    if ((old.cheer, widget.cheer) case (final a?, final b?) when b > a) {
      _jump();
    }
  }

  /// Mengapung satu putaran, istirahat, ulangi: hidup tanpa menggambar terus.
  void _schedule() {
    _idle?.cancel();
    if (_still || !widget.awake) {
      _float.value = 0;
      return;
    }
    unawaited(_float.forward(from: 0));
    _idle = Timer.periodic(const Duration(seconds: 6), (_) {
      if (TickerMode.valuesOf(context).enabled) _float.forward(from: 0);
    });
  }

  void _jump() {
    if (_still) return;
    _hop.forward(from: 0);
    setState(() {});
  }

  @override
  void dispose() {
    _idle?.cancel();
    _float.dispose();
    _hop.dispose();
    super.dispose();
  }

  static final Animatable<double> _hopY = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 8.0), weight: 14),
    TweenSequenceItem(tween: Tween(begin: 8.0, end: -34.0), weight: 22),
    TweenSequenceItem(tween: Tween(begin: -34.0, end: 6.0), weight: 22),
    TweenSequenceItem(tween: Tween(begin: 6.0, end: 0.0), weight: 17),
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 25),
  ]);

  @override
  Widget build(BuildContext context) {
    final size = Size(widget.width, widget.width * 160 / 140);
    return Semantics(
      image: true,
      label: widget.mood.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: _jump,
        child: AnimatedBuilder(
          animation: Listenable.merge([_float, _hop]),
          builder: (context, _) {
            final f = _float.value;
            final hopping = _hop.isAnimating;
            final y = hopping ? _hopY.transform(_hop.value) : 0.0;
            final bob = math.sin(f * math.pi);
            // Gepeng saat menapak, memanjang saat di udara.
            final squash = y > 0 ? y * 0.017 : y * 0.0025;
            final blink = math.max(0.0, 1 - ((f - 0.62) * 3600 / 110).abs());
            return Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.translationValues(0, y + 5 * bob, 0)
                ..rotateZ(hopping ? 0 : -0.07 * bob)
                ..scaleByDouble(1 + squash, 1 - squash, 1, 1),
              child: CustomPaint(
                size: size,
                painter: TetesPainter(
                  hopping ? TetesMood.girang : widget.mood,
                  blink: blink,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
