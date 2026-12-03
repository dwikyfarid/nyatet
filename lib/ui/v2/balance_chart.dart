// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/period_report.dart';
import '../format.dart';
import 'tokens.dart';

/// Satu kolom chart Dashboard (SPEC v2 §9): bayangan masuk ke atas,
/// bayangan keluar (terpakai + disisihkan, D-67 butir 4) ke bawah, dan bar
/// balance di tengah.
@immutable
class ChartBar {
  const ChartBar({
    required this.label,
    required this.masuk,
    required this.keluar,
    required this.isFuture,
    this.semanticLabel = '',
    this.semanticValue = '',
  });

  /// Dari bucket U8a — angka tidak dihitung ulang di UI.
  factory ChartBar.fromBucket(PeriodBucket b, PeriodView view) {
    final row = chartLabelRow(view, b);
    return ChartBar(
      label: b.label,
      masuk: b.masuk,
      keluar: b.terpakai + b.disisihkan,
      isFuture: b.isFuture,
      semanticLabel: '${b.label}, ${row.period}',
      semanticValue: b.isFuture ? 'belum terjadi' : row.values,
    );
  }

  /// Label sumbu X (`Mg4`, `Sen`, `N`).
  final String label;
  final double masuk;
  final double keluar;
  final bool isFuture;

  /// Dibacakan TalkBack: nama kolom + periode, dan nilai baris angka.
  final String semanticLabel;
  final String semanticValue;

  double get balance => masuk - keluar;

  @override
  bool operator ==(Object other) =>
      other is ChartBar &&
      other.label == label &&
      other.masuk == masuk &&
      other.keluar == keluar &&
      other.isFuture == isFuture;

  @override
  int get hashCode => Object.hash(label, masuk, keluar, isFuture);
}

/// Baris angka di bawah chart: `22–28 Nov  ▲ 5.900.000 · ▼ 2.550.000 ·
/// +3.350.000`; balance negatif `▼ −900.000` (merah di layar).
({String period, String values, String balance, bool negative, String text})
    chartLabelRow(PeriodView view, PeriodBucket b) {
  final period = bucketPeriodLabel(view, b);
  final keluar = b.terpakai + b.disisihkan;
  final bal = b.balance;
  final negative = bal < 0;
  final balance = negative
      ? '▼ −${plainNumber(bal.abs())}'
      : bal == 0
          ? '0'
          : '+${plainNumber(bal)}';
  final head = '▲ ${plainNumber(b.masuk)} · ▼ ${plainNumber(keluar)} · ';
  return (
    period: period,
    values: '$head$balance',
    balance: balance,
    negative: negative,
    text: '$period  $head$balance',
  );
}

/// `5.900.000` — rupiah lengkap tanpa `Rp` (baris angka chart).
String plainNumber(double v) => formatRupiah(v.abs()).replaceFirst('Rp ', '');

const _bulan = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const _hari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

/// Nama periode satu bucket: Tahun `Nov 2026`, Bulan `22–28 Nov`,
/// Minggu `Sab, 28 Nov`.
String bucketPeriodLabel(PeriodView view, PeriodBucket b) {
  final s = b.start;
  final last = DateTime(b.end.year, b.end.month, b.end.day - 1);
  switch (view) {
    case PeriodView.year:
      return '${_bulan[s.month - 1]} ${s.year}';
    case PeriodView.month:
      if (last.day == s.day) return '${s.day} ${_bulan[s.month - 1]}';
      return '${s.day}–${last.day} ${_bulan[s.month - 1]}';
    case PeriodView.week:
    case PeriodView.day:
      return '${_hari[s.weekday - 1]}, ${s.day} ${_bulan[s.month - 1]}';
  }
}

/// Nominal ringkas chart: `5,9 jt`, `3,35 jt`, `900 rb`, `0`, dengan `−`
/// untuk negatif dan `+` bila [signed].
String chartCompact(double v, {bool signed = false}) {
  final abs = v.abs();
  final sign = v < 0 ? '−' : (signed && v > 0 ? '+' : '');
  String trim(double x) {
    var t = x.toStringAsFixed(2);
    t = t.replaceFirst(RegExp(r'\.?0+$'), '');
    return t.replaceAll('.', ',');
  }

  if (abs >= 1000000) return '$sign${trim(abs / 1000000)} jt';
  if (abs >= 1000) return '$sign${(abs / 1000).round()} rb';
  return '$sign${abs.round()}';
}

