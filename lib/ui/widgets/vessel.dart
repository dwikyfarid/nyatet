// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../data/database/app_database.dart';
import '../v2/svg_path.dart';
import '../v2/tetes_style.dart';
import 'water_pour.dart';

/// Warna satu wadah: air, isi kosong, dan garis luar.
class VesselTone {
  const VesselTone(this.fill, this.soft, this.dark);

  final Color fill;
  final Color soft;
  final Color dark;

  @override
  bool operator ==(Object other) =>
      other is VesselTone &&
      other.fill == fill &&
      other.soft == soft &&
      other.dark == dark;

  @override
  int get hashCode => Object.hash(fill, soft, dark);

  static const VesselTone biru =
      VesselTone(Color(0xFF7C97E6), Color(0xFFDFE7FF), Color(0xFF2C4A91));
  static const VesselTone krem =
      VesselTone(Color(0xFFF5B63C), Color(0xFFFFE9BD), Color(0xFF8A5A00));
  static const VesselTone hijau =
      VesselTone(Color(0xFF55B37C), Color(0xFFD6F1E0), Color(0xFF1F6B42));
  static const VesselTone toska =
      VesselTone(Color(0xFF35B0C4), Color(0xFFCDEFF4), Color(0xFF0F6574));
}

/// Wadah gelas: tiap jenis keperluan punya bentuk, warna, dan muka sendiri.
/// Kanvas 100x100; air mengisi [top]..[bottom].
enum Vessel {
  mangkuk(
      'M7 42 H93 C93 74 76 92 50 92 C24 92 7 74 7 42Z',
      'M36 30 q-6 -7 0 -14 M52 30 q-6 -7 0 -14 M68 30 q-6 -7 0 -14',
      46,
      92,
      Offset(50, 64),
      Color(0xFFF28A45),
      Color(0xFFFFE3D0),
      Color(0xFFA84A12)),
  keranjang(
      'M12 40 H88 L80 84 Q78 92 70 92 H30 Q22 92 20 84Z',
      'M28 38 Q30 10 50 10 Q70 10 72 38',
      42,
      92,
      Offset(50, 65),
      Color(0xFF55B37C),
      Color(0xFFD6F1E0),
      Color(0xFF1F6B42)),
  jeriken(
      'M20 28 H62 L84 46 V82 Q84 92 74 92 H20 Q10 92 10 82 V38 Q10 28 20 28Z',
      'M26 26 V14 H52 V26 M76 36 L90 24',
      30,
      92,
      Offset(46, 62),
      Color(0xFF35B0C4),
      Color(0xFFCDEFF4),
      Color(0xFF0F6574)),
  es(
      'M18 30 H82 L74 84 Q73 92 65 92 H35 Q27 92 26 84Z',
      'M14 28 H86 M54 26 L62 4 H74',
      32,
      92,
      Offset(50, 60),
      Color(0xFFF07FAE),
      Color(0xFFFFDDEA),
      Color(0xFFA32E63)),
  lampu(
      'M50 8 C74 8 88 25 88 44 C88 62 70 68 68 80 H32 C30 68 12 62 12 44 '
          'C12 25 26 8 50 8Z',
      'M36 87 H64 M43 95 H57',
      10,
      80,
      Offset(50, 45),
      Color(0xFFF2CF3F),
      Color(0xFFFFF5C9),
      Color(0xFF8A6A00)),
  rumah(
      'M50 10 L92 46 V82 Q92 92 82 92 H18 Q8 92 8 82 V46Z',
      'M76 28 V10',
      14,
      92,
      Offset(50, 62),
      Color(0xFF7C97E6),
      Color(0xFFDFE7FF),
      Color(0xFF2C4A91)),
  botol(
      'M24 34 H76 Q86 34 86 44 V82 Q86 92 76 92 H24 Q14 92 14 82 V44 '
          'Q14 34 24 34Z',
      'M30 26 H70 M30 18 H70 M30 18 V26 M70 18 V26',
      36,
      92,
      Offset(50, 64),
      Color(0xFFF0776E),
      Color(0xFFFFDEDB),
      Color(0xFF9C2A23)),
  tas(
      'M36 20 H64 Q86 20 86 44 V82 Q86 92 76 92 H24 Q14 92 14 82 V44 '
          'Q14 20 36 20Z',
      'M38 18 Q38 6 50 6 Q62 6 62 18 M10 58 V80 M90 58 V80',
      22,
      92,
      Offset(50, 58),
      Color(0xFFA184E0),
      Color(0xFFE9E0FF),
      Color(0xFF5B3AA6)),
  gelas('M20 16 H80 L73 84 Q72 92 64 92 H36 Q28 92 27 84Z', '', 18, 92,
      Offset(50, 58), Color(0xFFA9B3CC), Color(0xFFEEF0F6), Color(0xFF66708C)),
  kopi(
      'M18 30 H82 L74 84 Q73 92 65 92 H35 Q27 92 26 84Z',
      'M14 28 H86 M34 16 q-5 -6 0 -12 M52 16 q-5 -6 0 -12 M68 16 q-5 -6 0 -12',
      32,
      92,
      Offset(50, 60),
      Color(0xFFB98252),
      Color(0xFFF3E3D4),
      Color(0xFF6B4122)),
  koper(
      'M16 28 H84 Q94 28 94 38 V82 Q94 92 84 92 H16 Q6 92 6 82 V38 '
          'Q6 28 16 28Z',
      'M36 26 V12 H64 V26',
      30,
      92,
      Offset(50, 62),
      Color(0xFF35B0C4),
      Color(0xFFCDEFF4),
      Color(0xFF0F6574)),
  tameng(
      'M50 8 Q70 20 90 20 V50 Q88 80 50 94 Q12 80 10 50 V20 Q30 20 50 8Z',
      '',
      10,
      94,
      Offset(50, 50),
      Color(0xFFF0776E),
      Color(0xFFFFDEDB),
      Color(0xFF9C2A23)),
  lumbung(
      'M12 30 H88 V82 Q88 92 78 92 H22 Q12 92 12 82Z',
      'M12 28 L50 8 L88 28',
      32,
      92,
      Offset(50, 62),
      Color(0xFFF5B63C),
      Color(0xFFFFE9BD),
      Color(0xFF8A5A00));

