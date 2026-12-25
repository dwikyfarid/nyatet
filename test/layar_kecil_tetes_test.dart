// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/remote/data_api_client.dart';
import 'package:nyatet/data/remote/family_service.dart';
import 'package:nyatet/ocr/ocr_models.dart';
import 'package:nyatet/ocr/receipt_parser.dart';
import 'package:nyatet/ocr/receipt_scan_service.dart';
import 'package:nyatet/ui/onboarding/invite_member.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/delete_reasons_screen.dart';
import 'package:nyatet/ui/screens/draft_queue_screen.dart';
import 'package:nyatet/ui/screens/global_search_screen.dart';
import 'package:nyatet/ui/screens/pocket_detail_screen.dart';
import 'package:nyatet/ui/screens/receipt_scan_screen.dart';
import 'package:nyatet/ui/screens/settings_screen.dart';
import 'package:nyatet/ui/screens/split_screen.dart';
import 'package:nyatet/ui/v2/tokens.dart';

import 'helpers/screen_harness.dart';
import 'helpers/tetes_fixture.dart';

const _bapak =
    Session(email: 'bapak@example.com', role: MemberRole.admin, name: 'Bapak');

Future<void> _addDraft(
        AppDatabase db, String id, String merchant, double amount,
        {String? cat, String type = 'out', String bank = 'bca'}) =>
    db.into(db.transactionDrafts).insert(TransactionDraftsCompanion.insert(
          id: id,
          bankGroup: bank,
          packageName: 'x',
          amount: amount,
          type: type,
          merchant: Value(merchant),
          categoryId: Value(cat),
          occurredAt: DateTime(2026, 11, 28, 8, 15),
          receivedAt: DateTime(2026, 11, 28, 8, 15),
        ));

Future<TransactionDraft> _draft(
        WidgetTester t, HarnessHandle h, String id) async =>
    (await t.runAsync(() => (h.db.select(h.db.transactionDrafts)
          ..where((d) => d.id.equals(id)))
        .getSingle()))!;

/// Nota bohongan yang langsung terbaca.
class _FakeScan implements ReceiptScanService {
  _FakeScan(this.path);

  final String path;

  @override
  Future<ReceiptScan> scan(String sourcePath) async {
    OcrLine line(String text, double y) =>
        OcrLine(text: text, box: ui.Rect.fromLTWH(20, y, 260, 20));
    final ocr = OcrResult(engine: 'uji', lines: [
      line('INDOMARET', 20),
      line('AQUA 600ML 3.500', 80),
      line('TELUR 1KG 28.500', 110),
      line('TOTAL 32.000', 160),
    ]);
    return ReceiptScan(
      imagePath: path,
      ocr: ocr,
      parsed: const ReceiptParser().parse(ocr.lines),
    );
  }

  @override
  Future<void> discard(String path) async {}

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  setUpScreenHarness();
  setUpScreenshots();

