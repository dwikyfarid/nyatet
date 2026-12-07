// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/database/app_database.dart';
import 'package:nyatet/domain/pocket/family_settings_repository.dart';
import 'package:nyatet/home_shell.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/settings_screen.dart';

import 'helpers/screen_harness.dart';

const _anak = Session(email: 'anak@example.com', role: 'member', name: 'Anak');
const _bapak = Session(email: 'bapak@example.com', role: 'admin');
const _on = {ShowAllocationToChildNotifier.prefsKey: true};

/// Saklar tersinkron (family_settings) dalam keadaan aktif.
Future<void> _syncedOn(AppDatabase db) =>
    FamilySettingsRepository(db).save(showPocketsToMembers: true);

Finder get _navAlokasi => find.descendant(
    of: find.byType(NavigationBar), matching: find.text('Alokasi'));
Finder get _navLabel => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.byType(NavigationDestination));

void main() {
  setUpScreenHarness();

  testWidgetsScaled('anak + nonaktif: tanpa tab & kartu Alokasi', (t, s) async {
    final h =
        await pumpScreen(t, const HomeShell(), textScale: s, session: _anak);
    expect(_navAlokasi, findsNothing);
    expect(_navLabel, findsNWidgets(3));
    expect(find.text('Alokasi perlu perhatian'), findsNothing);

    // Transaksi & Tujuan tetap mendarat di layar yang benar.
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Transaksi')));
    await settleScreen(t, h);
    expect(h.container.read(homeTabProvider), 1);
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Tujuan')));
    await settleScreen(t, h);
    expect(h.container.read(homeTabProvider), 3);
    final nav = t.widget<NavigationBar>(find.byType(NavigationBar));
    expect(nav.selectedIndex, 2);

    // Lompatan ke tab Alokasi jatuh ke Beranda.
    h.container.read(homeTabProvider.notifier).state = 2;
    await settleScreen(t, h);
    expect(
        t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);
    expect(find.text('Sisa kas'), findsWidgets);
  });

  testWidgetsScaled('anak + aktif: Alokasi tampil', (t, s) async {
    final h = await pumpScreen(t, const HomeShell(),
        textScale: s, session: _anak, seedExtra: _syncedOn);
    expect(_navAlokasi, findsOneWidget);
    expect(find.text('Alokasi perlu perhatian'), findsOneWidget);
    await t.tap(_navAlokasi);
    await settleScreen(t, h);
    expect(h.container.read(homeTabProvider), 2);
  });

  testWidgetsScaled('admin selalu melihat Alokasi', (t, s) async {
    await pumpScreen(t, const HomeShell(), textScale: s, session: _bapak);
    expect(_navAlokasi, findsOneWidget);
    expect(find.text('Alokasi perlu perhatian'), findsOneWidget);
  });

  testWidgetsScaled('Pengaturan: admin menyalakan & tersimpan', (t, s) async {
    final h = await pumpScreen(t, const SettingsScreen(),
        textScale: s, session: _bapak);
    final tile = find.widgetWithText(
        SwitchListTile, 'Tampilkan alokasi & saldo kantong untuk anak');
    expect(tile, findsOneWidget);
    expect(t.widget<SwitchListTile>(tile).value, isFalse);
    await t.tap(tile);
    await settleScreen(t, h);
    expect(t.widget<SwitchListTile>(tile).value, isTrue);
    // Tersimpan di setelan keluarga yang ikut sinkron, bukan per HP.
    final settings = FamilySettingsRepository(h.db);
    expect(await t.runAsync(settings.showPocketsToMembers), isTrue);
    final queue = await t.runAsync(h.db.pendingSyncBatch);
    expect(
      queue!.where((q) =>
          q.targetTable == 'family_settings' &&
          q.rowId == FamilySettingsRepository.showPocketsToMembersKey),
      isNotEmpty,
    );

    // Pump ulang dengan nilai tersimpan di DB.
    await pumpScreen(t, const SettingsScreen(),
        textScale: s, session: _bapak, seedExtra: _syncedOn);
    expect(t.widget<SwitchListTile>(tile).value, isTrue);
  });

  testWidgets('saklar lama di HP dipindah sekali ke setelan keluarga',
      (t) async {
    final h = await pumpScreen(t, const SettingsScreen(),
        session: _bapak, prefs: _on);
    final tile = find.widgetWithText(
        SwitchListTile, 'Tampilkan alokasi & saldo kantong untuk anak');
    expect(t.widget<SwitchListTile>(tile).value, isTrue);
    expect(
      await t.runAsync(FamilySettingsRepository(h.db).showPocketsToMembers),
      isTrue,
    );
  });

  testWidgets('setelan keluarga menang atas saklar lama di HP', (t) async {
    await pumpScreen(t, const SettingsScreen(),
        session: _bapak,
        prefs: _on,
        seedExtra: (db) =>
            FamilySettingsRepository(db).save(showPocketsToMembers: false));
    final tile = find.widgetWithText(
        SwitchListTile, 'Tampilkan alokasi & saldo kantong untuk anak');
    expect(t.widget<SwitchListTile>(tile).value, isFalse);
  });

  testWidgetsScaled('Pengaturan: anak melihat saklar nonaktif', (t, s) async {
    final h = await pumpScreen(t, const SettingsScreen(),
        textScale: s, session: _anak);
    final tile = find.widgetWithText(
        SwitchListTile, 'Tampilkan alokasi & saldo kantong untuk anak');
    expect(t.widget<SwitchListTile>(tile).onChanged, isNull);
    await t.tap(tile, warnIfMissed: false);
    await settleScreen(t, h);
    expect(t.widget<SwitchListTile>(tile).value, isFalse);
  });
}
