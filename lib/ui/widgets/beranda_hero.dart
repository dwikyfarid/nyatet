// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/daily_allowance.dart';
import '../../home_shell.dart';
import '../providers.dart';
import '../screens/settings_screen.dart';
import '../v2/svg_path.dart';
import '../v2/tetes_style.dart';
import '../v2/water_icons.dart';
import 'tetes.dart';
import 'wallet_widgets.dart';

/// Tinggi baris logo, streak, dompet, dan Pengaturan.
const double _barHeight = 60;

/// Kepala Beranda: langit, balon ucapan Tetes, jatah hari ini, dan air yang
/// turun saat jatah terpakai.
class BerandaHero extends StatelessWidget {
  const BerandaHero({
    super.key,
    this.bubble,
    this.underBubble,
    this.tetes,
    this.main,
    this.footer,
    this.water = 0.5,
  });

  /// Isi balon ucapan; null = tanpa balon.
  final Widget? bubble;

  /// Baris kecil di bawah balon (sisa draf).
  final Widget? underBubble;

  /// Maskot; null = kepala pendek tanpa laut.
  final Widget? tetes;

  /// Angka utama di kiri Tetes.
  final Widget? main;

  /// Baris di atas air gelap.
  final Widget? footer;

  /// Isi laut 0..1.
  final double water;

  static const double _tetesWidth = 124;

  @override
  Widget build(BuildContext context) {
    final sky = SkyColors.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final full = tetes != null;
    final sea = full ? 24 + 56 * scale + 44 * water.clamp(0.0, 1.0) : 26.0;
    return ColoredBox(
      color: sky.sky,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Stack(
          children: [
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: sea),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 900),
                curve: Curves.easeOutBack,
                builder: (context, h, tetes) => Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: h + 14,
                      child: _Sea(sky.back, up: true),
                    ),
                    if (tetes != null)
                      Positioned(right: 18, bottom: h - 30, child: tetes),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: h,
                      child: _Sea(sky.deep, up: false),
                    ),
                  ],
                ),
                child: tetes,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Bar(),
                if (bubble case final bubble?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                    child: _Bubble(tail: full, child: bubble),
                  ),
                if (underBubble case final line?)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: line,
                  )
                else if (full)
                  const SizedBox(height: 20),
                if (full) ...[
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 20,
                      end: _tetesWidth + 24,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 66),
                      child: main,
                    ),
                  ),
                  const SizedBox(height: 88),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 16, 12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: footer,
                    ),
                  ),
                ] else
                  SizedBox(height: bubble == null ? 24 : 42),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Sea extends StatelessWidget {
  const _Sea(this.color, {required this.up});

  final Color color;
  final bool up;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(
          size: Size.infinite,
          painter: _SeaPainter(color, up: up),
        ),
      );
}

class _SeaPainter extends CustomPainter {
  const _SeaPainter(this.color, {required this.up});

  final Color color;

  /// Ombak pertama naik atau turun, supaya dua lapis tidak sejajar.
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    const half = 97.5, mid = 12.0;
    final path = Path()..moveTo(0, mid);
    var crest = up;
    for (var x = 0.0; x < size.width; x += half) {
      path.quadraticBezierTo(x + half / 2, crest ? 0 : mid * 2, x + half, mid);
      crest = !crest;
    }
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPath(
        path
          ..lineTo(size.width + half, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_SeaPainter o) => o.color != color || o.up != up;
}

/// Balon ucapan putih dengan ekor ke arah Tetes.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.child, required this.tail});

  final Widget child;
  final bool tail;

  static final Path _tail =
      svgPath('M0 0 H24 C22 9 20 14 13 18 C13 10 8 4 0 0Z');

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.none,
        children: [
          if (tail)
            Positioned(
              right: 74,
              bottom: -15,
              child: CustomPaint(
                size: const Size(26, 18),
                painter: _PathPainter(_tail, Colors.white),
              ),
            ),
          Container(
            constraints: const BoxConstraints(minHeight: 78),
            padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 12, 8),
            alignment: AlignmentDirectional.centerStart,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
            ),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: TetesStyle.ink),
              child: child,
            ),
          ),
        ],
      );
}

class _PathPainter extends CustomPainter {
  const _PathPainter(this.path, this.color);

