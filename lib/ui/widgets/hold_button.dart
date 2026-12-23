// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Tombol yang baru bekerja setelah ditahan [holdFor], supaya salah sentuh
/// tidak mencatat uang. Isian berjalan dari kiri selama ditahan.
class HoldButton extends StatefulWidget {
  const HoldButton({
    super.key,
    required this.child,
    required this.onHeld,
    required this.semanticLabel,
    this.onShortTap,
    this.color,
    this.fillColor,
    this.border,
    this.radius = 22,
    this.minHeight = 48,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
  });

  static const Duration holdFor = Duration(milliseconds: 500);

  final Widget child;
  final Future<void> Function() onHeld;

  /// Dilepas sebelum waktunya: tempat memberi petunjuk.
  final VoidCallback? onShortTap;
  final String semanticLabel;
  final Color? color;
  final Color? fillColor;
  final BorderSide? border;
  final double radius;
  final double minHeight;
  final EdgeInsets padding;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton>
    with SingleTickerProviderStateMixin {
  // preserve: setelan "kurangi gerakan" tidak boleh memendekkan waktu tahan.
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: HoldButton.holdFor,
    reverseDuration: const Duration(milliseconds: 120),
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener((s) {
      if (s == AnimationStatus.completed) unawaited(_fire());
    });
  bool _busy = false;

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  Future<void> _fire() async {
    if (_busy) return;
    _busy = true;
    unawaited(HapticFeedback.mediumImpact());
    try {
      await widget.onHeld();
    } finally {
      _busy = false;
      if (mounted) unawaited(_hold.reverse());
    }
  }

  void _release({required bool hint}) {
    if (_busy || _hold.status == AnimationStatus.completed) return;
    final pressed = _hold.status == AnimationStatus.forward;
    unawaited(_hold.reverse());
    if (hint && pressed) widget.onShortTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: () => unawaited(_fire()),
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          if (!_busy) unawaited(_hold.forward(from: 0));
        },
        onTapUp: (_) => _release(hint: true),
        onTapCancel: () => _release(hint: false),
        child: Material(
          color: widget.color ?? scheme.primary,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(widget.radius),
            side: widget.border ?? BorderSide.none,
          ),
          child: Stack(
            // Lebar dari induk (chip) diteruskan supaya isinya di tengah.
            fit: StackFit.passthrough,
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _hold,
                  builder: (context, _) => FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: _hold.value,
                    child: ColoredBox(
                      color: widget.fillColor ?? Colors.black38,
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: widget.minHeight),
                child: Padding(
                  padding: widget.padding,
                  child: Center(
                      widthFactor: 1, heightFactor: 1, child: widget.child),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