  const Vessel(this._body, this._trim, this.top, this.bottom, this.face,
      this.fill, this.soft, this.dark);

  final String _body;
  final String _trim;
  final double top;
  final double bottom;
  final Offset face;

  /// Air, isi kosong, dan garis luar.
  final Color fill;
  final Color soft;
  final Color dark;

  VesselTone get tone => VesselTone(fill, soft, dark);

  Path get body => _paths[this]!.$1;
  Path get trim => _paths[this]!.$2;

  static final Map<Vessel, (Path, Path)> _paths = {
    for (final v in values) v: (svgPath(v._body), svgPath(v._trim)),
  };

  /// Permukaan air untuk isi [level] (0..1). Sedikit isi tetap terlihat.
  double surface(double level) => bottom - depth * level;

  /// Tinggi air saat penuh.
  double get depth => bottom - top - 4;

  static const List<(String, Vessel)> _byWord = [
    ('kopi', kopi),
    ('darurat', tameng),
    ('asuransi', tameng),
    ('makan', mangkuk),
    ('jajan', mangkuk),
    ('dapur', mangkuk),
    ('belanja', keranjang),
    ('sembako', keranjang),
    ('pasar', keranjang),
    ('transport', jeriken),
    ('bensin', jeriken),
    ('parkir', jeriken),
    ('motor', jeriken),
    ('mobil', jeriken),
    ('hiburan', es),
    ('nonton', es),
    ('hobi', es),
    ('sekolah', tas),
    ('pendidikan', tas),
    ('les', tas),
    ('sehat', botol),
    ('obat', botol),
    ('dokter', botol),
    ('cicilan', rumah),
    ('kontrak', rumah),
    ('sewa', rumah),
    ('kpr', rumah),
    ('rumah', rumah),
    ('listrik', lampu),
    ('internet', lampu),
    ('pulsa', lampu),
    ('tagihan', lampu),
    ('air', lampu),
    ('libur', koper),
    ('umroh', koper),
    ('haji', koper),
  ];

  /// Bentuk bawaan dari nama gelas. Kata pendek harus utuh ("air" bukan
  /// "cair").
  static Vessel forName(String name, {bool wish = false}) {
    final lower = name.toLowerCase();
    final words = lower.split(RegExp('[^a-z0-9]+'));
    for (final (key, vessel) in _byWord) {
      if (key.length <= 3 ? words.contains(key) : lower.contains(key)) {
        return vessel;
      }
    }
    return wish ? koper : gelas;
  }

