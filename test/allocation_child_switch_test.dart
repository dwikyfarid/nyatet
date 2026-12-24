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

Finder get _atur => find.byKey(const Key('atur-gelas'));
Finder get _navLabel => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.byType(NavigationDestination));
Finder _nav(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  setUpScreenHarness();

  testWidgetsScaled('anak + nonaktif: tanpa tombol Atur & kartu Alokasi',
      (t, s) async {
    final h =
        await pumpScreen(t, const HomeShell(), textScale: s, session: _anak);
    expect(_atur, findsNothing);
    // Menu bawah tetap 4 tujuan tema air untuk semua role.
    expect(_navLabel, findsNWidgets(4));
    expect(find.text('Alokasi perlu perhatian'), findsNothing);

    for (final (label, tab) in const [
      ('Transaksi', 1),
      ('Laporan', 2),
      ('Wishlist', 3),
    ]) {
      await t.tap(_nav(label));
      await settleScreen(t, h);
      expect(h.container.read(homeTabProvider), tab);
      expect(
          t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
          // Slot ketiga menu = tombol Catat, bukan tab.
          tab < 2 ? tab : tab + 1);
    }
  });

  testWidgetsScaled('anak + aktif: tombol Atur membuka Atur gelas',
      (t, s) async {
    final h = await pumpScreen(t, const HomeShell(),
        textScale: s, session: _anak, seedExtra: _syncedOn);
    expect(_atur, findsOneWidget);
    expect(find.text('Alokasi perlu perhatian'), findsOneWidget);
    await t.tap(_atur);
    await settleScreen(t, h);
    expect(find.text('Atur gelas'), findsOneWidget);
  });

  testWidgetsScaled('admin selalu melihat tombol Atur', (t, s) async {
    await pumpScreen(t, const HomeShell(), textScale: s, session: _bapak);
    expect(_atur, findsOneWidget);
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
