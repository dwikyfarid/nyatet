import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// Guyuran air ke dalam gelas: pancuran jatuh dari atas, permukaan (deretan
/// kolom pegas) cekung dan beriak, tetes memercik lalu jatuh kembali.
///
/// Koordinat = kotak gelas ([size]); y negatif berada di atas bibir gelas.
class PourSimulation extends ChangeNotifier {
  PourSimulation({
    required this.from,
    required this.to,
    required this.size,
    math.Random? random,
  }) : _random = random ?? math.Random();

  /// Tinggi air sebelum dan sesudah, 0..1.
  final double from;
  final double to;
  final Size size;
  final math.Random _random;

  /// Lama seluruh animasi (detik); pancuran berhenti di [_pourEnd].
  static const double life = 2.6;
  static const double _pourEnd = 1.05;
  static const double _maxStep = 0.008;

  static const int _columns = 25;

  /// Titik jatuh: sepertiga kiri, supaya riak berjalan ke kanan.
  static const double _pourX = 0.3;
  static const double _streamTop = -46;

  final List<double> _height = List.filled(_columns, 0);
  final List<double> _speed = List.filled(_columns, 0);
  final List<_Drop> _drops = [];
  double _time = 0;
  double _toEmit = 0;

  bool get done => _time >= life;
  int get dropCount => _drops.length;

  /// Tinggi air rata-rata saat ini, 0..1.
  double get level =>
      from + (to - from) * ((_time - 0.15) / 0.95).clamp(0.0, 1.0);

  double get _base => size.height * (1 - level);

  /// Riak mengecil sampai rata di setengah detik terakhir.
  double get _calm => ((life - _time) / 0.5).clamp(0.0, 1.0);

  int get _pourColumn => (_pourX * (_columns - 1)).round();

  /// Tinggi permukaan (y) di [x], 0 = tepi kiri, 1 = tepi kanan.
  double surfaceAt(double x) =>
      _base - _height[(x * (_columns - 1)).round()] * _calm;

  /// Majukan simulasi. Jeda panjang (aplikasi di latar) dibatasi supaya
  /// animasi tidak meloncat ke akhir.
  void advance(double seconds) {
    var left = math.min(0.05, seconds);
    while (left > 0) {
      final dt = math.min(_maxStep, left);
      left -= dt;
      _time += dt;
      _step(dt);
    }
    notifyListeners();
  }

  void _step(double dt) {
    final base = _base;
    final pouring = _time > 0.14 && _time < _pourEnd + 0.1;
    if (pouring) {
      final push = 330 + 300 * math.sin(_time * 19);
      for (var j = -2; j <= 2; j++) {
        _speed[_pourColumn + j] -= (3 - j.abs()) * push * dt;
      }
    }
    for (var i = 0; i < _columns; i++) {
      final left = _height[math.max(i - 1, 0)];
      final right = _height[math.min(i + 1, _columns - 1)];
      _speed[i] +=
          ((left + right - 2 * _height[i]) * 900 - _height[i] * 45) * dt;
    }
    final damp = math.exp(-(pouring ? 3.0 : 4.5) * dt);
    var mean = 0.0;
    for (var i = 0; i < _columns; i++) {
      _speed[i] *= damp;
      _height[i] = (_height[i] + _speed[i] * dt).clamp(-9.0, 9.0);
      mean += _height[i] / _columns;
    }
    // Volume tetap: riak tidak menaikkan air.
    for (var i = 0; i < _columns; i++) {
      _height[i] -= mean;
    }
    if (pouring) {
      for (_toEmit += dt * 42; _toEmit > 1; _toEmit--) {
        _drops.add(_Drop(
          x: size.width * _pourX + (_random.nextDouble() - 0.5) * 8,
          y: base - 2,
          vx: (_random.nextDouble() - 0.38) * 95,
          vy: -70 - _random.nextDouble() * 110,
          radius: 1.1 + _random.nextDouble() * 1.7,
        ));
      }
    }
    _drops.removeWhere((d) => _landed(d, base, dt));
  }

  /// Gerakkan satu tetes; true bila jatuh ke air (memicu riak kecil).
  bool _landed(_Drop d, double base, double dt) {
    d
      ..vy += 430 * dt
      ..x += d.vx * dt
      ..y += d.vy * dt;
    if (d.x < 2 || d.x > size.width - 2) {
      d
        ..vx *= -0.4
        ..x = d.x.clamp(2.0, size.width - 2);
    }
    final i = (d.x / size.width * (_columns - 1)).round();
    if (d.vy <= 0 || d.y <= base - _height[i]) return false;
    _speed[i] -= d.radius * 9;
    return true;
  }

  /// Garis permukaan dari dinding kiri ke kanan.
  Path get surfacePath {
    final path = Path()..moveTo(0, surfaceAt(0));
    for (var i = 1; i < _columns; i++) {
      final x = i / (_columns - 1);
      path.lineTo(x * size.width, surfaceAt(x));
    }
    return path;
  }

  /// Isi air sampai dasar gelas.
  Path get waterPath => surfacePath
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  double _fall(double t) => 60 * t + 2600 * t * t;

  /// Pancuran; kosong sebelum mulai dan setelah ekornya masuk ke air.
  Path get streamPath {
    final surface = surfaceAt(_pourX) + 2;
    final head = math.min(surface, _streamTop + _fall(_time));
    final tail =
        _time < _pourEnd ? _streamTop : _streamTop + _fall(_time - _pourEnd);
    if (tail >= surface - 1 || head <= tail) return Path();
    const steps = 22;
    final cx = size.width * _pourX;
    final left = <Offset>[];
    final right = <Offset>[];
    for (var i = 0; i <= steps; i++) {
      final f = i / steps;
      final y = tail + (head - tail) * f;
      final roundTail = math.sqrt(((y - tail) / 9).clamp(0.0, 1.0));
      final roundHead = head >= surface
          ? 1.0
          : math.sqrt(((head - y) / 6 + 0.05).clamp(0.0, 1.0));
      final half = (4.6 - 1.5 * f + 0.6 * math.sin(y * 0.22 - _time * 42)) *
          roundTail *
          roundHead;
      final sway = 0.8 * math.sin(y * 0.12 - _time * 26);
      left.add(Offset(cx + sway - half, y));
      right.add(Offset(cx + sway + half, y));
    }
    return Path()..addPolygon([...left, ...right.reversed], true);
  }

  Path get dropsPath {
    final path = Path();
    for (final d in _drops) {
      path.addOval(Rect.fromCircle(center: Offset(d.x, d.y), radius: d.radius));
    }
    return path;
  }
}

class _Drop {
  _Drop({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
  });

  double x;
  double y;
  double vx;
  double vy;
  final double radius;
}

/// Pancuran dan tetes, digambar di atas gelas (boleh keluar dari bibirnya).
class PourPainter extends CustomPainter {
  PourPainter(this.pour, {required this.stream, required this.drops})
      : super(repaint: pour);

  final PourSimulation pour;
  final Color stream;
  final Color drops;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawPath(pour.streamPath, Paint()..color = stream)
      ..drawPath(pour.dropsPath, Paint()..color = drops);
  }

  @override
  bool shouldRepaint(PourPainter old) =>
      old.pour != pour || old.stream != stream || old.drops != drops;
}
