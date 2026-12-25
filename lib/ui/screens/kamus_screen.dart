// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/pocket/pocket_id.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';
import 'cockpit_screen.dart';
import 'draft_queue_screen.dart';
import 'pocket_detail_screen.dart';
import 'split_screen.dart';
import 'tebak_screen.dart';

const Color kMasukSoft = Color(0xFFD6F1E0);
const Color kKeluarSoft = Color(0xFFFFE3D0);
const Color kPindahSoft = Color(0xFFDFE7FF);

/// Yang dilakukan tombol istilah setelah lembarnya tertutup.
typedef _Go = FutureOr<void> Function(BuildContext context, WidgetRef ref);

/// Kembali ke menu utama, tab [tab], di dompet Keluarga atau Pribadi.
void _home(BuildContext context, WidgetRef ref, int tab, {bool? private}) {
  if (private != null) ref.read(privateWalletProvider.notifier).state = private;
  ref.read(homeTabProvider.notifier).state = tab;
  Navigator.of(context).popUntil((r) => r.isFirst);
}

/// Daftar transaksi berisi satu jenis saja.
void _transactions(BuildContext context, WidgetRef ref, String type) {
  ref.read(txTuangTabProvider.notifier).state = false;
  openTransactionsWithFilter(ref, type: type);
  Navigator.of(context).popUntil((r) => r.isFirst);
}

class _Term {
  const _Term(this.name, this.vessels, this.tone, this.meaning, this.example,
      this.button, this.go,
      {this.member});

  final String name;

  /// Wadah dan isinya; kosong = Tetes.
  final List<(Vessel, double)> vessels;
  final VesselTone tone;
  final String meaning;
  final String example;
  final String button;
  final _Go go;

  /// Pengganti tombol untuk anggota yang tidak boleh membuka [go]; null =
  /// semua orang boleh.
  final (String, _Go)? member;
}

void _beranda(BuildContext context, WidgetRef ref) => _home(context, ref, 0);
void _wishlist(BuildContext context, WidgetRef ref) => _home(context, ref, 3);
const (String, _Go) _toBeranda = ('Buka Beranda', _beranda);

Future<void> _firstGlass(BuildContext context, WidgetRef ref) async {
  final entries = ref.read(pocketEntriesProvider).value ?? const [];
  for (final e in entries) {
    if (e.id is CategoryPocket) {
      await Navigator.of(context).push(tetesRoute<void>(
          context, PocketDetailScreen(id: e.id, name: e.name)));
      return;
    }
  }
  _beranda(context, ref);
}

