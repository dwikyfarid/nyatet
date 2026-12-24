import 'dart:ui' show AppLifecycleState;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/data/notification/notification_bridge.dart';
import 'package:nyatet/data/onboarding/onboarding_store.dart';
import 'package:nyatet/ui/providers.dart';
import 'package:nyatet/ui/screens/cockpit_screen.dart';
import 'package:nyatet/ui/widgets/notification_reader.dart';

import 'helpers/screen_harness.dart';

/// Sisi Android tiruan di balik channel asli.
class _FakeAndroid {
  final rows = <Map<String, Object?>>[];
  final calls = <String>[];
  bool access = false;

  Future<Object?> handle(MethodCall call) async {
    calls.add(call.method);
    switch (call.method) {
      case 'hasAccess':
        return access;
      case 'pending':
        return [...rows];
      case 'acknowledge':
        final ids = (call.arguments as Map)['ids'] as List;
        rows.removeWhere((r) => ids.contains(r['id']));
    }
    return null;
  }

  void post(String id, String text) => rows.add({
        'id': id,
        'package': 'com.gojek.gopay',
        'text': text,
        'postedAt': DateTime(2026, 11, 28, 9).millisecondsSinceEpoch,
      });
}

void main() {
  setUpScreenHarness();
  const channel = MethodChannelNotificationBridge.channel;
  late _FakeAndroid android;

  setUp(() {
    android = _FakeAndroid();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, android.handle);
  });
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));

  Future<HarnessHandle> open(WidgetTester t) => pumpScreen(
        t,
        const NotificationReader(child: CockpitScreen()),
        seed: false,
        overrides: [
          notificationBridgeProvider
              .overrideWithValue(const MethodChannelNotificationBridge()),
        ],
      );

  testWidgets('notifikasi saat app tertutup muncul di Beranda', (t) async {
    android.post('a', 'Pembayaran Rp24.000 ke Kopi berhasil');
    final h = await open(t);
    await settleScreen(t, h);
    expect(find.text('Rp 24.000'), findsOneWidget);
    expect(find.textContaining('Kopi'), findsOneWidget);
    expect(android.rows, isEmpty);
  });

  testWidgets('notifikasi baru saat app terbuka langsung muncul', (t) async {
    final h = await open(t);
    await settleScreen(t, h);
    android.post('b', 'Kamu menerima Rp50.000 dari Ani');
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(const MethodCall('captured')),
            (_) {});
    await settleScreen(t, h);
    // Uang masuk dibedakan dengan panah.
    expect(find.text('▲ Rp 50.000'), findsOneWidget);
  });

  testWidgets('kembali ke app membaca yang masuk di latar', (t) async {
    final h = await open(t);
    await settleScreen(t, h);
    android.post('c', 'Pembayaran Rp31.000 ke Kopi berhasil');
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await settleScreen(t, h);
    expect(find.text('Rp 31.000'), findsOneWidget);
  });

  test('status izin membaca izin Android yang sebenarnya', () async {
    const bridge = MethodChannelNotificationBridge();
    final probe = LocalOnboardingProbe(notificationAccess: bridge.hasAccess);
    expect(await probe.hasNotificationAccess(), isFalse);
    android.access = true;
    expect(await probe.hasNotificationAccess(), isTrue);
  });
}
