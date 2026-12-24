// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../format.dart';
import '../v2/tetes_style.dart';
import 'tetes_controls.dart';

/// Ketik satu nominal; null = batal.
Future<double?> askAmount(
  BuildContext context, {
  required String title,
  required double initial,
}) {
  final theme = Theme.of(context);
  return showDialog<double>(
    context: context,
    builder: (_) => Theme(
      data: theme,
      child: _AmountDialog(title: title, initial: initial),
    ),
  );
}

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.title, required this.initial});

  final String title;
  final double initial;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final _text = TextEditingController(
    text: widget.initial <= 0
        ? ''
        : formatRupiah(widget.initial).replaceFirst('Rp ', ''),
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() => Navigator.of(context).pop(parseRupiah(_text.text));

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title, style: TetesStyle.title(21)),
        content: TextField(
          key: const Key('nominal-ketik'),
          controller: _text,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [RupiahInputFormatter()],
          style: TetesStyle.title(20),
          decoration: tetesInput('0').copyWith(
            prefixText: 'Rp ',
            prefixStyle: TetesStyle.title(20, color: TetesStyle.ink),
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
          onSubmitted: (_) => _done(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(onPressed: _done, child: const Text('Pakai')),
        ],
      );
}