/// Nilai yang digambar satu frame: kolom, pilihan, dan progres animasi.
/// [leftGutter] diukur sekali oleh widget dan dipakai bersama painter serta
/// hit-test supaya keduanya membaca geometri yang sama.
@immutable
class BalanceChartScene {
  const BalanceChartScene({
    required this.bars,
    required this.selected,
    required this.leftGutter,
    this.textScaler = TextScaler.noScaling,
    required this.negativeColor,
    required this.primary,
    required this.labelColor,
    this.fontFamily,
  });

  /// Font tema (painter tidak mewarisi DefaultTextStyle).
  final String? fontFamily;

  final List<ChartBar> bars;
  final int? selected;
  final double leftGutter;
  final TextScaler textScaler;
  final Color negativeColor;
  final Color primary;
  final Color labelColor;

  /// Maks simetris atas & bawah (§9: skala atas = bawah).
  double get maxAbs {
    var m = 0.0;
    for (final b in bars) {
      m = math.max(m, math.max(b.masuk, b.keluar));
    }
    return m;
  }

  @override
  bool operator ==(Object other) =>
      other is BalanceChartScene &&
      other.selected == selected &&
      other.leftGutter == leftGutter &&
      other.textScaler == textScaler &&
      other.negativeColor == negativeColor &&
      other.primary == primary &&
      other.labelColor == labelColor &&
      other.fontFamily == fontFamily &&
      _listEq(other.bars, bars);

  @override
  int get hashCode =>
      Object.hash(selected, leftGutter, textScaler, Object.hashAll(bars));
}

