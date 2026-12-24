// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../v2/svg_path.dart';
import '../v2/tetes_style.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';
import 'transactions_screen.dart' show openQuickAdd;

enum _Answer {
  masuk('Masuk', 'Ini uang masuk', Color(0xFFBDE8CC)),
  keluar('Keluar', 'Ini uang keluar', Color(0xFFFFCDB0)),
  pindah('Pindah dana', 'Ini pindah dana', Color(0xFFC6D4FF));

  const _Answer(this.label, this.correction, this.color);

  final String label;
  final String correction;
  final Color color;
}

/// Soal, wadahnya, jawaban, dan alasannya (definisi disetujui 24 Des 2026:
/// masuk = total bertambah, keluar = berkurang, pindah = tetap).
const List<(String, Vessel, _Answer, String)> _questions = [
  (
    'Gaji masuk ke BCA',
    Vessel.lumbung,
    _Answer.masuk,
    'Uangnya datang dari luar. Total bertambah.'
  ),
  (
    'Isi GoPay dari BCA',
    Vessel.gopay,
    _Answer.pindah,
    'Dari kantongmu ke kantongmu. Total tetap.'
  ),
  (
    'Bayar listrik',
    Vessel.lampu,
    _Answer.keluar,
    'Uangnya pergi ke PLN. Total berkurang.'
  ),
  (
    'Tarik tunai di ATM',
    Vessel.bca,
    _Answer.pindah,
    'Dari bank ke tangan. Masih uangmu.'
  ),
  (
    'Dapat cashback',
    Vessel.ovo,
    _Answer.masuk,
    'Hore, ada tambahan dari luar.'
  ),
  (
    'Ibu transfer ke Bapak',
    Vessel.hati,
    _Answer.pindah,
    'Satu keluarga, jadi total tetap.'
  ),
  (
    'Kirim uang ke teman',
    Vessel.dana,
    _Answer.keluar,
    'Uangnya sudah bukan milikmu.'
  ),
  (
    'Kena biaya admin',
    Vessel.mandiri,
    _Answer.keluar,
    'Kecil, tapi tetap berkurang.'
  ),
];

/// Tebak-tebakan: delapan kejadian, masuk, keluar, atau pindah dana?
class TebakScreen extends StatefulWidget {
  const TebakScreen({super.key});

  @override
  State<TebakScreen> createState() => _TebakScreenState();
}

class _TebakScreenState extends State<TebakScreen> {
  int _index = 0;
  _Answer? _picked;
  final List<bool> _results = [];

  void _pick(_Answer a) => setState(() {
        _picked = a;
        _results.add(a == _questions[_index].$3);
      });

  void _next() => setState(() {
        _index++;
        _picked = null;
      });

  void _again() => setState(() {
        _index = 0;
        _picked = null;
        _results.clear();
      });

  @override
  Widget build(BuildContext context) {
    final sky = SkyColors.of(context);
    final done = _index >= _questions.length;
    return TetesPage(
      body: ColoredBox(
        color: sky.sky,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 20, 6),
              child: Row(
                children: [
                  const BackButton(color: Colors.white),
                  Expanded(child: SkyHeader.heading('Tebak-tebakan')),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  key: ValueKey(_index),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        child: done ? _score(context) : _question(sky),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _question(SkyColors sky) {
    final (text, vessel, answer, reason) = _questions[_index];
    final picked = _picked;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Drops(_results, sky: sky),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(40),
              ),
              child: Column(
                children: [
                  ExcludeSemantics(
                    child: VesselIcon(vessel, size: 128, level: 0.6),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TetesStyle.title(26, color: TetesStyle.ink),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
        if (picked == null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              const Center(child: Tetes(mood: TetesMood.senang, width: 84)),
              for (final a in _Answer.values)
                FilledButton(
                  key: Key('tebak-${a.name}'),
                  style: FilledButton.styleFrom(
                    backgroundColor: a.color,
                    minimumSize: const Size.fromHeight(60),
                    textStyle: TetesStyle.title(20),
                  ),
                  onPressed: () => _pick(a),
                  child: Text(a.label),
                ),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Tetes(
                  mood: picked == answer ? TetesMood.girang : TetesMood.cemas,
                  width: 116,
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Column(
                  children: [
                    Text(
                      picked == answer ? 'Betul!' : answer.correction,
                      textAlign: TextAlign.center,
                      style: TetesStyle.title(28, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reason,
                      textAlign: TextAlign.center,
                      style: TetesStyle.body(16, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                key: const Key('tebak-lanjut'),
                onPressed: _next,
                child: const Text('Lanjut'),
              ),
            ],
          ),
      ],
    );
  }

  Widget _score(BuildContext context) {
    final right = _results.where((r) => r).length;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Column(
          children: [
            Tetes(
              mood: right > 3 ? TetesMood.girang : TetesMood.senang,
              width: 184,
            ),
            const SizedBox(height: 20),
            Text(
              '$right dari ${_questions.length}',
              style: TetesStyle.title(42, color: Colors.white),
            ),
            Text(
              right > 6
                  ? 'Jago banget!'
                  : right > 3
                      ? 'Sudah lumayan!'
                      : 'Coba sekali lagi, yuk',
              textAlign: TextAlign.center,
              style: TetesStyle.body(17, color: Colors.white),
            ),
            const SizedBox(height: 24),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              key: const Key('tebak-catat'),
              onPressed: () => openQuickAdd(context),
              child: const Text('Catat beneran'),
            ),
            const SizedBox(height: 6),
            TextButton(
              key: const Key('tebak-lagi'),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: _again,
              child: const Text('Main lagi'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Satu tetes per soal: emas = betul, gelap = keliru, pudar = belum.
class _Drops extends StatelessWidget {
  const _Drops(this.results, {required this.sky});

  final List<bool> results;
  final SkyColors sky;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${results.where((r) => r).length} betul dari '
            '${results.length} jawaban',
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            for (var i = 0; i < _questions.length; i++)
              CustomPaint(
                size: const Size(20, 25),
                painter: _DropPainter(i < results.length
                    ? (results[i] ? TetesStyle.gold : sky.deep)
                    : Color.lerp(sky.sky, Colors.white, 0.4)!),
              ),
          ],
        ),
      );
}

class _DropPainter extends CustomPainter {
  const _DropPainter(this.color);

  final Color color;

  static final Path _drop =
      svgPath('M8 0 C8 0 0 9 0 13 C0 18 3 20 8 20 C13 20 16 18 16 13 '
          'C16 9 8 0 8 0Z');

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 16, size.height / 20);
    canvas.drawPath(_drop, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DropPainter o) => o.color != color;
}
