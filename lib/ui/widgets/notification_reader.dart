import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/notification/notification_bridge.dart';
import '../providers.dart';

/// Membaca notifikasi tangkapan menjadi draf: saat app dibuka, saat kembali
/// ke app, dan saat ada yang baru ketika app sedang terbuka.
class NotificationReader extends ConsumerStatefulWidget {
  const NotificationReader({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NotificationReader> createState() => _NotificationReaderState();
}

class _NotificationReaderState extends ConsumerState<NotificationReader> {
  late final NotificationBridge _bridge;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _bridge = ref.read(notificationBridgeProvider)..onCaptured(_read);
    _lifecycle = AppLifecycleListener(onResume: _read);
    _read();
  }

  Future<void> _read() async {
    try {
      final read = await ref.read(notificationCaptureProvider).drain();
      if (read > 0 && mounted) ref.refreshMoneyProviders();
    } on Object catch (e) {
      // Tangkapan belum dihapus dari HP, jadi dicoba lagi saat app dibuka.
      debugPrint('Nyatet notifikasi gagal dibaca: ${e.runtimeType}');
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _bridge.onCaptured(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
