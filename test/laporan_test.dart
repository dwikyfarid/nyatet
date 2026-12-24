// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/dashboard_screen.dart';
import 'package:nyatet/ui/screens/laporan_screen.dart';

import 'helpers/screen_harness.dart';

void main() {
  setUpScreenHarness();

  testWidgetsScaled('Laporan: 3 angka, 4 gelas bulan, keluar per gelas',
      (t, s) async {
    final h = await pumpScreen(t, const LaporanScreen(), textScale: s);
    final d =
        await t.runAsync(() => h.container.read(laporanDataProvider.future));
    expect(d!.months, hasLength(4));
    expect(d.months.last.month, DateTime(2026, 11));
    expect(d.months.first.month, DateTime(2026, 8));
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Keluar'), findsOneWidget);
    expect(find.text('Ditimba'), findsOneWidget);
    expect(find.text('Keluar per gelas'), findsOneWidget);
    // Total batang = Keluar bulan ini (D-16).
    expect(d.perGelas.fold<double>(0, (a, g) => a + g.total),
        closeTo(d.summary.terpakai, 0.01));
  });

  testWidgets('Laporan: ketuk Keluar → Transaksi terfilter', (t) async {
    final h = await pumpScreen(t, const LaporanScreen());
    await t.tap(find.byKey(const Key('laporan-keluar')));
    await settleScreen(t, h);
    expect(h.container.read(txTypeFilterProvider), TransactionType.outFlow);
    expect(h.container.read(homeTabProvider), 1);
  });

  testWidgets('Laporan: ikon rincian membuka Dashboard periode', (t) async {
    final h = await pumpScreen(t, const LaporanScreen());
    await t.ensureVisible(find.byKey(const Key('laporan-rincian')));
    await settleScreen(t, h);
    await t.tap(find.byKey(const Key('laporan-rincian')));
    await settleScreen(t, h);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });
}
