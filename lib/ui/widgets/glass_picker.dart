// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../v2/tetes_style.dart';
import 'pocket_glass.dart' show glassAmount;
import 'vessel.dart';

/// Pilihan bentuk, dompet atau bank, dan warna gelas. Dompet dan bank
/// memakai warnanya sendiri.
class GlassPicker extends StatelessWidget {
  const GlassPicker({
    super.key,
    required this.look,
    required this.onChanged,
    this.margin = 20,
  });

  final GlassLook look;
  final ValueChanged<GlassLook> onChanged;

  /// Jarak tepi; barisnya menggulir sampai ke tepi layar.
  final double margin;

  static const Map<Vessel, String> _names = {
    Vessel.mangkuk: 'Mangkuk',
    Vessel.keranjang: 'Keranjang',
    Vessel.jeriken: 'Jeriken',
    Vessel.es: 'Es',
    Vessel.lampu: 'Lampu',
    Vessel.rumah: 'Rumah',
    Vessel.botol: 'Botol',
    Vessel.tas: 'Tas',
    Vessel.gelas: 'Gelas',
    Vessel.koper: 'Koper',
    Vessel.tameng: 'Tameng',
    Vessel.kucing: 'Kucing',
    Vessel.hati: 'Hati',
  };

  @override
  Widget build(BuildContext context) {
    final branded = look.vessel.tag != null;

    Widget strip(double height, List<Widget> children) => SizedBox(
          height: height,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: margin),
            child: Row(children: children),
          ),
        );

    Widget heading(String text) => Padding(
          padding: EdgeInsets.fromLTRB(margin, 16, margin, 6),
          child: Text(text, style: TetesStyle.title(17)),
        );

    Widget shape(Vessel v) => _Choice(
          key: Key('bentuk-${v.name}'),
          label: v.tag ?? _names[v]!,
          selected: look.vessel == v,
          onTap: () => onChanged(
            // Warna pilihan dibawa ke bentuk lain; dompet dan bank tidak.
            v.tag != null || branded || look.tone == look.vessel.tone
                ? GlassLook.of(v)
                : GlassLook(v, look.tone),
          ),
          child: VesselIcon(
            v,
            size: 48,
            level: 0.6,
            tone: v.tag != null || branded || look.tone == look.vessel.tone
                ? null
                : look.tone,
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('Bentuk'),
        strip(70, [for (final v in GlassLook.shapes) shape(v)]),
        heading('Dompet dan bank'),
        strip(70, [for (final v in GlassLook.wallets) shape(v)]),
        if (!branded) ...[
          heading('Warna'),
          strip(48, [
            for (final e in GlassLook.tones.entries)
              _Color(
                name: e.key,
                tone: e.value,
                selected: look.tone == e.value,
                onTap: () => onChanged(GlassLook(look.vessel, e.value)),
              ),
          ]),
        ],
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: 'Bentuk $label',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: selected ? const Color(0xFFE3E9FB) : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: selected
                ? BorderSide(color: SkyColors.of(context).deep, width: 3)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox.square(
              dimension: 70,
              child: Center(child: child),
            ),
          ),
        ),
      );
}

class _Color extends StatelessWidget {
  const _Color({
    required this.name,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final VesselTone tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: 'Warna $name',
        excludeSemantics: true,
        onTap: onTap,
        child: InkResponse(
          key: Key('warna-$name'),
          onTap: onTap,
          radius: 24,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tone.fill,
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: TetesStyle.ink, width: 4)
                      : null,
                ),
                child: selected
                    ? const Icon(Icons.check_rounded,
                        size: 20, color: TetesStyle.ink)
                    : null,
              ),
            ),
          ),
        ),
      );
}

/// Nominal ringkas yang tetap membedakan langkah 50 rb: 1,05 jt, 450 rb.
String limitAmount(double v) {
  if (v < 1000000) return glassAmount(v);
  final text = (v / 1000000).toStringAsFixed(2);
  return '${text.replaceFirst(RegExp(r'\.?0+$'), '').replaceFirst('.', ',')} jt';
}

/// Nominal dengan tombol kurang dan tambah; ketuk nominalnya untuk mengetik.
class AmountStepper extends StatelessWidget {
  const AmountStepper({
    super.key,
    required this.name,
    required this.text,
    required this.color,
    required this.onMinus,
    required this.onPlus,
    required this.onType,
  });

  /// Nama gelas untuk pembaca layar.
  final String name;
  final String text;
  final Color color;

  /// null = sudah nol.
  final VoidCallback? onMinus;
  final VoidCallback onPlus;
  final VoidCallback onType;

  static const double step = 50000;

  /// Kelipatan [step] berikutnya di atas atau di bawah [v].
  static double next(double v, {required bool up}) => up
      ? ((v / step).floor() + 1) * step
      : ((v / step).ceil() - 1).clamp(0, double.infinity) * step;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String tip, VoidCallback? onTap) => IconButton(
          tooltip: '$tip $name',
          onPressed: onTap,
          style: IconButton.styleFrom(
            backgroundColor: color,
            disabledBackgroundColor: TetesStyle.line,
            foregroundColor: TetesStyle.ink,
            fixedSize: const Size.square(44),
          ),
          icon: Icon(icon, size: 22),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(Icons.remove_rounded, 'Kurangi', onMinus),
        Semantics(
          button: true,
          label: 'Jatah $name $text',
          excludeSemantics: true,
          onTap: onType,
          child: InkWell(
            onTap: onType,
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 66,
              height: 48,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(text, style: TetesStyle.title(18)),
                ),
              ),
            ),
          ),
        ),
        button(Icons.add_rounded, 'Tambah', onPlus),
      ],
    );
  }
}
