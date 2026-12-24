// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../v2/tetes_style.dart';

/// Tombol hapus satu angka.
const String kBackspace = '⌫';

class NumberKeypad extends StatelessWidget {
  const NumberKeypad({super.key, required this.onKey});

  final ValueChanged<String> onKey;

  @override
  Widget build(BuildContext context) {
    // HP pendek: tombol sedikit lebih rendah, tetap ≥48dp.
    final height = MediaQuery.sizeOf(context).height < 700 ? 48.0 : 54.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['000', '0', kBackspace],
        ])
          Row(
            spacing: 8,
            children: [
              for (final k in row)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: k == kBackspace ? 'Hapus angka' : k,
                    excludeSemantics: true,
                    onTap: () => onKey(k),
                    child: Material(
                      key: Key('angka-$k'),
                      color: const Color(0xFFF1F3FB),
                      borderRadius: BorderRadius.circular(20),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onKey(k),
                        child: SizedBox(
                          height: height,
                          child: Center(
                            child: k == kBackspace
                                ? const Icon(Icons.backspace_outlined)
                                : Text(k, style: TetesStyle.title(24)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