final List<_Term> _terms = [
  _Term(
    'Total kas',
    const [(Vessel.rumah, 0.7)],
    VesselTone.biru,
    'Uang siap pakai: isi semua gelas ditambah Belum dibagi.',
    'Tabungan impian tidak ikut dihitung.',
    'Lihat hitungannya',
    showTotalKas,
    member: _toBeranda,
  ),
  _Term(
    'Belum dibagi',
    const [(Vessel.lumbung, 0.6)],
    VesselTone.krem,
    'Uang yang belum masuk gelas mana pun.',
    'Habis gajian, uangnya mampir di sini dulu.',
    'Bagi sekarang',
    openSplit,
    member: _toBeranda,
  ),
  const _Term(
    'Gelas',
    [(Vessel.mangkuk, 0.6)],
    VesselTone(Color(0xFFF28A45), Color(0xFFFFE3D0), Color(0xFFA84A12)),
    'Tempat uang untuk satu keperluan.',
    'Gelas Makan hanya untuk makan.',
    'Lihat satu gelas',
    _firstGlass,
    member: _toBeranda,
  ),
  _Term(
    'Jatah gelas',
    const [(Vessel.jeriken, 1)],
    VesselTone.toska,
    'Isi paling banyak untuk satu gelas dalam sebulan.',
    'Makan Rp 500.000 per bulan.',
    'Atur gelas',
    (context, ref) => openAturGelas(context),
    member: _toBeranda,
  ),
  _Term(
    'Tuang',
    const [(Vessel.lumbung, 0.4), (Vessel.keranjang, 0.8)],
    VesselTone.hijau,
    'Mengisi gelas dari Belum dibagi.',
    'Total uangmu tetap, jadi ini pindah dana.',
    'Coba tuang',
    openSplit,
    member: _toBeranda,
  ),
  const _Term(
    'Jatah hari ini',
    [],
    VesselTone.krem,
    'Uang yang aman dipakai hari ini.',
    'Isi gelas harian dibagi sisa hari, lalu dikurangi belanja hari ini.',
    'Lihat jatahku',
    _beranda,
  ),
  _Term(
    'Draf',
    const [(Vessel.gopay, 0.5)],
    VesselTone.toska,
    'Transaksi dari notifikasi yang belum kamu simpan.',
    'Tahan tombolnya, langsung tercatat.',
    'Lihat draf',
    (context, ref) => Navigator.of(context)
        .push(tetesRoute<void>(context, const DraftQueueScreen())),
  ),
  const _Term(
    'Impian',
    [(Vessel.koper, 0.8)],
    VesselTone.toska,
    'Sesuatu yang kamu tabung sampai penuh.',
    'Liburan, umroh, dana sekolah.',
    'Buka Wishlist',
    _wishlist,
  ),
  const _Term(
    'Timba',
    [(Vessel.tas, 0.7)],
    VesselTone(Color(0xFFA184E0), Color(0xFFE9E0FF), Color(0xFF5B3AA6)),
    'Menabung sedikit ke satu impian.',
    'Diambil dari Belum dibagi.',
    'Pilih impian',
    _wishlist,
  ),
  _Term(
    'Uang saku',
    const [(Vessel.kopi, 0.6)],
    const VesselTone(Color(0xFFA9B3CC), Color(0xFFEEF0F6), Color(0xFF66708C)),
    'Uang keluarga yang jadi uang pribadimu.',
    'Keluar dari Keluarga, masuk ke Pribadi.',
    'Buka Pribadi',
    (context, ref) => _home(context, ref, 0, private: true),
  ),
];

/// Kamus Tetes: masuk, keluar, dan pindah dengan contoh yang bergerak, lalu
/// istilah lain. Tiap istilah punya tombol ke layar yang dimaksud.
class KamusScreen extends ConsumerWidget {
  const KamusScreen({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, _Term term) async {
    final allowed = term.member == null || _allowed(ref, term);
    final go = await showModalBottomSheet<_Go>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: term.tone.soft,
      builder: (_) => _TermSheet(
        term,
        button: allowed ? term.button : term.member!.$1,
        go: allowed ? term.go : term.member!.$2,
      ),
    );
    if (go != null && context.mounted) await go(context, ref);
  }

