// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'balance_chart.dart';
import 'tokens.dart';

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
      style: BalanceChartPainter.smallStyle.copyWith(fontFamily: fontFamily),
    ),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  return tp.width + 4;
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
            // TalkBack memakai Semantics per kolom, bukan node ketuk gabungan.
            excludeFromSemantics: true,
            onTapUp: (d) {
              final i = layout.columnAt(d.localPosition);
              if (i != null && widget.bars[i].selectable) widget.onColumnTap(i);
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
                      button: widget.bars[i].selectable,
                      selected: widget.selected == i,
                      label: widget.bars[i].semanticLabel,
                      value: widget.bars[i].semanticValue,
                      onTap: widget.bars[i].selectable
                          ? () => widget.onColumnTap(i)
                          : null,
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