bool _listEq(List<ChartBar> a, List<ChartBar> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Geometri chart — satu sumber untuk painter dan hit-test.
class BalanceChartLayout {
  BalanceChartLayout({
    required this.size,
    required this.count,
    required this.leftGutter,
    this.topPad = 26,
    this.bottomPad = 22,
  });

  final Size size;
  final int count;
  final double leftGutter;

  /// Ruang gelembung nilai di atas dan label sumbu X di bawah.
  final double topPad;
  final double bottomPad;

  double get plotLeft => leftGutter;
  double get plotRight => size.width;
  double get plotTop => topPad + 6;
  double get plotBottom => size.height - bottomPad - 4;
  double get zeroY => (plotTop + plotBottom) / 2;
  double get halfHeight => (plotBottom - plotTop) / 2;
  double get columnWidth =>
      count == 0 ? 0 : (plotRight - plotLeft) / count.toDouble();

  /// Kolom penuh: lebar kolom × tinggi chart (area ketuk, D-70 butir 4).
  Rect column(int i) => Rect.fromLTWH(
        plotLeft + i * columnWidth,
        0,
        columnWidth,
        size.height,
      );

  /// Indeks kolom di [p], atau null di luar area kolom.
  int? columnAt(Offset p) {
    if (count == 0) return null;
    if (p.dy < 0 || p.dy > size.height) return null;
    if (p.dx < plotLeft || p.dx >= plotRight) return null;
    final i = ((p.dx - plotLeft) / columnWidth).floor();
    return i.clamp(0, count - 1);
  }

  /// Lebar bayangan; bar balance = 42% bayangan (§9.1).
  double get shadowWidth => math.min(columnWidth * 0.62, 30);
  double get balanceWidth => shadowWidth * 0.42;
}

/// Painter murni: semua isi dari [scene], animasi lewat [progress].
class BalanceChartPainter extends CustomPainter {
  BalanceChartPainter(this.scene, this.progress) : super(repaint: progress);

  final BalanceChartScene scene;
  final Animation<double> progress;

  static const _smallStyle = TextStyle(fontSize: 10);

  @override
  void paint(Canvas canvas, Size size) {
    final l = BalanceChartLayout(
      size: size,
      count: scene.bars.length,
      leftGutter: scene.leftGutter,
    );
    final max = scene.maxAbs;
    final k = progress.value;
    final unit = max <= 0 ? 0.0 : (l.halfHeight - 1) / max;
    final sel = scene.selected;

    // Latar kolom terpilih (pill primary 7%).
    if (sel != null && sel >= 0 && sel < scene.bars.length) {
      final c = l.column(sel);
      final pill = Rect.fromLTRB(
        c.center.dx - l.shadowWidth / 2 - 4,
        l.plotTop - 4,
        c.center.dx + l.shadowWidth / 2 + 4,
        l.plotBottom + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pill, const Radius.circular(8)),
        Paint()..color = scene.primary.withValues(alpha: 0.07),
      );
    }

    // Grid ±maks putus-putus + label kiri.
    final gridPaint = Paint()
      ..color = ChartTokens.grid
      ..strokeWidth = 0.6;
    for (final y in [l.plotTop, l.plotBottom]) {
      _dashed(canvas, Offset(l.plotLeft, y), l.plotRight, gridPaint);
    }
    _text(canvas, chartCompact(max), Offset(l.plotLeft - 4, l.plotTop),
        alignRight: true);
    _text(canvas, '0', Offset(l.plotLeft - 4, l.zeroY), alignRight: true);
    _text(canvas, max == 0 ? '0' : chartCompact(-max),
        Offset(l.plotLeft - 4, l.plotBottom),
        alignRight: true);

    for (var i = 0; i < scene.bars.length; i++) {
      final b = scene.bars[i];
      final cx = l.column(i).center.dx;
      final dim = sel != null && sel != i ? 0.5 : 1.0;
      if (!b.isFuture && unit > 0) {
        _shadow(canvas, cx, l, b.masuk * unit * k, up: true, dim: dim);
        _shadow(canvas, cx, l, b.keluar * unit * k, up: false, dim: dim);
        _balance(canvas, cx, l, b.balance * unit * k, dim: dim);
      }
      _text(
        canvas,
        b.label,
        Offset(cx, size.height - l.bottomPad / 2),
        bold: sel == i,
        color: sel == i ? scene.primary : scene.labelColor,
      );
    }

    // Garis nol paling atas.
    canvas.drawLine(
      Offset(l.plotLeft, l.zeroY),
      Offset(l.plotRight, l.zeroY),
      Paint()
        ..color = scene.labelColor
        ..strokeWidth = 0.8,
    );

    // Gelembung nilai balance di atas kolom terpilih.
    if (sel != null && sel >= 0 && sel < scene.bars.length) {
      final b = scene.bars[sel];
      if (!b.isFuture) _bubble(canvas, size, l.column(sel).center.dx, b);
    }
  }

  void _shadow(
    Canvas canvas,
    double cx,
    BalanceChartLayout l,
    double h, {
    required bool up,
    required double dim,
  }) {
    if (h <= 0.5) return;
    final w = l.shadowWidth;
    final base = up ? l.zeroY - 1 : l.zeroY + 1;
    final tip = up ? base - h : base + h;
    final rect = Rect.fromLTRB(
        cx - w / 2, math.min(base, tip), cx + w / 2, math.max(base, tip));
    final color = up ? ChartTokens.inShadow : ChartTokens.outShadow;
    final far = up ? 0.42 : 0.40;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: up ? Alignment.bottomCenter : Alignment.topCenter,
        end: up ? Alignment.topCenter : Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.10 * dim),
          color.withValues(alpha: far * dim),
        ],
      ).createShader(rect);
    const r = Radius.circular(4);
    canvas.drawRRect(
      up
          ? RRect.fromRectAndCorners(rect, topLeft: r, topRight: r)
          : RRect.fromRectAndCorners(rect, bottomLeft: r, bottomRight: r),
      paint,
    );
  }

  void _balance(
    Canvas canvas,
    double cx,
    BalanceChartLayout l,
    double h, {
    required double dim,
  }) {
    if (h.abs() <= 0.5) return;
    final w = l.balanceWidth;
    final up = h > 0;
    final rect = Rect.fromLTRB(
      cx - w / 2,
      up ? l.zeroY - h : l.zeroY,
      cx + w / 2,
      up ? l.zeroY : l.zeroY - h,
    );
    const r = Radius.circular(3);
    final rr = up
        ? RRect.fromRectAndCorners(rect, topLeft: r, topRight: r)
        : RRect.fromRectAndCorners(rect, bottomLeft: r, bottomRight: r);
    // Cincin putih 1.5px supaya terbaca di atas bayangan.
    canvas.drawRRect(
      rr.inflate(1.5),
      Paint()..color = ChartTokens.ring.withValues(alpha: dim),
    );
    final color = up ? ChartTokens.balance : scene.negativeColor;
    canvas.drawRRect(rr, Paint()..color = color.withValues(alpha: dim));
  }

  void _bubble(Canvas canvas, Size size, double cx, ChartBar b) {
    final negative = b.balance < 0;
    final text = negative
        ? '▼ ${chartCompact(b.balance)}'
        : chartCompact(b.balance, signed: true);
    final tp = _layout(text, bold: true, color: ChartTokens.ring, fontSize: 11);
    final w = tp.width + 14;
    final h = tp.height + 6;
    var left = cx - w / 2;
    left = left.clamp(0.0, math.max(0.0, size.width - w));
    final rect = Rect.fromLTWH(left, 2, w, h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(h / 2)),
      Paint()..color = negative ? scene.negativeColor : ChartTokens.balance,
    );
    tp.paint(canvas, Offset(rect.left + 7, rect.top + 3));
  }

  TextPainter _layout(String text,
      {bool bold = false, Color? color, double fontSize = 10}) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: _smallStyle.copyWith(
          fontFamily: scene.fontFamily,
          fontSize: fontSize,
          color: color ?? scene.labelColor,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scene.textScaler,
      maxLines: 1,
    )..layout();
  }

  void _text(
    Canvas canvas,
    String text,
    Offset anchor, {
    bool alignRight = false,
    bool bold = false,
    Color? color,
  }) {
    final tp = _layout(text, bold: bold, color: color);
    final dx = alignRight ? anchor.dx - tp.width : anchor.dx - tp.width / 2;
    tp.paint(canvas, Offset(dx, anchor.dy - tp.height / 2));
  }

  void _dashed(Canvas canvas, Offset from, double toX, Paint paint) {
    var x = from.dx;
    while (x < toX) {
      final end = math.min(x + 3, toX);
      canvas.drawLine(Offset(x, from.dy), Offset(end, from.dy), paint);
      x += 5;
    }
  }

  @override
  bool shouldRepaint(BalanceChartPainter old) =>
      old.scene != scene || old.progress != progress;
}