  final Path path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawPath(path, Paint()..color = color);

  @override
  bool shouldRepaint(_PathPainter o) => o.path != path || o.color != color;
}

/// Ucapan Tetes tanpa draf.
class BubbleText extends StatelessWidget {
  const BubbleText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: TetesStyle.title(19));
}

class _Bar extends ConsumerWidget {
  const _Bar();

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconTheme.merge(
        data: const IconThemeData(color: Colors.white),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _barHeight),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 16, end: 6),
            child: Row(
              children: [
                const Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: NyatetLogo(onSky: true),
                  ),
                ),
                const _StreakButton(),
                const SizedBox(width: 4),
                const WalletSwitch(),
                IconButton(
                  tooltip: 'Pengaturan',
                  color: Colors.white,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.tune_rounded),
                ),
                // D-47: tidak dirender (dan tidak ter-compile) di build rilis.
                if (ref.watch(devToolsEnabledProvider)) const DevMenu(),
              ],
            ),
          ),
        ),
      );
}

final Path _dropShape =
    svgPath('M8 0 C8 0 0 9 0 13 C0 21 16 21 16 13 C16 9 8 0 8 0Z');

class _StreakDrop extends StatelessWidget {
  const _StreakDrop(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: const Size(16, 20),
        painter: _PathPainter(_dropShape, color),
      );
}

/// Hari mencatat berturut-turut; tetesnya emas begitu hari ini mencatat.
class _StreakButton extends ConsumerWidget {
  const _StreakButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(recordHistoryProvider).value;
    if (history == null) return const SizedBox.shrink();
    final recorded = [for (final t in history) t.createdAt];
    final now = ref.watch(nowProvider)();
    final streak = recordStreak(recorded, now);
    return Semantics(
      button: true,
      label: '${streak.days} hari mencatat berturut-turut'
          '${streak.today ? '' : ', hari ini belum'}',
      excludeSemantics: true,
      child: InkWell(
        key: const Key('streak'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (_) => _StreakSheet(recorded: recorded, now: now),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _StreakDrop(streak.today
                  ? TetesStyle.gold
                  : Colors.white.withValues(alpha: 0.55)),
              const SizedBox(width: 5),
              Text('${streak.days}', style: TetesStyle.title(18)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asal angka streak: tujuh hari terakhir, mana yang mencatat.
class _StreakSheet extends StatelessWidget {
  const _StreakSheet({required this.recorded, required this.now});

  final List<DateTime> recorded;
  final DateTime now;

  static const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  @override
  Widget build(BuildContext context) {
    final streak = recordStreak(recorded, now);
    final sky = SkyColors.of(context);
    final days = {for (final d in recorded) DateUtils.dateOnly(d.toLocal())};
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${streak.days} hari berturut-turut',
                style: TetesStyle.title(24)),
            const SizedBox(height: 16),
            Row(
              children: [
                for (var i = 6; i >= 0; i--)
                  Expanded(
                    child: Builder(builder: (context) {
                      final day = DateTime(now.year, now.month, now.day - i);
                      final done = days.contains(day);
                      final name = _days[day.weekday - 1];
                      return Semantics(
                        label: '${i == 0 ? 'Hari ini' : name}, '
                            '${done ? 'mencatat' : 'tidak mencatat'}',
                        excludeSemantics: true,
                        child: Column(
                          children: [
                            _StreakDrop(
                                done ? TetesStyle.gold : TetesStyle.line),
                            const SizedBox(height: 6),
                            Text(
                              name,
                              maxLines: 1,
                              style: TetesStyle.body(13,
                                  color: i == 0 ? sky.deep : TetesStyle.grey,
                                  heavy: i == 0),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tetes di Beranda: melompat tiap ada catatan baru di dompet yang sama.
class HomeTetes extends ConsumerWidget {
  const HomeTetes({super.key, required this.mood});

  final TetesMood mood;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(recordHistoryProvider);
    return Tetes(
      mood: mood,
      width: BerandaHero._tetesWidth,
      // Sedang ganti dompet: jumlahnya milik dompet lain, bukan catatan baru.
      cheer: history.isReloading ? null : history.value?.length,
      awake: ref.watch(homeTabProvider) == 0,
    );
  }
}
