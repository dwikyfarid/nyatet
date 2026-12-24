// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../domain/period_report.dart';
import '../format.dart';
import '../widgets/pocket_glass.dart' show glassAmount;
import 'period_labels.dart';
import 'tetes_style.dart';

/// Batang uang keluar per bagian periode. Ketuk = pilih, ketuk lagi = turun
/// satu level.
class KeluarBars extends StatelessWidget {
  const KeluarBars({
    super.key,
    required this.view,
    required this.buckets,
    required this.selected,
    required this.onTap,
  });

  final PeriodView view;
  final List<PeriodBucket> buckets;
  final int? selected;
  final ValueChanged<int> onTap;

  static const double _height = 128;

  String _label(PeriodBucket b) {
    if (view != PeriodView.month) return b.label;
    final last = b.end.subtract(const Duration(hours: 12)).day;
    return last == b.start.day ? '$last' : '${b.start.day}–$last';
  }

  @override
  Widget build(BuildContext context) {
    final sky = SkyColors.of(context);
    final max = buckets.fold(0.0, (a, b) => b.terpakai > a ? b.terpakai : a);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (i, b) in buckets.indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == selected,
              label: '${bucketPeriodLabel(view, b)}, keluar '
                  '${formatRupiah(b.terpakai)}',
              excludeSemantics: true,
              onTap: () => onTap(i),
              child: GestureDetector(
                key: Key('chart-col-$i'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Setahun = 12 batang: angkanya cukup di yang terpilih.
                      SizedBox(
                        height: 24,
                        child: b.terpakai == 0 || view == PeriodView.year
                            ? null
                            : FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  glassAmount(b.terpakai),
                                  style: TetesStyle.title(14),
                                ),
                              ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 350),
                        curve: Curves.easeOutBack,
                        height:
                            max == 0 ? 4 : 4 + (_height - 4) * b.terpakai / max,
                        constraints: const BoxConstraints(maxWidth: 54),
                        decoration: BoxDecoration(
                          color: i == selected
                              ? sky.deep
                              : Color.lerp(sky.back, Colors.white, 0.4),
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(buckets.length > 7 ? 8 : 16),
                            bottom: const Radius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 24,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _label(b),
                            style: TetesStyle.body(
                              13,
                              heavy: true,
                              color: i == selected
                                  ? TetesStyle.ink
                                  : TetesStyle.grey,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
