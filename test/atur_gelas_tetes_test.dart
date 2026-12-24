// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/allocation_screen.dart';
import 'package:nyatet/ui/screens/budget_screen.dart';
import 'package:nyatet/ui/screens/cockpit_screen.dart';
import 'package:nyatet/ui/screens/glass_form_screen.dart';
import 'package:nyatet/ui/screens/pocket_detail_screen.dart';
import 'package:nyatet/domain/pocket/pocket_id.dart';
import 'package:nyatet/ui/widgets/glass_picker.dart';
import 'package:nyatet/ui/widgets/vessel.dart';

import 'helpers/screen_harness.dart';
import 'helpers/tetes_fixture.dart';

Future<void> _seed(AppDatabase db) async {
  await seedTetes()(db);
  final at = DateTime(2026, 11, 1, 9);
  await db.into(db.transactions).insert(TransactionsCompanion.insert(
        id: 'gaji',
        date: at,
        type: 'in',
        amount: 9500000,
        memberEmail: 'bapak@example.com',
        source: 'manual',
        createdAt: at,
        updatedAt: at,
      ));
  await db
      .into(db.categories)
      .insert(CategoriesCompanion.insert(id: 'gaji', name: 'Gaji', type: 'in'));
}

Future<Category> _cat(WidgetTester t, HarnessHandle h, String name) async =>
    (await t.runAsync(() => (h.db.select(h.db.categories)
          ..where((c) => c.name.equals(name)))
        .getSingle()))!;

Future<Map<String, double>> _limits(WidgetTester t, HarnessHandle h) async => {
      for (final b in (await t.runAsync(() => (h.db.select(h.db.budgets)
            ..where((b) => b.month.equals(kHarnessMonth)))
          .get()))!)
        b.categoryId: b.allocatedAmount,
    };

Future<void> _tap(WidgetTester t, HarnessHandle h, Finder f) async {
  await t.ensureVisible(f);
  await settleScreen(t, h);
  await t.tap(f);
  await settleScreen(t, h);
}