/// Lebar label grid kiri terlebar (`−16,1 jt`) pada skala teks berjalan.
double measureChartGutter(
  List<ChartBar> bars,
  TextScaler scaler, {
  String? fontFamily,
}) {
  var max = 0.0;
  for (final b in bars) {
    max = math.max(max, math.max(b.masuk, b.keluar));
  }
  final tp = TextPainter(
    text: TextSpan(
      text: max == 0 ? '0' : chartCompact(-max),
      style: BalanceChartPainter._smallStyle.copyWith(fontFamily: fontFamily),
    ),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  return tp.width + 8;
}

/// Chart balance Dashboard. Ketuk kolom (seluruh lebar × tinggi) memanggil
/// [onColumnTap]; layar yang memutuskan pilih vs turun level. Tiap kolom
/// punya `Semantics` agar bisa dipilih TalkBack.
class BalanceChart extends StatefulWidget {
  const BalanceChart({
    super.key,
    required this.bars,
    required this.selected,
    required this.onColumnTap,
    required this.periodKey,
    this.height = 200,
  });

  final List<ChartBar> bars;
  final int? selected;
  final ValueChanged<int> onColumnTap;

  /// Berubah saat periode berganti → bar tumbuh ulang dari garis nol.
  final Object periodKey;
  final double height;

  @override
  State<BalanceChart> createState() => _BalanceChartState();
}

class _BalanceChartState extends State<BalanceChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );
  late final Animation<double> _curve =
      CurvedAnimation(parent: _controller, curve: Curves.easeOut);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_controller.isAnimating && _controller.value == 0) _grow();
  }

  @override
  void didUpdateWidget(BalanceChart old) {
    super.didUpdateWidget(old);
    if (old.periodKey != widget.periodKey) _grow();
  }

  void _grow() {
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final family = DefaultTextStyle.of(context).style.fontFamily;
    final gutter = measureChartGutter(widget.bars, scaler, fontFamily: family);
    final scene = BalanceChartScene(
      bars: widget.bars,
      selected: widget.selected,
      leftGutter: gutter,
      textScaler: scaler,
      negativeColor: t.redText,
      primary: t.primary,
      labelColor: t.label,
      fontFamily: family,
    );
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, box) {
          final layout = BalanceChartLayout(
            size: Size(box.maxWidth, widget.height),
            count: widget.bars.length,
            leftGutter: gutter,
          );
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              final i = layout.columnAt(d.localPosition);
              if (i != null && !widget.bars[i].isFuture) widget.onColumnTap(i);
            },
            child: Stack(
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: CustomPaint(
                      painter: BalanceChartPainter(scene, _curve),
                    ),
                  ),
                ),
                for (var i = 0; i < widget.bars.length; i++)
                  Positioned.fromRect(
                    rect: layout.column(i),
                    child: Semantics(
                      key: Key('chart-col-$i'),
                      container: true,
                      button: !widget.bars[i].isFuture,
                      selected: widget.selected == i,
                      label: widget.bars[i].semanticLabel,
                      value: widget.bars[i].semanticValue,
                      onTap: widget.bars[i].isFuture
                          ? null
                          : () => widget.onColumnTap(i),
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