  testWidgetsScaled('Pengaturan: baris inti dan warna pribadi', (t, s) async {
    final h = await pumpScreen(t, const SettingsScreen(),
        textScale: s,
        seed: false,
        session: _bapak,
        neonBackend: true,
        onboardingGate: true,
        seedExtra: seedTetes());
    expect(find.text('Undang anggota'), findsOneWidget);
    expect(find.text('9 gelas'), findsOneWidget);
    if (s == 1) await snapshot(t, 'pengaturan');
    await t.ensureVisible(find.byKey(const Key('warna-pribadi')));
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('warna-pribadi')));
    await settleScreen(t, h);
    await t.tap(find.text('Hijau'));
    await settleScreen(t, h);
    expect(h.container.read(walletPaletteProvider), WalletPalette.hijau);
    expect(find.text('Hijau'), findsOneWidget);
  });

  testWidgets('Pengaturan: Catat otomatis hanya di build yang mampu',
      (t) async {
    for (final available in [true, false]) {
      await pumpScreen(t, const SettingsScreen(),
          seed: false,
          session: _bapak,
          onboardingGate: true,
          overrides: [
            autoCaptureAvailableProvider.overrideWithValue(available),
          ],
          seedExtra: seedTetes());
      expect(find.text('Catat otomatis'),
          available ? findsOneWidget : findsNothing);
    }
  });

  testWidgetsScaled('Undang: buat kode lalu bagikan', (t, s) async {
    final h = await pumpScreen(t, const InviteScreen(),
        textScale: s,
        seed: false,
        session: _bapak,
        overrides: [
          familyServiceProvider.overrideWithValue(FamilyService(DataApiClient(
              base: Uri.parse('https://api.example/r'),
              accessToken: () async => 'JWT',
              http: MockClient((_) async => http.Response('"K7M2QA"', 200))))),
        ], seedExtra: (db) async {
      for (final (name, role) in [
        ('Ibu', MemberRole.admin),
        ('Bapak', MemberRole.admin),
        ('Anak', MemberRole.member),
      ]) {
        await db.into(db.members).insert(MembersCompanion.insert(
              email: '${name.toLowerCase()}@example.com',
              name: name,
              role: role,
              status: 'active',
              joinedAt: DateTime(2026, 11, 1),
            ));
      }
    });
    await t.tap(find.text('Buat kode'));
    await settleScreen(t, h);
    expect(find.bySemanticsLabel('Kode K 7 M 2 Q A'), findsOneWidget);
    expect(find.text('Bagikan kode'), findsOneWidget);
    expect(find.text('Admin'), findsNWidgets(2));
    if (s == 1) await snapshot(t, 'undang');
  });

  testWidgetsScaled('Bagi uang: usulan terisi, simpan', (t, s) async {
    final h = await pumpScreen(t, const SplitScreen(),
        textScale: s, seed: false, session: _bapak, seedExtra: seedTetes());
    if (s == 1) await snapshot(t, 'bagi');
    await t.tap(find.byKey(const Key('split-row-cat:makan')));
    for (var i = 0; i < 9; i++) {
      await t.tap(find.byKey(const Key('angka-⌫')));
      await t.pump();
    }
    await t.tap(find.byKey(const Key('angka-5')));
    await t.tap(find.byKey(const Key('angka-000')));
    await settleScreen(t, h);
    expect(find.text('Rp 5.000'), findsOneWidget);
  });

  testWidgetsScaled('Dari notifikasi: ganti gelas, pindah dana, abaikan',
      (t, s) async {
    final h = await pumpScreen(t, const DraftQueueScreen(),
        textScale: s, seed: false, session: _bapak, seedExtra: (db) async {
      await seedTetes(drafts: 0)(db);
      await _addDraft(db, 'a', 'Kopi Kenangan', 24000, cat: 'makan');
      await _addDraft(db, 'b', 'Pertamina', 50000, cat: 'trans', bank: 'gopay');
      await _addDraft(db, 'c', 'Superindo', 87000, cat: 'belanja');
    });
    expect(find.text('3 belum dicatat'), findsOneWidget);
    if (s == 1) await snapshot(t, 'notifikasi');

    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await settleScreen(t, h);
      await t.tap(f);
      await settleScreen(t, h);
    }

    await tap(find.byKey(const Key('draf-gelas-a')));
    await tap(find.text('Hiburan').last);
    expect((await _draft(t, h, 'a')).categoryId, 'hibur');
    expect((await _draft(t, h, 'a')).status, DraftStatus.pending);

    await tap(find.byKey(const Key('draf-gelas-b')));
    await tap(find.text('Pindah dana').last);
    expect((await _draft(t, h, 'b')).type, TransactionType.transfer);
    expect(find.text('Pindah dana, total uangmu tetap'), findsOneWidget);

    await tap(find.byKey(const Key('draf-abaikan-c')));
    expect((await _draft(t, h, 'c')).status, DraftStatus.ignored);
    // Batal mengembalikan drafnya.
    await t.tap(find.text('Batal'));
    await settleScreen(t, h);
    expect((await _draft(t, h, 'c')).status, DraftStatus.pending);
  });

  testWidgetsScaled('Cari: gelas dan transaksi bisa dibuka', (t, s) async {
    final h = await pumpScreen(t, const GlobalSearchScreen(),
        textScale: s, seed: false, session: _bapak, seedExtra: (db) async {
      await seedTetes()(db);
      await addTxn(db, 'm1', 'makan', 45000, DateTime(2026, 11, 20),
          merchant: 'Rumah Makan Padang');
    });
    expect(find.text('Mau cari apa?'), findsOneWidget);
    await t.enterText(find.byKey(const Key('global-search')), 'makan');
    await settleScreen(t, h);
    expect(find.text('1 transaksi'), findsOneWidget);
    expect(find.text('Rumah Makan Padang'), findsOneWidget);
    if (s == 1) await snapshot(t, 'cari');
    await t.tap(find.text('Makan'));
    await settleScreen(t, h);
    expect(find.byType(PocketDetailScreen), findsOneWidget);
    await t.pageBack();
    await settleScreen(t, h);
    await t.enterText(find.byKey(const Key('global-search')), 'zzz');
    await settleScreen(t, h);
    expect(find.text('Tidak ketemu "zzz"'), findsOneWidget);
    await t.tap(find.text('Hapus kata cari'));
    await settleScreen(t, h);
    expect(find.text('Mau cari apa?'), findsOneWidget);
  });

  testWidgetsScaled('Alasan hapus: ketuk alasan = daftar transaksinya',
      (t, s) async {
    final h = await pumpScreen(t, const DeleteReasonsScreen(),
        textScale: s, seed: false, session: _bapak, seedExtra: (db) async {
      await seedTetes()(db);
      for (final (id, reason) in [
        ('k1', 'duplicate'),
        ('k2', 'duplicate'),
        ('s1', 'input_error'),
      ]) {
        await (db.update(db.transactions)..where((x) => x.id.equals(id)))
            .write(TransactionsCompanion(
          isDeleted: const Value(true),
          deleteReason: Value(reason),
        ));
      }
    });
    expect(find.text('3 dihapus'), findsOneWidget);
    if (s == 1) await snapshot(t, 'alasan-hapus');
    await t.tap(find.text('Dobel'));
    await settleScreen(t, h);
    expect(find.text('Kopi'), findsNWidgets(2));
  });

  testWidgetsScaled('Nota: isian terbaca dan gelas bisa dipilih', (t, s) async {
    final dir = Directory.systemTemp.createTempSync('nota');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/nota.png';
    await t.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
        ..drawRect(const Rect.fromLTWH(0, 0, 300, 200),
            Paint()..color = const Color(0xFFFFFDF6))
        ..drawRect(const Rect.fromLTWH(20, 160, 260, 20),
            Paint()..color = const Color(0xFFBBBBBB));
      final image = await recorder.endRecording().toImage(300, 200);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(path).writeAsBytesSync(png!.buffer.asUint8List());
    });
    final h = await pumpScreen(t, ReceiptScanScreen(sourcePath: path),
        textScale: s,
        seed: false,
        session: _bapak,
        seedExtra: seedTetes(),
        overrides: [
          receiptScanServiceProvider.overrideWithValue(_FakeScan(path)),
        ]);
    expect(find.text('Ini isinya'), findsOneWidget);
    expect(find.text('Rp 32.000'), findsOneWidget);
    expect(find.text('Belum terbaca'), findsOneWidget); // tanggal
    await t.tap(find.text('Pilih gelas'));
    await settleScreen(t, h);
    await t.tap(find.text('Belanja'));
    await settleScreen(t, h);
    if (s == 1) await snapshot(t, 'nota');
    await t.tap(find.text('Simpan'));
    await settleScreen(t, h);
    final saved = await t.runAsync(() => (h.db.select(h.db.transactions)
          ..where((x) => x.amount.equals(32000)))
        .getSingle());
    expect(saved!.categoryId, 'belanja');
  });
}
