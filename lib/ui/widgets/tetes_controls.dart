// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../format.dart';
import '../v2/tetes_style.dart';
import 'pocket_glass.dart' show glassAmount;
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
    this.mascot = true,
    this.onBack,
  });

  /// Judul Fredoka putih untuk [title].
  static Widget heading(String text) => Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TetesStyle.title(24, color: Colors.white),
      );

  final Widget title;
  final List<Widget> actions;
  final Widget child;
  final TetesMood mood;
  final bool awake;

  /// false = tanpa Tetes, isi kepala selebar layar.
  final bool mascot;

  /// Pengganti tombol kembali bawaan (langkah di dalam satu layar).
  final VoidCallback? onBack;

  static const double _tetesWidth = 104;

  @override
  Widget build(BuildContext context) {
    final back = onBack != null || (ModalRoute.of(context)?.canPop ?? false);
    return ColoredBox(
      color: SkyColors.of(context).sky,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Stack(
          children: [
            if (mascot)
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
                    padding: EdgeInsetsDirectional.only(
                        start: back ? 4 : 20, end: 8),
                    child: Row(
                      children: [
                        if (back)
                          BackButton(color: Colors.white, onPressed: onBack),
                        Expanded(child: title),
                        ...actions,
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: mascot
                      ? const EdgeInsetsDirectional.fromSTEB(
                          20, 0, _tetesWidth + 24, 34)
                      : const EdgeInsets.fromLTRB(16, 0, 16, 34),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: mascot ? 112 : 0),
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
    this.onSky = false,
  });

  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;

  /// Kunci tiap pilihan: `prefix-label`.
  final String? keyPrefix;

  /// Di atas kepala langit: dasar gelap, pilihan putih.
  final bool onSky;

  static const double height = 52;

  @override
  Widget build(BuildContext context) {
    final deep = SkyColors.of(context).deep;
    final active = onSky ? Colors.white : deep;
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: onSky ? deep : kTetesSoft,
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
                      color:
                          item == value ? active : active.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TetesStyle.body(
                        14,
                        heavy: true,
                        color: (item == value) != onSky
                            ? Colors.white
                            : onSky
                                ? deep
                                : TetesStyle.ink,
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
  final GlassLook? vessel;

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
                    VesselIcon.look(v, size: 30),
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

/// Isian dengan namanya di atas.
class TetesField extends StatelessWidget {
  const TetesField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, style: TetesStyle.body(15, heavy: true)),
            const SizedBox(height: 6),
            child,
          ],
        ),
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

/// Satu angka di kotak lembut (Masuk, Keluar, Ditimba). Ketuk = asalnya.
class TetesStat extends StatelessWidget {
  const TetesStat({
    super.key,
    required this.label,
    required this.amount,
    required this.color,
    required this.onTap,
    this.semanticAmount,
  });

  final String label;
  final String amount;
  final Color color;
  final VoidCallback onTap;
  final String? semanticAmount;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$label ${semanticAmount ?? amount}',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TetesStyle.body(14)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(amount, style: TetesStyle.title(19)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Nama, batang, dan nominal dalam satu baris.
class TetesBarRow extends StatelessWidget {
  const TetesBarRow({
    super.key,
    required this.label,
    required this.amount,
    required this.share,
    required this.onTap,
    this.vessel,
    VesselTone? tone,
  }) : _tone = tone;

  final String label;
  final double amount;

  /// 0..1 dibanding baris terbesar.
  final double share;

  /// Warna batang; null = warna [vessel].
  final VesselTone? _tone;
  final VoidCallback onTap;
  final GlassLook? vessel;

  VesselTone get tone => _tone ?? vessel?.tone ?? VesselTone.biru;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$label ${formatRupiah(amount)}',
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(
              children: [
                if (vessel case final v?) ...[
                  VesselIcon.look(v, size: 36),
                  const SizedBox(width: 10),
                ],
                SizedBox(
                  // Ikut huruf besar supaya nama tidak patah di tengah kata.
                  width: MediaQuery.textScalerOf(context).scale(84),
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TetesStyle.body(15, heavy: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: LinearProgressIndicator(
                      value: share.clamp(0.0, 1.0),
                      minHeight: 18,
                      backgroundColor: tone.soft,
                      color: tone.fill,
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
                SizedBox(
                  width: 68,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child:
                        Text(glassAmount(amount), style: TetesStyle.title(16)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Judul kecil dengan pilihan berbentuk pil di bawahnya (panel filter).
class TetesChoices extends StatelessWidget {
  const TetesChoices(this.title, this.chips, {super.key});

  final String title;
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) => chips.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TetesStyle.title(17)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: chips),
            ],
          ),
        );
}

/// Satu baris pengaturan atau isian: nama di kiri, nilainya di kanan.
class TetesRow extends StatelessWidget {
  const TetesRow({
    super.key,
    required this.label,
    this.value,
    this.leading,
    this.trailing,
    this.valueColor,
    this.labelColor,
    this.strong = false,
    this.onTap,
  });

  final String label;
  final String? value;
  final Widget? leading;

  /// Pengganti tanda panah di ujung kanan.
  final Widget? trailing;
  final Color? valueColor;
  final Color? labelColor;

  /// true = nilainya yang utama (isi nota), bukan namanya.
  final bool strong;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final end =
        trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right));
    return Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border:
                Border(bottom: BorderSide(color: TetesStyle.line, width: 2)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TetesStyle.body(
                    strong ? 14 : 16,
                    heavy: !strong,
                    color: labelColor ??
                        (strong ? TetesStyle.grey : TetesStyle.ink),
                  ),
                ),
              ),
              if (leading case final icon?) ...[
                icon,
                const SizedBox(width: 8),
              ],
              if (value case final text?)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.5,
                  ),
                  child: Text(
                    text,
                    textAlign: TextAlign.end,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: strong
                        ? TetesStyle.title(17,
                            color: valueColor ?? TetesStyle.ink)
                        : TetesStyle.body(14,
                            color: valueColor ?? TetesStyle.grey),
                  ),
                ),
              if (end != null) ...[const SizedBox(width: 6), end],
            ],
          ),
        ),
      ),
    );
  }
}

/// Layar kosong, memuat, atau gagal: Tetes besar dan satu kalimat.
class TetesMessage extends StatelessWidget {
  const TetesMessage({
    super.key,
    required this.title,
    this.text,
    this.mood = TetesMood.senang,
    this.actions = const [],
  });

  final String title;
  final String? text;
  final TetesMood mood;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Tetes(mood: mood)),
              const SizedBox(height: 18),
              Text(title,
                  textAlign: TextAlign.center, style: TetesStyle.title(24)),
              if (text case final more?) ...[
                const SizedBox(height: 4),
                Text(
                  more,
                  textAlign: TextAlign.center,
                  style: TetesStyle.body(15, color: TetesStyle.grey),
                ),
              ],
              if (actions.isNotEmpty) const SizedBox(height: 20),
              for (final a in actions) ...[a, const SizedBox(height: 6)],
            ],
          ),
        ),
      );
}