void main() {
  setUpScreenHarness();
  setUpScreenshots();

  group('rupa gelas', () {
    test('bolak-balik lewat teks simpanan', () {
      for (final v in [...GlassLook.shapes, ...GlassLook.wallets]) {
        for (final tone in GlassLook.tones.values) {
          final look = v.tag == null ? GlassLook(v, tone) : GlassLook.of(v);
          expect(GlassLook.decode(look.encode()), look, reason: '$v');
        }
      }
      expect(GlassLook.shapes.length + GlassLook.wallets.length, 18);
      expect(GlassLook.tones, hasLength(10));
    });

    test('teks asing atau kosong = bentuk bawaan dari nama', () {
      expect(GlassLook.decode(''), isNull);
      expect(GlassLook.decode('restaurant'), isNull);
      expect(GlassLook.decode('hati:magenta'), GlassLook.of(Vessel.hati));
      // Dompet dan bank tetap warnanya sendiri.
      expect(GlassLook.decode('ovo:hijau'), GlassLook.of(Vessel.ovo));
      expect(const GlassLooks({}).glass('Makan').vessel, Vessel.mangkuk);
    });

    test('tombol kurang dan tambah melompat ke kelipatan 50 rb', () {
      expect(AmountStepper.next(0, up: true), 50000);
      expect(AmountStepper.next(520000, up: true), 550000);
      expect(AmountStepper.next(520000, up: false), 500000);
      expect(AmountStepper.next(500000, up: false), 450000);
      expect(AmountStepper.next(20000, up: false), 0);
      expect(limitAmount(1050000), '1,05 jt');
      expect(limitAmount(1100000), '1,1 jt');
      expect(limitAmount(10000000), '10 jt');
      expect(limitAmount(450000), '450 rb');
    });
  });

  testWidgetsScaled('Atur gelas: ubah beberapa jatah lalu simpan',
      (t, s) async {
    final h = await pumpScreen(t, const AllocationScreen(),
        textScale: s, seed: false, session: bapak, seedExtra: _seed);
    // 9,5 jt − 5,68 jt.
    expect(find.text('Rp 3.820.000'), findsOneWidget);
    expect(find.text('Dijatah Rp 5.680.000 dari Rp 9.500.000'), findsOneWidget);
    await snapshot(t, 'atur-$s');

    await _tap(t, h, find.byTooltip('Tambah Makan'));
    await _tap(t, h, find.byTooltip('Kurangi Belanja'));
    expect(find.text('Rp 3.780.000'), findsNothing);
    // Makan 500 → 550, Belanja 560 → 550: bersih +40 rb.
    await t.drag(find.byType(ListView), const Offset(0, 2000));
    await settleScreen(t, h);
    expect(find.text('Rp 3.780.000'), findsOneWidget);
    expect((await _limits(t, h))['makan'], 500000);

    await _tap(t, h, find.byKey(const Key('alokasi-simpan')));
    expect(find.text('Jatah gelas disimpan'), findsOneWidget);
    final limits = await _limits(t, h);
    expect(limits['makan'], 550000);
    expect(limits['belanja'], 550000);
  });

  testWidgets('Atur gelas: keluar dengan perubahan ditanya dulu', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        seed: false, session: bapak, seedExtra: _seed);
    await _tap(t, h, find.byKey(const Key('atur-gelas')));
    await _tap(t, h, find.byTooltip('Tambah Makan'));
    await t.drag(find.byType(ListView).last, const Offset(0, 2000));
    await settleScreen(t, h);
    await t.pageBack();
    await settleScreen(t, h);
    expect(find.text('Simpan perubahan?'), findsOneWidget);
    await t.tap(find.text('Buang'));
    await settleScreen(t, h);
    expect(find.byType(AllocationScreen), findsNothing);
    expect((await _limits(t, h))['makan'], 500000);
  });

  testWidgetsScaled('Kelola gelas: gelas baru berbentuk kucing hijau',
      (t, s) async {
    final h = await pumpScreen(t, const BudgetScreen(),
        textScale: s, seed: false, session: bapak, seedExtra: _seed);
    expect(find.text('Makan'), findsOneWidget);
    expect(find.text('Gaji'), findsNothing);
    await snapshot(t, 'kelola-$s');

    await _tap(t, h, find.byKey(const Key('gelas-tambah')));
    await t.enterText(find.byKey(const Key('gelas-nama')), 'makan');
    await settleScreen(t, h);
    expect(find.text('Nama ini sudah dipakai'), findsOneWidget);

    await t.enterText(find.byKey(const Key('gelas-nama')), 'Pakan Mimi');
    await settleScreen(t, h);
    await _tap(t, h, find.byKey(const Key('bentuk-kucing')));
    await _tap(t, h, find.byKey(const Key('warna-hijau')));
    await _tap(t, h, find.byTooltip('Tambah Pakan Mimi'));
    await t.drag(find.byType(ListView).first, const Offset(0, 2000));
    await settleScreen(t, h);
    await snapshot(t, 'gelas-baru-$s');
    await _tap(t, h, find.byKey(const Key('gelas-simpan')));

    expect(find.byType(GlassFormScreen), findsNothing);
    final cat = await _cat(t, h, 'Pakan Mimi');
    expect(cat.icon, 'kucing:hijau');
    expect((await _limits(t, h))[cat.id], 50000);
    expect(h.container.read(glassLooksProvider).glass('Pakan Mimi').vessel,
        Vessel.kucing);
  });

  testWidgetsScaled('dompet atau bank mengisi namanya dan tanpa pilihan warna',
      (t, s) async {
    final h = await pumpScreen(t, const GlassFormScreen(),
        textScale: s, seed: false, session: bapak, seedExtra: _seed);
    await _tap(t, h, find.byKey(const Key('bentuk-gopay')));
    expect(find.text('GoPay'), findsOneWidget);
    expect(find.text('Warna'), findsNothing);
    await _tap(t, h, find.byKey(const Key('bentuk-ovo')));
    expect(find.text('OVO'), findsOneWidget);
    await snapshot(t, 'gelas-ovo-$s');
    await _tap(t, h, find.byKey(const Key('bentuk-hati')));
    expect(find.text('OVO'), findsNothing);
    expect(find.text('Warna'), findsOneWidget);
  });

  testWidgets('ubah gelas lama: tanpa memilih bentuk, simpanannya tetap',
      (t) async {
    final h = await pumpScreen(t, const BudgetScreen(),
        seed: false, session: bapak, seedExtra: _seed);
    await _tap(t, h, find.byKey(const Key('kelola-makan')));
    await t.enterText(find.byKey(const Key('gelas-nama')), 'Makan enak');
    await settleScreen(t, h);
    await _tap(t, h, find.byKey(const Key('gelas-simpan')));
    expect((await _cat(t, h, 'Makan enak')).icon, '');
    expect((await _limits(t, h))['makan'], 500000);
  });

  testWidgets('nonaktifkan lalu aktifkan lagi', (t) async {
    final h = await pumpScreen(t, const BudgetScreen(),
        seed: false, session: bapak, seedExtra: _seed);
    await _tap(t, h, find.byKey(const Key('kelola-hibur')));
    await _tap(t, h, find.byKey(const Key('gelas-aktif')));
    await _tap(t, h, find.text('Nonaktifkan').last);
    expect((await _cat(t, h, 'Hiburan')).isActive, isFalse);
    expect(find.text('Hiburan'), findsNothing);
    await _tap(t, h, find.byKey(const Key('kelola-nonaktif')));
    await _tap(t, h, find.byKey(const Key('kelola-hibur')));
    await _tap(t, h, find.byKey(const Key('gelas-aktif')));
    expect((await _cat(t, h, 'Hiburan')).isActive, isTrue);
  });

  testWidgets('sumber masuk: hanya nama', (t) async {
    final h = await pumpScreen(t, const BudgetScreen(),
        seed: false, session: bapak, seedExtra: _seed);
    await _tap(t, h, find.byKey(const Key('kelola-Sumber masuk')));
    expect(find.text('Gaji'), findsOneWidget);
    await _tap(t, h, find.byKey(const Key('gelas-tambah')));
    expect(find.text('Bentuk'), findsNothing);
    await t.enterText(find.byKey(const Key('gelas-nama')), 'Bonus');
    await settleScreen(t, h);
    await _tap(t, h, find.byKey(const Key('gelas-simpan')));
    expect((await _cat(t, h, 'Bonus')).type, 'in');
  });

  testWidgets('anggota melihat gelas tanpa bisa mengubah', (t) async {
    final h = await pumpScreen(t, const BudgetScreen(),
        seed: false,
        session: const Session(email: 'anak@example.com', role: 'member'),
        seedExtra: _seed);
    expect(find.byKey(const Key('gelas-tambah')), findsNothing);
    await _tap(t, h, find.byKey(const Key('kelola-makan')));
    expect(find.byType(GlassFormScreen), findsNothing);
  });

  testWidgetsScaled('isi satu gelas: sisa, laju, dan riwayat', (t, s) async {
    final h = await pumpScreen(
        t, const PocketDetailScreen(id: CategoryPocket('makan'), name: 'Makan'),
        textScale: s, seed: false, session: bapak, seedExtra: _seed);
    // Isi 110 rb − 6 kali kopi 18 rb.
    expect(find.text('Rp 2.000'), findsOneWidget);
    expect(find.text('dari Rp 500.000'), findsOneWidget);
    expect(find.text('Pindahkan'), findsOneWidget);
    // 108 rb dalam 28 hari ≈ Rp 3.857; sisa 2 rb habis hari ini.
    expect(find.text('Habis sekitar 28 Nov'), findsOneWidget);
    await snapshot(t, 'isi-gelas-$s');
    await _tap(t, h, find.byKey(const Key('gelas-laju')));
    expect(find.text('Keluar dalam 28 hari'), findsOneWidget);
  });

  testWidgets('bentuk pilihan tampil di Beranda', (t) async {
    final h = await pumpScreen(t, const CockpitScreen(),
        seed: false, session: bapak, seedExtra: (db) async {
      await _seed(db);
      await db.customStatement(
          "UPDATE categories SET icon = 'hati:ungu' WHERE id = 'makan'");
      for (final (id, icon) in const [
        ('belanja', 'ovo'),
        ('trans', 'dana'),
        ('hibur', 'gopay'),
        ('listrik', 'mandiri'),
        ('cicilan', 'bca'),
      ]) {
        await db.customStatement(
            'UPDATE categories SET icon = ? WHERE id = ?', [icon, id]);
      }
    });
    final painters = t
        .widgetList<CustomPaint>(find.byType(CustomPaint, skipOffstage: false))
        .map((p) => p.painter)
        .whereType<VesselPainter>();
    expect(
      painters.any(
          (p) => p.vessel == Vessel.hati && p.tone == GlassLook.tones['ungu']),
      isTrue,
    );
    await t.drag(find.byType(Scrollable).first, const Offset(0, -420));
    await settleScreen(t, h);
    await snapshot(t, 'beranda-bentuk');
  });
}
