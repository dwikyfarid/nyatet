// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';

/// Spec UI v2 §6.2: thumbnail nota di Detail transaksi; ketuk = layar penuh.
///
/// [source] = `receipt_url`: path lokal (sebelum sync) atau URL Drive (https).
/// Foto yang tidak ada lagi di perangkat tetap ditandai "Nota terlampir".
class ReceiptThumbnail extends StatelessWidget {
  const ReceiptThumbnail({super.key, required this.source, this.size = 72});

  final String source;
  final double size;

  bool get _isRemote =>
      source.startsWith('https://') || source.startsWith('http://');

  ImageProvider? _provider() {
    if (_isRemote) return NetworkImage(source);
    final file = File(source);
    return file.existsSync() ? FileImage(file) : null;
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider();
    final textStyle = Theme.of(context).textTheme.bodySmall;
    if (provider == null) {
      return Row(
        children: [
          const Icon(Icons.receipt_long, size: 18),
          const SizedBox(width: 6),
          Expanded(child: Text('Nota terlampir', style: textStyle)),
        ],
      );
    }
    return Semantics(
      button: true,
      label: 'Nota, ketuk untuk layar penuh',
      child: InkWell(
        key: const Key('receipt-thumbnail'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => ReceiptFullScreen(image: provider),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image(
                image: provider,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => SizedBox(
                  width: size,
                  height: size,
                  child: const Icon(Icons.broken_image_outlined),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text('Nota terlampir', style: textStyle)),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

/// Foto nota layar penuh, bisa di-zoom.
class ReceiptFullScreen extends StatelessWidget {
  const ReceiptFullScreen({super.key, required this.image});

  final ImageProvider image;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Nota'),
      ),
      body: InteractiveViewer(
        maxScale: 5,
        child: Center(child: Image(image: image, fit: BoxFit.contain)),
      ),
    );
  }
}
