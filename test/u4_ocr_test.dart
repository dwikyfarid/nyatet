// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/quick_add_screen.dart';
import 'package:nyatet/ui/widgets/receipt_thumbnail.dart';

void main() {
  testWidgets('U4: Catat punya chip "Foto nota" → pilih Kamera/Galeri',
      (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.seedDefaultCategories();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: QuickAddScreen()),
      ),
    );
    await tester.pump();
    final chip = find.byKey(const Key('catat-foto-nota'));
    expect(chip, findsOneWidget);
    expect(find.text('Foto nota'), findsOneWidget);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('Kamera'), findsOneWidget);
    expect(find.text('Galeri'), findsOneWidget);
  });

  testWidgets('U4: thumbnail nota lokal → ketuk = layar penuh', (tester) async {
    final dir = Directory.systemTemp.createTempSync('nota');
    addTearDown(() => dir.deleteSync(recursive: true));
    // PNG 1×1 transparan.
    final png = File('${dir.path}/nota.png')
      ..writeAsBytesSync(const [
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, //
        0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00,
        0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63,
        0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4,
        0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60,
        0x82,
      ]);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ReceiptThumbnail(source: png.path)),
    ));
    expect(find.text('Nota terlampir'), findsOneWidget);
    await tester.tap(find.byKey(const Key('receipt-thumbnail')));
    await tester.pumpAndSettle();
    expect(find.byType(ReceiptFullScreen), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('U4: foto nota tidak ada di perangkat → teks saja, tanpa ketuk',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: ReceiptThumbnail(source: '/tidak/ada.jpg')),
    ));
    expect(find.text('Nota terlampir'), findsOneWidget);
    expect(find.byKey(const Key('receipt-thumbnail')), findsNothing);
  });
}