  /// Wadah untuk satu transaksi: uang masuk ke lumbung (Belum dibagi),
  /// wishlist ke koper, selain itu gelas kategorinya.
  static Vessel forTxn(String type, String? category) => switch (type) {
        TransactionType.inFlow => lumbung,
        TransactionType.goalDeposit || TransactionType.goalWithdrawal => koper,
        _ => forName(category ?? ''),
      };
}

enum VesselFace {
  biasa('M-5 7 Q0 12.5 5 7'),
  senang('M-18 1 Q-13 -6 -8 1 M8 1 Q13 -6 18 1 M-6 6 Q0 15 6 6'),
  cemas('M-5 11 Q0 5 5 11 M-19 -8 L-11 -11 M19 -8 L11 -11'),
  tidur('M-18 0 Q-13 4 -8 0 M8 0 Q13 4 18 0 M-2.5 9 H2.5');

  const VesselFace(this._lines);
  final String _lines;

  static final Map<VesselFace, Path> _paths = {
    for (final f in values) f: svgPath(f._lines),
  };
  Path get lines => _paths[this]!;
  bool get openEyes => this == biasa || this == cemas;
}

/// Wadah berisi air dan mukanya. [pour] = sedang diguyur; ukurannya
/// `Size(100, vessel.depth)`.
class VesselPainter extends CustomPainter {
  VesselPainter({
    required this.vessel,
    required this.level,
    required this.face,
    this.pour,
    VesselTone? tone,
  })  : tone = tone ?? vessel.tone,
        super(repaint: pour);

  final Vessel vessel;
  final double level;
  final VesselFace face;
  final PourSimulation? pour;
  final VesselTone tone;

  @override
  void paint(Canvas canvas, Size size) {
    final v = vessel;
    canvas.scale(size.width / 100, size.height / 100);
    final outline = Paint()
      ..color = tone.dark
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(v.trim, outline..strokeWidth = 6)
      ..drawPath(v.body, Paint()..color = tone.soft)
      ..save()
      ..clipPath(v.body);
    final water = Paint()..color = tone.fill;
    if (pour case final pour?) {
      canvas
        ..translate(0, v.bottom - pour.size.height)
        ..drawPath(pour.waterPath, water);
    } else if (level > 0) {
      final y = v.surface(level);
      final wave = Path()..moveTo(0, y);
      for (var x = 0.0; x < 100; x += 50) {
        wave
          ..quadraticBezierTo(x + 12.5, y - 5, x + 25, y)
          ..quadraticBezierTo(x + 37.5, y + 5, x + 50, y);
      }
      canvas.drawPath(
          wave
            ..lineTo(100, 100)
            ..lineTo(0, 100)
            ..close(),
          water);
    }
    canvas
      ..restore()
      ..drawPath(v.body, outline..strokeWidth = 4.5)
      ..translate(v.face.dx, v.face.dy);
    if (face.openEyes) {
      for (final s in const [-1.0, 1.0]) {
        canvas
          ..drawOval(
              Rect.fromCenter(
                  center: Offset(13 * s, 0), width: 8.4, height: 10.4),
              Paint()..color = TetesStyle.ink)
          ..drawCircle(
              Offset(13 * s + 1.5, -2), 1.6, Paint()..color = Colors.white);
      }
    }
    canvas.drawPath(
        face.lines,
        outline
          ..color = TetesStyle.ink
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(VesselPainter o) =>
      o.vessel != vessel ||
      o.level != level ||
      o.tone != tone ||
      o.face != face ||
      o.pour != pour;
}

/// Wadah kecil sebagai ikon (daftar, pilihan gelas, filter).
class VesselIcon extends StatelessWidget {
  const VesselIcon(
    this.vessel, {
    super.key,
    this.size = 40,
    this.level = 0.5,
    this.face = VesselFace.biasa,
    this.tone,
  });

  final Vessel vessel;
  final double size;
  final double level;
  final VesselFace face;

  /// null = warna bawaan wadahnya.
  final VesselTone? tone;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: VesselPainter(
          vessel: vessel,
          level: level,
          face: face,
          tone: tone,
        ),
      );
}
