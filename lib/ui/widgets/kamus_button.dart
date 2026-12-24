// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../screens/kamus_screen.dart';
import 'tetes_controls.dart';

/// Tanda tanya di kepala layar: arti istilah dan angka di layar itu.
class KamusButton extends StatelessWidget {
  const KamusButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Kamus Tetes',
        color: Colors.white,
        onPressed: () => Navigator.of(context)
            .push(tetesRoute<void>(context, const KamusScreen())),
        icon: const Icon(Icons.help_outline_rounded),
      );
}
