// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../v2/tetes_style.dart';
import 'tetes.dart';
import 'vessel.dart';

/// Latar tombol dan isian yang tidak aktif.
const Color kTetesSoft = Color(0xFFEDF0FA);

/// Rute yang membawa tema pemanggil, supaya palet dompet Pribadi ikut.
Route<T> tetesRoute<T>(BuildContext context, Widget child) {
  final theme = Theme.of(context);
  return MaterialPageRoute<T>(
    builder: (_) => Theme(data: theme, child: child),
  );
}

/// Kerangka layar bergaya Tetes: [top] mewarnai area status bar.
class TetesPage extends StatelessWidget {
  const TetesPage({super.key, required this.body, this.top, this.bottom});

  final Widget body;

  /// Warna di balik status bar; null = langit.
  final Color? top;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => TetesTheme(
        child: Builder(
          builder: (context) {
            final color = top ?? SkyColors.of(context).sky;
            final style =
                ThemeData.estimateBrightnessForColor(color) == Brightness.dark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: style.copyWith(statusBarColor: Colors.transparent),
              child: Scaffold(
                bottomNavigationBar: bottom,
                body: Column(
                  children: [
                    ColoredBox(
                      color: color,
                      child: SizedBox(
                        width: double.infinity,
                        height: MediaQuery.paddingOf(context).top,
                      ),
                    ),
                    Expanded(
                      child: MediaQuery.removePadding(
                        context: context,
                        removeTop: true,
                        child: body,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
}

/// Kepala layar berwarna langit dengan Tetes mengintip dari balik ombak.
class SkyHeader extends StatelessWidget {
  const SkyHeader({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.mood = TetesMood.senang,
    this.awake = true,
  });

  final Widget title;
  final List<Widget> actions;
  final Widget child;
  final TetesMood mood;
  final bool awake;

  static const double _tetesWidth = 104;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: SkyColors.of(context).sky,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Stack(
            children: [
              Positioned(
                right: 20,
                bottom: -6,
                child: Tetes(mood: mood, width: _tetesWidth, awake: awake),
              ),
              const Positioned(
                left: 0,
                right: 0,
                bottom: -1,
                height: 22,
                child: WaveEdge(),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 60),
                    child: Padding(
                      padding:
                          const EdgeInsetsDirectional.only(start: 20, end: 8),
                      child: Row(
                        children: [Expanded(child: title), ...actions],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                        20, 0, _tetesWidth + 24, 34),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 112),
                      child: child,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

/// Tepi bawah berombak, warnanya menyambung ke isi layar.
class WaveEdge extends StatelessWidget {
  const WaveEdge({super.key, this.color = Colors.white});

  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(size: Size.infinite, painter: _WavePainter(color)),
      );
}

class _WavePainter extends CustomPainter {
  const _WavePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / 4;
    final path = Path()..moveTo(0, 11);
    for (var i = 0; i < 4; i++) {
      path.quadraticBezierTo(
          step * (i + 0.5), i.isEven ? -3 : 23, step * (i + 1), 11);
    }
    canvas.drawPath(
      path
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_WavePainter o) => o.color != color;
}

/// Pilihan berjajar dalam satu pil (Keluar | Masuk | Pindah).
class TetesSegments<T> extends StatelessWidget {
  const TetesSegments({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.keyPrefix,
  });

  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;

  /// Kunci tiap pilihan: `prefix-label`.
  final String? keyPrefix;

  static const double height = 52;

  @override
  Widget build(BuildContext context) {
    final deep = SkyColors.of(context).deep;
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: kTetesSoft,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: Row(
        children: [
          for (final (item, label) in items)
            Expanded(
              child: Semantics(
                button: true,
                selected: item == value,
                child: GestureDetector(
                  key: keyPrefix == null ? null : Key('$keyPrefix-$label'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(item),
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: item == value ? deep : deep.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TetesStyle.body(
                        14,
                        heavy: true,
                        color: item == value ? Colors.white : TetesStyle.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Satu pilihan berbentuk pil, boleh bergambar gelas.
class TetesChip extends StatelessWidget {
  const TetesChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.vessel,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Vessel? vessel;

  @override
  Widget build(BuildContext context) {
    final v = vessel;
    final fill = !selected
        ? kTetesSoft
        : v == null
            ? SkyColors.of(context).deep
            : v.soft;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: fill,
        shape: StadiumBorder(
          side: selected && v != null
              ? BorderSide(color: v.dark, width: 3)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                  start: v == null ? 16 : 9, end: v == null ? 16 : 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (v != null) ...[
                    VesselIcon(v, size: 30),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: TetesStyle.body(
                        14,
                        heavy: true,
                        color: selected && v == null
                            ? Colors.white
                            : TetesStyle.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Isian teks berbentuk pil tanpa garis.
InputDecoration tetesInput(String hint) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(24),
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: TetesStyle.body(16, color: TetesStyle.grey),
    filled: true,
    fillColor: const Color(0xFFF1F3FB),
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: const BorderSide(color: TetesStyle.gold, width: 3),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
  );
}

/// Tombol pil lebar penuh dengan warna bebas (Hapus, Reset).
ButtonStyle tetesPill(Color background, Color foreground) =>
    FilledButton.styleFrom(
      backgroundColor: background,
      foregroundColor: foreground,
      disabledBackgroundColor: kTetesSoft,
      minimumSize: const Size(48, 56),
      shape: const StadiumBorder(),
      textStyle: TetesStyle.title(18),
    );
