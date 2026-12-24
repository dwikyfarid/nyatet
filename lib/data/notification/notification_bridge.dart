import 'package:flutter/services.dart';

/// Satu notifikasi yang ditangkap layanan Android dan menunggu dibaca.
class CapturedNotification {
  const CapturedNotification({
    required this.id,
    required this.packageName,
    required this.text,
    required this.postedAt,
  });

  final String id;
  final String packageName;

  /// Judul dan isi, dipisah baris baru. Dihapus dari HP setelah dibaca.
  final String text;
  final DateTime postedAt;
}

/// Jembatan ke `NotificationCaptureService` di Android.
abstract interface class NotificationBridge {
  /// Whether akses notifikasi Nyatet menyala di Pengaturan Android.
  Future<bool> hasAccess();

  /// Membuka layar akses notifikasi Android.
  Future<void> openSettings();

  /// Notifikasi yang belum di-[acknowledge], dari yang terlama.
  Future<List<CapturedNotification>> pending();

  /// Hapus notifikasi yang sudah dibaca dari HP.
  Future<void> acknowledge(List<String> ids);

  /// Paket yang boleh ditangkap; paket lain dibuang di HP.
  Future<void> setTargets(Set<String> packages);

  /// Panggil [listener] saat ada tangkapan baru selama aplikasi terbuka.
  void onCaptured(void Function()? listener);
}

class MethodChannelNotificationBridge implements NotificationBridge {
  const MethodChannelNotificationBridge();

  static const MethodChannel channel = MethodChannel('nyatet/notifications');

  @override
  Future<bool> hasAccess() async =>
      await channel.invokeMethod<bool>('hasAccess') ?? false;

  @override
  Future<void> openSettings() => channel.invokeMethod<void>('openSettings');

  @override
  Future<List<CapturedNotification>> pending() async {
    final rows =
        await channel.invokeListMethod<Map<Object?, Object?>>('pending') ??
            const [];
    return [
      for (final r in rows)
        CapturedNotification(
          id: r['id']! as String,
          packageName: r['package']! as String,
          text: r['text']! as String,
          postedAt: DateTime.fromMillisecondsSinceEpoch(
            r['postedAt']! as int,
            isUtc: true,
          ),
        ),
    ];
  }

  @override
  Future<void> acknowledge(List<String> ids) =>
      channel.invokeMethod<void>('acknowledge', {'ids': ids});

  @override
  Future<void> setTargets(Set<String> packages) =>
      channel.invokeMethod<void>('setTargets', {
        'packages': [...packages]
      });

  @override
  void onCaptured(void Function()? listener) =>
      channel.setMethodCallHandler(listener == null
          ? null
          : (call) async {
              if (call.method == 'captured') listener();
            });
}

/// Web dan platform tanpa akses notifikasi: selalu mati.
class NoNotificationBridge implements NotificationBridge {
  const NoNotificationBridge();

  @override
  Future<bool> hasAccess() async => false;
  @override
  Future<void> openSettings() async {}
  @override
  Future<List<CapturedNotification>> pending() async => const [];
  @override
  Future<void> acknowledge(List<String> ids) async {}
  @override
  Future<void> setTargets(Set<String> packages) async {}
  @override
  void onCaptured(void Function()? listener) {}
}
