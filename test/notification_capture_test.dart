import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/notification/notification_bridge.dart';
import 'package:nyatet/data/notification/notification_capture.dart';
import 'package:nyatet/data/repository/draft_repository.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';

/// Antrean native tiruan: isinya bertahan sampai di-`acknowledge`.
class FakeBridge implements NotificationBridge {
  List<CapturedNotification> queue = [];
  Set<String>? targets;
  bool access = true;

  @override
  Future<bool> hasAccess() async => access;
  @override
  Future<void> openSettings() async {}
  @override
  Future<List<CapturedNotification>> pending() async => [...queue];
  @override
  Future<void> acknowledge(List<String> ids) async =>
      queue.removeWhere((n) => ids.contains(n.id));
  @override
  Future<void> setTargets(Set<String> packages) async => targets = packages;
  @override
  void onCaptured(void Function()? listener) {}
}

const myBca = 'com.bca.mybca.omni.android';
const livin = 'id.bmri.livin';
const gopay = 'com.gojek.gopay';

void main() {
  late AppDatabase db;
  late DraftRepository drafts;
  late FakeBridge bridge;
  late NotificationCapture capture;
  final at = DateTime.utc(2026, 12, 24, 5);

  setUp(() {
    db = AppDatabase.memory();
    drafts = DraftRepository(db, TransactionRepository(db));
    bridge = FakeBridge();
    capture = NotificationCapture(db: db, drafts: drafts, bridge: bridge);
  });
  tearDown(() => db.close());

  CapturedNotification notif(String id, String package, String text,
          {Duration after = Duration.zero}) =>
      CapturedNotification(
          id: id, packageName: package, text: text, postedAt: at.add(after));

  const warung = 'Pembayaran Rp45.000 ke WARUNG berhasil';

  test('notifikasi jadi draf menunggu, teksnya tidak disimpan', () async {
    bridge.queue = [notif('a', livin, warung)];
    expect(await capture.drain(), 1);
    final d = (await drafts.listPending()).single;
    expect(d.amount, 45000);
    expect(d.type, 'out');
    expect(d.merchant, 'WARUNG');
    expect(d.bankGroup, 'mandiri');
    expect(d.occurredAt.toUtc(), at);
    expect(d.rawText, isNull);
    expect(bridge.queue, isEmpty);
  });

  test('ketiga aplikasi prioritas punya grup bank', () async {
    bridge.queue = [
      notif('a', myBca, 'You spent IDR 1,000.00 at A.'),
      notif('b', livin, warung),
      notif('c', gopay, warung),
    ];
    await capture.drain();
    expect({for (final d in await drafts.listPending()) d.bankGroup},
        {'bca', 'mandiri', 'gopay'});
  });

  test('bukan transaksi dan aplikasi lain dibuang dari antrean', () async {
    bridge.queue = [
      notif('a', gopay, 'Diskon Rp20.000 di Kopi'),
      notif('b', 'com.whatsapp', warung),
    ];
    expect(await capture.drain(), 0);
    expect(await drafts.listQueue(), isEmpty);
    expect(bridge.queue, isEmpty);
  });

  test('antrean yang terbaca dua kali tidak menggandakan draf', () async {
    bridge.queue = [notif('a', livin, warung)];
    await capture.drain();
    bridge.queue = [notif('a', livin, warung)];
    expect(await capture.drain(), 0);
    expect(await drafts.listQueue(), hasLength(1));
  });

  test('drain bersamaan tidak menggandakan draf', () async {
    bridge.queue = [notif('a', livin, warung), notif('b', gopay, warung)];
    await Future.wait([capture.drain(), capture.drain()]);
    expect(await drafts.listQueue(), hasLength(2));
  });

  group('dobel (D-12)', () {
    test('grup, nominal, arah sama dalam 2 menit → satu ditandai', () async {
      bridge.queue = [
        notif('a', livin, warung),
        notif('b', livin, warung, after: const Duration(seconds: 120)),
      ];
      expect(await capture.drain(), 2);
      expect((await drafts.listPending()).single.id, 'notif-a');
      final dup = (await drafts.listQueue())
          .singleWhere((d) => d.status == DraftStatus.duplicate);
      expect(dup.duplicateOfId, 'notif-a');
    });

    test('lewat 2 menit, beda 1 rupiah, atau beda bank → tetap dua', () async {
      bridge.queue = [
        notif('a', livin, warung),
        notif('b', livin, warung, after: const Duration(seconds: 121)),
        notif('c', livin, 'Pembayaran Rp45.001 ke WARUNG berhasil'),
        notif('d', gopay, warung),
      ];
      expect(await capture.drain(), 4);
    });

    test('yang lebih lengkap yang dipertahankan', () async {
      bridge.queue = [
        notif('a', livin, 'Pembayaran Rp45.000 berhasil'),
        notif('b', livin, warung, after: const Duration(seconds: 20)),
      ];
      expect(await capture.drain(), 2);
      expect((await drafts.listPending()).single.merchant, 'WARUNG');
    });

    test('draf yang sudah dicatat tidak muncul lagi dari notif kedua',
        () async {
      bridge.queue = [notif('a', livin, 'Pembayaran Rp45.000 berhasil')];
      await capture.drain();
      expect(await drafts.save('notif-a', memberEmail: 'a@b.c'), isNotNull);
      bridge.queue = [
        notif('b', livin, warung, after: const Duration(seconds: 20)),
      ];
      await capture.drain();
      expect(await drafts.listPending(), isEmpty);
    });
  });

  group('pindah dana antar aplikasi sendiri', () {
    const debit = 'Dana Rp 100.000,00 didebit dari rek. ****3625.';
    const topUp = 'Kamu berhasil isi saldo GO-PAY sebesar Rp100.000. '
        'Saldomu sekarang: Rp120.000.';
    const received = 'Anda telah menerima GoPay sebanyak Rp100.000.';

    for (final (name, first, second) in [
      ('bank lalu isi saldo', (livin, debit), (gopay, topUp)),
      ('isi saldo lalu bank', (gopay, topUp), (livin, debit)),
      ('bank lalu GoPay menerima', (livin, debit), (gopay, received)),
      ('GoPay menerima lalu bank', (gopay, received), (livin, debit)),
    ]) {
      test('$name → satu draf transfer dari bank', () async {
        bridge.queue = [
          notif('a', first.$1, first.$2),
          notif('b', second.$1, second.$2, after: const Duration(seconds: 30)),
        ];
        await capture.drain();
        final d = (await drafts.listPending()).single;
        expect((d.type, d.bankGroup), ('transfer', 'mandiri'));
        final dup = (await drafts.listQueue())
            .singleWhere((x) => x.status == DraftStatus.duplicate);
        expect((dup.bankGroup, dup.duplicateOfId), ('gopay', d.id));
      });
    }

    test('notif bank kedua sesudah dipasangkan tetap dobel', () async {
      bridge.queue = [
        notif('a', livin, debit),
        notif('b', gopay, topUp, after: const Duration(seconds: 10)),
        notif('c', livin, debit, after: const Duration(seconds: 20)),
      ];
      await capture.drain();
      expect((await drafts.listPending()).single.id, 'notif-a');
    });

    test('nominal beda atau lewat 2 menit → tetap terpisah', () async {
      bridge.queue = [
        notif('a', livin, debit),
        notif('b', gopay, received, after: const Duration(seconds: 121)),
        notif('c', gopay, 'Anda telah menerima GoPay sebanyak Rp100.001.'),
      ];
      await capture.drain();
      expect(
          {for (final d in await drafts.listPending()) d.type}, {'in', 'out'});
      expect(await drafts.listPending(), hasLength(3));
    });

    test('uang keluar yang sudah dicatat tidak diubah', () async {
      bridge.queue = [notif('a', livin, debit)];
      await capture.drain();
      await drafts.save('notif-a', memberEmail: 'a@b.c');
      bridge.queue = [notif('b', gopay, topUp)];
      await capture.drain();
      expect((await drafts.listPending()).single.type, 'transfer');
      expect((await db.select(db.transactions).get()).single.type, 'out');
    });
  });

  test('config_parser aktif menambah aplikasi tanpa rilis baru', () async {
    await db.into(db.configParsers).insert(ConfigParsersCompanion.insert(
          id: 'p1',
          packageName: 'id.dana',
          bankGroup: const Value('dana'),
          pattern: const Value(r'Kirim (?<amount>[\d.]+)'),
          fieldMap: '{"amount":"amount","direction_fixed":"out"}',
          isActive: const Value(true),
        ));
    await db.into(db.configParsers).insert(ConfigParsersCompanion.insert(
          id: 'p2',
          packageName: 'id.mati',
          pattern: const Value('x'),
          fieldMap: 'bukan json',
        ));
    bridge.queue = [notif('a', 'id.dana', 'Kirim 12.000')];
    expect(await capture.drain(), 1);
    expect((await drafts.listPending()).single.bankGroup, 'dana');
    expect(bridge.targets, {myBca, livin, gopay, 'id.dana'});
  });

  test('field_map rusak tidak menghentikan pembacaan', () async {
    await db.into(db.configParsers).insert(ConfigParsersCompanion.insert(
          id: 'p1',
          packageName: livin,
          pattern: const Value('x'),
          fieldMap: 'bukan json',
          isActive: const Value(true),
        ));
    bridge.queue = [notif('a', livin, warung)];
    expect(await capture.drain(), 1);
  });
}
