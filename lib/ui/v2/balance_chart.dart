// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/period_report.dart';
import 'chart_labels.dart';
import 'tokens.dart';

export 'balance_chart_widget.dart';
export 'chart_labels.dart';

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
      semanticValue:
          b.isFuture && b.txCount == 0 ? 'belum terjadi' : row.values,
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

  /// Kolom masa depan kosong tidak bisa dipilih; yang berisi transaksi
  /// bertanggal masa depan tetap bisa (angkanya ikut total periode).
  bool get selectable => !isFuture || masuk != 0 || keluar != 0;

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

  static const smallStyle = TextStyle(fontSize: 10);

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
      // Masa depan diredupkan (penanda tampilan saja, angka tetap digambar).
      final dim =
          (sel != null && sel != i ? 0.5 : 1.0) * (b.isFuture ? 0.5 : 1);
      if (unit > 0) {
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
      if (b.selectable) _bubble(canvas, size, l.column(sel).center.dx, b);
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
        style: smallStyle.copyWith(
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