  /// Membaca isi gelas cukup boleh melihat; mengubahnya harus pengatur.
  bool _allowed(WidgetRef ref, _Term term) =>
      ref.read(term.name == 'Total kas' || term.name == 'Gelas'
          ? allocationVisibleProvider
          : canManagePocketsProvider);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Dipanaskan supaya tombol "Lihat satu gelas" langsung tahu gelasnya.
    ref.watch(pocketEntriesProvider);
    final deep = SkyColors.of(context).deep;
    // Draf hanya datang dari pembaca notifikasi.
    final capture = ref.watch(autoCaptureAvailableProvider);
    final terms = [
      for (final t in _terms)
        if (capture || t.name != 'Draf') t,
    ];
    return TetesPage(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          SkyHeader(
            title: SkyHeader.heading('Kamus Tetes'),
            mood: TetesMood.girang,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Kenalan sama\nuangmu, yuk',
                style: TetesStyle.title(24, color: Colors.white),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _MoneyDemo(),
                const SizedBox(height: 14),
                Material(
                  color: deep,
                  borderRadius: BorderRadius.circular(30),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const Key('kamus-tebak'),
                    onTap: () => Navigator.of(context)
                        .push(tetesRoute<void>(context, const TebakScreen())),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      child: Row(
                        children: [
                          const Tetes(mood: TetesMood.senang, width: 56),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text('Main tebak-tebakan',
                                style:
                                    TetesStyle.title(20, color: Colors.white)),
                          ),
                          const Icon(Icons.chevron_right, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Istilah lain', style: TetesStyle.title(20)),
                const SizedBox(height: 10),
                for (var i = 0; i < terms.length; i += 2)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 10,
                        children: [
                          for (final t in terms.skip(i).take(2))
                            Expanded(
                              child: _TermTile(t,
                                  onTap: () => _open(context, ref, t)),
                            ),
                          if (i + 1 == terms.length) const Spacer(),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Gambar satu istilah: satu atau dua wadah, atau Tetes.
class _TermArt extends StatelessWidget {
  const _TermArt(this.term, {required this.size});

  final _Term term;
  final double size;

  @override
  Widget build(BuildContext context) {
    final items = term.vessels;
    if (items.isEmpty) {
      return Tetes(mood: TetesMood.senang, width: size * 0.86);
    }
    final each = items.length == 1 ? size : size * 0.7;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, (vessel, level)) in items.indexed) ...[
            if (i > 0)
              Icon(Icons.arrow_forward_rounded,
                  size: size * 0.28, color: TetesStyle.ink),
            VesselIcon(vessel,
                size: each, level: level, face: VesselFace.senang),
          ],
        ],
      ),
    );
  }
}

class _TermTile extends StatelessWidget {
  const _TermTile(this.term, {required this.onTap});

  final _Term term;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: term.tone.soft,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('kamus-${term.name}'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
              child: Column(
                children: [
                  SizedBox(
                    height: 74,
                    child: Center(child: _TermArt(term, size: 66)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    term.name,
                    textAlign: TextAlign.center,
                    style: TetesStyle.title(17, color: TetesStyle.ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _TermSheet extends StatelessWidget {
  const _TermSheet(this.term, {required this.button, required this.go});

  final _Term term;
  final String button;
  final _Go go;

  @override
  Widget build(BuildContext context) => TetesTheme(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 136,
                  child: Center(child: _TermArt(term, size: 120)),
                ),
                const SizedBox(height: 10),
                Text(
                  term.name,
                  textAlign: TextAlign.center,
                  style: TetesStyle.title(28, color: TetesStyle.ink),
                ),
                const SizedBox(height: 6),
                Text(
                  term.meaning,
                  textAlign: TextAlign.center,
                  style: TetesStyle.body(17, color: TetesStyle.ink),
                ),
                const SizedBox(height: 8),
                Text(
                  term.example,
                  textAlign: TextAlign.center,
                  style: TetesStyle.body(14, color: TetesStyle.ink),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  key: const Key('kamus-buka'),
                  onPressed: () => Navigator.of(context).pop(go),
                  child: Text(button, textAlign: TextAlign.center),
                ),
              ],
            ),
          ),
        ),
      );
}

enum _Move {
  masuk('Masuk', kMasukSoft, 'Totalmu bertambah',
      'Gaji, kiriman orang lain, cashback', 1200000, 300000),
  keluar('Keluar', kKeluarSoft, 'Totalmu berkurang',
      'Belanja, tagihan, kirim ke orang lain, biaya admin', 400000, 300000),
  pindah(
      'Pindah',
      kPindahSoft,
      'Totalmu tetap',
      'BCA ke GoPay sendiri, tarik tunai, transfer suami istri, tuang ke gelas',
      400000,
      600000);

  const _Move(
      this.label, this.color, this.title, this.examples, this.bca, this.gopay);

  final String label;
  final Color color;
  final String title;
  final String examples;

  /// Isi kedua gelas sesudahnya; sebelumnya [_before].
  final double bca;
  final double gopay;

  static const (double, double) _before = (700000, 300000);
}

/// Contoh yang bergerak: total bertambah, berkurang, atau tetap.
class _MoneyDemo extends ConsumerStatefulWidget {
  const _MoneyDemo();

  @override
  ConsumerState<_MoneyDemo> createState() => _MoneyDemoState();
}

class _MoneyDemoState extends ConsumerState<_MoneyDemo> {
  _Move _move = _Move.masuk;

  Widget _glass(Vessel vessel, String name, double amount) => Expanded(
        child: Column(
          children: [
            ExcludeSemantics(
              child: VesselIcon(
                vessel,
                size: 104,
                level: 0.1 + 0.8 * amount / 1300000,
                face: VesselFace.senang,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(formatRupiah(amount),
                  semanticsLabel: '$name ${formatRupiah(amount)}',
                  style: TetesStyle.title(17)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final move = _move;
    final canSplit = ref.watch(canManagePocketsProvider);
    final still = MediaQuery.disableAnimationsOf(context);
    final (label, go) = switch (move) {
      _Move.masuk => (
          'Lihat uang masuk',
          () => _transactions(context, ref, TransactionType.inFlow)
        ),
      _Move.keluar => (
          'Lihat uang keluar',
          () => _transactions(context, ref, TransactionType.outFlow)
        ),
      _Move.pindah when canSplit => (
          'Coba pindahkan',
          () => unawaited(openSplit(context, ref))
        ),
      _Move.pindah => (
          'Lihat uang pindah',
          () => _transactions(context, ref, TransactionType.transfer)
        ),
    };
    return AnimatedContainer(
      duration: still ? Duration.zero : const Duration(milliseconds: 400),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: move.color,
        borderRadius: BorderRadius.circular(34),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TetesSegments<_Move>(
            items: [for (final m in _Move.values) (m, m.label)],
            value: move,
            keyPrefix: 'kamus',
            onChanged: (m) => setState(() => _move = m),
          ),
          const SizedBox(height: 14),
          Text(
            'Contoh total uang keluarga',
            textAlign: TextAlign.center,
            style: TetesStyle.body(14),
          ),
          TweenAnimationBuilder<double>(
            // Ganti pilihan = mulai lagi dari isi semula.
            key: ValueKey(move),
            tween: Tween(begin: still ? 1 : 0, end: 1),
            duration: still ? Duration.zero : const Duration(milliseconds: 900),
            curve: const Interval(0.3, 1, curve: Curves.easeInOutCubic),
            builder: (context, t, _) {
              double at(double from, double to) =>
                  ((from + (to - from) * t) / 1000).round() * 1000;
              final bca = at(_Move._before.$1, move.bca);
              // Total pindah tidak boleh bergoyang karena pembulatan.
              final gopay = move == _Move.pindah
                  ? 1000000 - bca
                  : at(_Move._before.$2, move.gopay);
              return Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(formatRupiah(bca + gopay),
                            style: TetesStyle.title(32)),
                        const SizedBox(width: 4),
                        Icon(
                          switch (move) {
                            _Move.masuk => Icons.arrow_upward_rounded,
                            _Move.keluar => Icons.arrow_downward_rounded,
                            _Move.pindah => Icons.drag_handle_rounded,
                          },
                          color: TetesStyle.ink,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _glass(Vessel.bca, 'BCA', bca),
                      _glass(Vessel.gopay, 'GoPay', gopay),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Text(move.title,
              textAlign: TextAlign.center, style: TetesStyle.title(22)),
          const SizedBox(height: 2),
          Text(
            move.examples,
            textAlign: TextAlign.center,
            style: TetesStyle.body(15),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('kamus-lihat'),
            onPressed: go,
            child: Text(label, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}
