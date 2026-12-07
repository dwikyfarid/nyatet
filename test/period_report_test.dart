import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/repository/transaction_repository.dart';
import 'package:nyatet/domain/access_policy.dart';
import 'package:nyatet/domain/period_report.dart';
import 'package:nyatet/domain/report_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late TransactionRepository repo;
  late PeriodReport report;
  late ReportService reports;

  final admin =
      AccessPolicy(email: 'bapak@example.com', role: MemberRole.admin);
  final anak = AccessPolicy(email: 'anak@example.com', role: MemberRole.member);
  // Jam beku: Kamis 19 Nov 2026 10:00.
  final now = DateTime(2026, 11, 19, 10);

  setUp(() async {
    db = AppDatabase.memory();
    await db.seedDefaultCategories();
    repo = TransactionRepository(db);
    reports = ReportService(db);
    report = PeriodReport(reports, now: () => now);
  });
  tearDown(() => db.close());

  Future<void> add(String type, double amount, DateTime date,
      {String member = 'bapak@example.com', String? cat}) async {
    await repo.create(
      date: date,
      type: type,
      amount: amount,
      memberEmail: member,
      categoryId: cat,
      goalId: type.startsWith('goal') ? 'g1' : null,
      source: TransactionSource.manual,
    );
  }

  /// Data acak tetap (seed 7) di Okt–Des 2026, semua <= jam beku.
  Future<void> seedRandom() async {
    final rnd = Random(7);
    const types = [
      TransactionType.inFlow,
      TransactionType.outFlow,
      TransactionType.outFlow,
      TransactionType.goalDeposit,
      TransactionType.goalWithdrawal,
      TransactionType.transfer,
    ];
    final cats = (await db.select(db.categories).get())
        .where((c) => c.type == TransactionType.outFlow)
        .map((c) => c.id)
        .toList();
    for (var i = 0; i < 120; i++) {
      final day = DateTime(2026, 10, 1).add(Duration(days: rnd.nextInt(50)));
      await add(
        types[rnd.nextInt(types.length)],
        (1 + rnd.nextInt(500)) * 1000.0,
        DateTime(day.year, day.month, day.day, rnd.nextInt(24), 5),
        member: rnd.nextBool() ? 'bapak@example.com' : 'anak@example.com',
        cat: cats[rnd.nextInt(cats.length)],
      );
    }
  }

  double sum(Iterable<double> v) => v.fold(0, (a, b) => a + b);

  for (final view in [PeriodView.year, PeriodView.month, PeriodView.week]) {
    test('konsistensi ${view.name}: jumlah bucket = total periode', () async {
      await seedRandom();
      final anchor = DateTime(2026, 11, 19);
      final b = await report.buckets(admin, view, anchor);
      final t = await report.totals(admin, view, anchor);
      expect(sum(b.map((x) => x.masuk)), t.current.masuk);
      expect(
        sum(b.map((x) => x.terpakai + x.disisihkan)),
        t.current.terpakai + t.current.disisihkan,
      );
      expect(sum(b.map((x) => x.balance)), t.current.sisaKas);
      expect(sum(b.map((x) => x.txCount.toDouble())) > 0, isTrue);

      final out =
          await report.groupBy(admin, view, anchor, LihatPer.pengeluaran);
      final inn = await report.groupBy(admin, view, anchor, LihatPer.pemasukan);
      expect(sum(out.map((g) => g.total)), t.current.terpakai);
      expect(sum(inn.map((g) => g.total)), t.current.masuk);
      final flow = await report.groupBy(admin, view, anchor, LihatPer.arusKas);
      expect(flow.map((g) => g.label),
          ['Masuk', 'Terpakai', 'Disisihkan', 'Sisa kas']);
      expect(flow.map((g) => g.total), [
        t.current.masuk,
        t.current.terpakai,
        t.current.disisihkan,
        t.current.sisaKas
      ]);
      final byMember =
          await report.groupBy(admin, view, anchor, LihatPer.anggota);
      final byCat =
          await report.groupBy(admin, view, anchor, LihatPer.kategori);
      expect(sum(byMember.map((g) => g.total)), t.current.terpakai);
      expect(sum(byCat.map((g) => g.total)), t.current.terpakai);
    });
  }

  test('konsistensi hari + dayTransactions urut jam', () async {
    await add(TransactionType.outFlow, 20000, DateTime(2026, 11, 19, 15));
    await add(TransactionType.inFlow, 90000, DateTime(2026, 11, 19, 8));
    await add(TransactionType.outFlow, 5000, DateTime(2026, 11, 18, 23, 59));
    final d = DateTime(2026, 11, 19);
    expect(await report.buckets(admin, PeriodView.day, d), isEmpty);
    final tx = await report.dayTransactions(admin, d);
    expect(tx.map((t) => t.amount), [90000, 20000]);
    final t = await report.totals(admin, PeriodView.day, d);
    expect(t.current.terpakai, 20000);
    expect(t.previous.terpakai, 5000);
  });

  test('Tahun: 12 bucket berlabel, bucket mendatang tetap berisi tanggalnya',
      () async {
    await add(TransactionType.inFlow, 100, DateTime(2026, 3, 5));
    await add(TransactionType.outFlow, 40, DateTime(2026, 12, 25));
    final b = await report.buckets(admin, PeriodView.year, DateTime(2026, 6));
    expect(b.map((x) => x.label).join(' '), 'J F M A M J J A S O N D');
    expect(b[2].masuk, 100);
    expect(b[10].isFuture, isFalse); // Nov = bulan berjalan
    expect(b[11].isFuture, isTrue);
    // Review akhir: isFuture hanya penanda tampilan; transaksi bertanggal
    // Des tetap dihitung supaya Σ bar = total tahun.
    expect(b[11].terpakai, 40);
    expect(b[11].txCount, 1);
  });

  test('Bulan: Feb 2026 (28 hari) 4 bucket, Okt 2026 (31) 5 bucket', () async {
    final feb =
        await report.buckets(admin, PeriodView.month, DateTime(2026, 2));
    expect(feb.map((x) => x.label), ['Mg1', 'Mg2', 'Mg3', 'Mg4']);
    expect(feb.last.start, DateTime(2026, 2, 22));
    expect(feb.last.end, DateTime(2026, 3, 1));
    final okt =
        await report.buckets(admin, PeriodView.month, DateTime(2026, 10));
    expect(okt.length, 5);
    expect(okt[4].start, DateTime(2026, 10, 29));
    expect(okt[4].end, DateTime(2026, 11, 1));
    final leap =
        await report.buckets(admin, PeriodView.month, DateTime(2028, 2));
    expect(leap.length, 5); // 29 Feb sendirian
  });

  test('Bulan: batas blok 7/8, 28/29', () async {
    await add(TransactionType.outFlow, 1, DateTime(2026, 10, 7, 23, 59));
    await add(TransactionType.outFlow, 2, DateTime(2026, 10, 8));
    await add(TransactionType.outFlow, 4, DateTime(2026, 10, 28, 23, 59));
    await add(TransactionType.outFlow, 8, DateTime(2026, 10, 29));
    final b =
        await report.buckets(admin, PeriodView.month, DateTime(2026, 10, 15));
    expect(b.map((x) => x.terpakai), [1, 2, 0, 4, 8]);
    expect(b.every((x) => !x.isFuture), isTrue);
  });

  test('Bulan berjalan: bucket setelah sekarang isFuture, yang berjalan tidak',
      () async {
    final b = await report.buckets(admin, PeriodView.month, DateTime(2026, 11));
    // now = 19 Nov -> Mg3 (15-21) berjalan, Mg4 (22-28) mendatang.
    expect(b.map((x) => x.isFuture), [false, false, false, true, true]);
  });

  test('review akhir: transaksi bertanggal masa depan tetap di bucket-nya',
      () async {
    // now = 19 Nov; 25 Nov (Mg4) dan 30 Nov (Mg5) masih di masa depan.
    await add(TransactionType.inFlow, 1000, DateTime(2026, 11, 3, 9));
    await add(TransactionType.outFlow, 300, DateTime(2026, 11, 25, 9));
    await add(TransactionType.goalDeposit, 200, DateTime(2026, 11, 30, 9));
    for (final view in [PeriodView.year, PeriodView.month, PeriodView.week]) {
      final anchor = view == PeriodView.week
          ? DateTime(2026, 11, 25)
          : DateTime(2026, 11, 19);
      final b = await report.buckets(admin, view, anchor);
      final t = (await report.totals(admin, view, anchor)).current;
      double sum(double Function(PeriodBucket) f) =>
          b.fold(0.0, (a, x) => a + f(x));
      expect(sum((x) => x.masuk), t.masuk, reason: '$view masuk');
      expect(sum((x) => x.terpakai), t.terpakai, reason: '$view terpakai');
      expect(sum((x) => x.disisihkan), t.disisihkan, reason: '$view sisih');
      expect(sum((x) => x.balance), t.sisaKas, reason: '$view balance');
    }
    final m = await report.buckets(admin, PeriodView.month, DateTime(2026, 11));
    expect(m[3].isFuture, isTrue);
    expect((m[3].terpakai, m[3].txCount), (300.0, 1));
    expect(m[4].isFuture, isTrue);
    expect((m[4].disisihkan, m[4].txCount), (200.0, 1));
    expect(m.fold<int>(0, (n, x) => n + x.txCount), 3);
  });

  test('Minggu: ISO Sen-Min lintas bulan', () async {
    report = PeriodReport(reports, now: () => DateTime(2026, 12, 10));
    // 1 Des 2026 = Selasa; minggu 30 Nov - 6 Des.
    await add(TransactionType.outFlow, 5, DateTime(2026, 11, 30, 9));
    await add(TransactionType.outFlow, 7, DateTime(2026, 12, 6, 22));
    await add(TransactionType.outFlow, 100, DateTime(2026, 12, 7));
    final b =
        await report.buckets(admin, PeriodView.week, DateTime(2026, 12, 1));
    expect(b.map((x) => x.label),
        ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']);
    expect(b.first.start, DateTime(2026, 11, 30));
    expect(b.last.end, DateTime(2026, 12, 7));
    expect(b.first.terpakai, 5);
    expect(b.last.terpakai, 7);
    // Anchor hari Minggu masih minggu yang sama.
    final b2 =
        await report.buckets(admin, PeriodView.week, DateTime(2026, 12, 6));
    expect(b2.first.start, DateTime(2026, 11, 30));
    final t =
        await report.totals(admin, PeriodView.week, DateTime(2026, 12, 1));
    expect(t.current.terpakai, 12);
    expect(t.start, DateTime(2026, 11, 30));
  });

  test('previous: tahun/bulan/minggu/hari sebelumnya', () async {
    await add(TransactionType.outFlow, 10, DateTime(2025, 6, 1));
    await add(TransactionType.outFlow, 20, DateTime(2026, 10, 31, 23));
    await add(TransactionType.outFlow, 30, DateTime(2026, 11, 15)); // Minggu
    await add(TransactionType.outFlow, 40, DateTime(2026, 11, 18));
    final a = DateTime(2026, 11, 19);
    expect(
        (await report.totals(admin, PeriodView.year, a)).previous.terpakai, 10);
    expect((await report.totals(admin, PeriodView.month, a)).previous.terpakai,
        20);
    // minggu 16-22 Nov, sebelumnya 9-15 Nov
    expect(
        (await report.totals(admin, PeriodView.week, a)).previous.terpakai, 30);
    expect(
        (await report.totals(admin, PeriodView.day, a)).previous.terpakai, 40);
  });

  test('keranjang D-17: transfer dikecualikan, penarikan = masuk', () async {
    await add(TransactionType.inFlow, 100, DateTime(2026, 11, 2));
    await add(TransactionType.goalWithdrawal, 50, DateTime(2026, 11, 3));
    await add(TransactionType.outFlow, 30, DateTime(2026, 11, 4));
    await add(TransactionType.goalDeposit, 20, DateTime(2026, 11, 5));
    await add(TransactionType.transfer, 999, DateTime(2026, 11, 6));
    final t = await report.totals(admin, PeriodView.month, DateTime(2026, 11));
    expect(t.current.masuk, 150);
    expect(t.current.terpakai, 30);
    expect(t.current.disisihkan, 20);
    expect(t.current.sisaKas, 100);
    final s = await reports.summary(admin, DateTime(2026, 11));
    expect(t.current.sisaKas, s.sisaKas);
    final b = await report.buckets(admin, PeriodView.month, DateTime(2026, 11));
    expect(b[0].txCount, 4); // transfer tidak dihitung
    expect(b[0].balance, 100);
  });

  test('AccessPolicy anak + soft delete', () async {
    await add(TransactionType.outFlow, 10, DateTime(2026, 11, 2));
    await add(TransactionType.outFlow, 90, DateTime(2026, 11, 2),
        member: 'anak@example.com');
    final id = await repo.create(
      date: DateTime(2026, 11, 2),
      type: TransactionType.outFlow,
      amount: 500,
      memberEmail: 'anak@example.com',
      source: TransactionSource.manual,
    );
    await repo.softDelete(id, 'bapak@example.com', reasonCode: 'input_error');
    final t = await report.totals(anak, PeriodView.month, DateTime(2026, 11));
    expect(t.current.terpakai, 90);
    final a = await report.totals(admin, PeriodView.month, DateTime(2026, 11));
    expect(a.current.terpakai, 100);
    expect(await report.dayTransactions(anak, DateTime(2026, 11, 2)),
        hasLength(1));
  });
}
