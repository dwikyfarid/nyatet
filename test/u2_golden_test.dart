// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/data/seed/dev_seeder.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/cockpit_screen.dart';
import 'package:nyatet/ui/v2/tokens.dart';
import 'package:nyatet/ui/widgets/transaction_detail.dart';

Future<void> _font() async {
  final f = File('test/fonts/Roboto-Regular.ttf');
  if (!f.existsSync()) return;
  final loader = FontLoader('Roboto')
    ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_font);

  testWidgets(
    'U2 beranda 360dp light',
    skip: Platform.isLinux,
    (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 760 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final db = AppDatabase.memory();
      addTearDown(db.close);
      await DevSeeder(db).seedTransactions();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: NyatetTheme.light(),
            home: const Scaffold(body: CockpitScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(CockpitScreen),
        matchesGoldenFile('goldens/u2_beranda_light.png'),
      );
    },
  );

  testWidgets(
    'U2 detail transaksi 360dp light',
    skip: Platform.isLinux,
    (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 760 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final db = AppDatabase.memory();
      addTearDown(db.close);
      await DevSeeder(db).seedTransactions();
      final txn = (await db.select(db.transactions).get()).first;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: NyatetTheme.light(),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => Builder(
                  builder: (ctx) => ElevatedButton(
                    onPressed: () => showTransactionDetail(ctx, ref, txn),
                    child: const Text('buka detail'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('buka detail'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/u2_detail_light.png'),
      );
    },
  );
}
