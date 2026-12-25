// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/allocation_screen.dart';
import 'package:nyatet/ui/screens/cockpit_screen.dart';
import 'package:nyatet/ui/screens/draft_queue_screen.dart';
import 'package:nyatet/ui/screens/kamus_screen.dart';
import 'package:nyatet/ui/screens/pocket_detail_screen.dart';
import 'package:nyatet/ui/screens/split_screen.dart';
import 'package:nyatet/ui/screens/tebak_screen.dart';

import 'helpers/screen_harness.dart';
import 'helpers/tetes_fixture.dart';

const _bapak =
    Session(email: 'bapak@example.com', role: MemberRole.admin, name: 'Bapak');
const _anak =
    Session(email: 'anak@example.com', role: MemberRole.member, name: 'Anak');

Future<HarnessHandle> _shell(WidgetTester t, double s,
        {Session session = _bapak}) =>
    pumpScreen(t, const HomeShell(),
        textScale: s, seed: false, session: session, seedExtra: seedTetes());

Future<void> _openKamus(WidgetTester t, HarnessHandle h, int tab) async {
  h.container.read(homeTabProvider.notifier).state = tab;
  await settleScreen(t, h);
  await t.tap(find.byTooltip('Kamus Tetes'));
  await settleScreen(t, h);
  expect(find.byType(KamusScreen), findsOneWidget);
}

Future<void> _tap(WidgetTester t, HarnessHandle h, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await settleScreen(t, h);
}

Future<void> _term(WidgetTester t, HarnessHandle h, String name) async {
  final tile = find.byKey(Key('kamus-$name'));
  await t.scrollUntilVisible(tile, 200,
      scrollable: find
          .descendant(
              of: find.byType(KamusScreen), matching: find.byType(Scrollable))
          .first);
  await _tap(t, h, tile);
}

void main() {
  setUpScreenHarness();
  setUpScreenshots();

  testWidgetsScaled('Masuk, Keluar, Pindah: contoh dan layar tujuannya',
      (t, s) async {
    final h = await _shell(t, s);
    await _openKamus(t, h, 1);
    expect(find.text('Totalmu bertambah'), findsOneWidget);
    expect(find.text('Rp 1.500.000'), findsOneWidget);
    if (s == 1) await snapshot(t, 'kamus');

    await _tap(t, h, find.byKey(const Key('kamus-Pindah')));
    expect(find.text('Totalmu tetap'), findsOneWidget);
    expect(find.text('Rp 1.000.000'), findsOneWidget);
    if (s == 1) await snapshot(t, 'kamus_pindah');

    await _tap(t, h, find.byKey(const Key('kamus-Keluar')));
    expect(find.text('Totalmu berkurang'), findsOneWidget);
    expect(find.text('Rp 700.000'), findsOneWidget);
    await _tap(t, h, find.byKey(const Key('kamus-lihat')));
    expect(find.byType(KamusScreen), findsNothing);
    expect(h.container.read(homeTabProvider), 1);
    expect(h.container.read(txTypeFilterProvider), TransactionType.outFlow);
  });

  for (final (name, target) in [
    ('Belum dibagi', SplitScreen),
    ('Gelas', PocketDetailScreen),
    ('Jatah gelas', AllocationScreen),
    ('Tuang', SplitScreen),
    ('Draf', DraftQueueScreen),
  ]) {
    testWidgets('Istilah $name membuka layarnya', (t) async {
      final h = await _shell(t, 1);
      await _openKamus(t, h, 2);
      await _term(t, h, name);
      await _tap(t, h, find.byKey(const Key('kamus-buka')));
      expect(find.byType(target), findsOneWidget);
    });
  }

  testWidgetsScaled('Istilah lain: Total kas, Impian, dan Uang saku',
      (t, s) async {
    final h = await _shell(t, s);
    await _openKamus(t, h, 3);
    await _term(t, h, 'Total kas');
    await _tap(t, h, find.byKey(const Key('kamus-buka')));
    expect(find.text('Total kas · saat ini'), findsOneWidget);
    await _tap(t, h, find.text('Buka di Transaksi'));
    expect(find.byType(KamusScreen), findsNothing);
    expect(h.container.read(homeTabProvider), 1);
    await _openKamus(t, h, 1);

    await _term(t, h, 'Uang saku');
    if (s == 1) await snapshot(t, 'kamus_istilah');
    await _tap(t, h, find.byKey(const Key('kamus-buka')));
    expect(find.byType(CockpitScreen), findsOneWidget);
    expect(h.container.read(privateWalletProvider), isTrue);
    expect(h.container.read(homeTabProvider), 0);

    await _openKamus(t, h, 2);
    await _term(t, h, 'Impian');
    await _tap(t, h, find.byKey(const Key('kamus-buka')));
    expect(h.container.read(homeTabProvider), 3);
  });

  testWidgets('Anak tidak ditawari membagi uang keluarga', (t) async {
    final h = await _shell(t, 1, session: _anak);
    await _openKamus(t, h, 1);
    await _term(t, h, 'Tuang');
    expect(find.text('Coba tuang'), findsNothing);
    await _tap(t, h, find.byKey(const Key('kamus-buka')));
    expect(find.byType(SplitScreen), findsNothing);
    expect(h.container.read(homeTabProvider), 0);
  });

  testWidgetsScaled('Tebak-tebakan: jawab, skor, lalu catat', (t, s) async {
    final h = await pumpScreen(t, const TebakScreen(),
        textScale: s, seed: false, session: _bapak, seedExtra: seedTetes());
    if (s == 1) await snapshot(t, 'tebak');
    const right = [
      'masuk', 'pindah', 'keluar', 'pindah', //
      'masuk', 'pindah', 'keluar', 'keluar',
    ];
    for (final (i, a) in right.indexed) {
      // Soal kedua sengaja keliru.
      await _tap(t, h, find.byKey(Key('tebak-${i == 1 ? 'masuk' : a}')));
      expect(find.text(i == 1 ? 'Ini pindah dana' : 'Betul!'), findsOneWidget);
      if (s == 1 && i == 0) await snapshot(t, 'tebak_betul');
      await _tap(t, h, find.byKey(const Key('tebak-lanjut')));
    }
    expect(find.text('7 dari 8'), findsOneWidget);
    expect(find.text('Jago banget!'), findsOneWidget);
    if (s == 1) await snapshot(t, 'tebak_skor');
    await _tap(t, h, find.byKey(const Key('tebak-lagi')));
    expect(find.text('Gaji masuk ke BCA'), findsOneWidget);
  });

  testWidgets('Build tanpa pembaca notifikasi: istilah Draf disembunyikan',
      (t) async {
    final h = await pumpScreen(t, const KamusScreen(),
        seed: false,
        session: _bapak,
        overrides: [autoCaptureAvailableProvider.overrideWithValue(false)],
        seedExtra: seedTetes());
    await _term(t, h, 'Uang saku');
    expect(find.text('Buka Pribadi'), findsOneWidget);
    expect(find.byKey(const Key('kamus-Draf')), findsNothing);
  });
}
