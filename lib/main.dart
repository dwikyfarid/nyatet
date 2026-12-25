import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry, kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Pengganti yang disarankan (package:material_ui) belum tersedia di SDK ini,
// jadi import Flutter Material tetap dipakai.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'data/notification/notification_bridge.dart';
import 'data/remote/web_sign_in_return.dart';
import 'data/sync/sync_scheduler.dart';
import 'home_shell.dart';
import 'ui/onboarding/household_setup_screen.dart';
import 'ui/onboarding/onboarding_flow.dart';
import 'ui/onboarding/sign_in_step.dart' show signInFailureMessage;
import 'ui/onboarding/step_screens.dart';
import 'ui/v2/tokens.dart';
import 'ui/providers.dart';
import 'ui/widgets/notification_reader.dart';
import 'ui/widgets/update_dialog.dart';

/// Titik masuk default = build `sideload` (memuat cek update, REL-03).
/// Build Play memakai `lib/main_play.dart` yang mematikan fitur ini (REL-04).
/// Entrypoint default (dipakai `flutter run` dan build tanpa `-t`).
/// Build Play WAJIB memakai `-t lib/main_play.dart`; lihat tooling/build_all.sh.
/// Versi web: tanpa cek update APK (tidak relevan di browser).
Future<void> main() => kIsWeb
    ? bootstrap(enableUpdateChecker: false, distribution: 'web')
    : bootstrap(enableUpdateChecker: true);

Future<void> bootstrap({
  required bool enableUpdateChecker,
  String distribution = 'sideload',
  bool autoCapture = false,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  // D-38/REL-04: penanda build supaya QA bisa membuktikan APK mana yang
  // terpasang (logcat: "Nyatet distribution=play").
  debugPrint('Nyatet distribution=$distribution '
      'updateChecker=$enableUpdateChecker autoCapture=$autoCapture');
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Fredoka', 'Nunito']) {
      yield LicenseEntryWithLineBreaks(
        [font],
        await rootBundle.loadString('assets/fonts/OFL-$font.txt'),
      );
    }
  });
  final container = ProviderContainer(
    overrides: [
      updateEnabledProvider.overrideWithValue(enableUpdateChecker),
      autoCaptureAvailableProvider.overrideWithValue(autoCapture),
      if (autoCapture)
        notificationBridgeProvider
            .overrideWithValue(const MethodChannelNotificationBridge()),
      householdSetupScreenProvider
          .overrideWithValue(const HouseholdSetupScreen()),
    ],
  );
  // Kategori awal supaya pemilihan kategori bisa dipakai offline (F6/F7).
  await container.read(databaseProvider).seedDefaultCategories();
  // Web: kembali dari halaman Google → selesaikan sesi sebelum gerbang dibaca.
  final webSignInError = kIsWeb
      ? await completeWebSignInIfReturning(container.read(neonAuthProvider))
      : null;
  // WorkManager hanya ada di Android.
  if (!kIsWeb) unawaited(registerBackgroundSync());
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: NyatetApp(
        startupMessage: webSignInError == null
            ? null
            : signInFailureMessage(webSignInError),
      ),
    ),
  );
}

class NyatetApp extends ConsumerStatefulWidget {
  const NyatetApp({super.key, this.startupMessage});

  /// Pesan yang ditampilkan sekali setelah app terbuka (mis. gagal masuk web).
  final String? startupMessage;

  @override
  ConsumerState<NyatetApp> createState() => _NyatetAppState();
}

class _NyatetAppState extends ConsumerState<NyatetApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) _connectivitySub = registerConnectivityTrigger();
    final startup = widget.startupMessage;
    if (startup != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _messengerKey
          .currentState
          ?.showSnackBar(SnackBar(content: Text(startup))));
    }
    // REL-03: cek otomatis maks 1×/24 jam, tidak memblokir UI. Build `play`
    // tidak pernah membaca layanan update.
    if (ref.read(updateEnabledProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoCheckUpdate());
    }
  }

  Future<void> _autoCheckUpdate() async {
    final service = ref.read(updateServiceProvider);
    final result = await service.autoCheckIfDue();
    final release = result?.release;
    if (release == null || result?.hasUpdate != true) return;
    final context = _navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    await showUpdateDialog(
      context,
      service: service,
      release: release,
      onBusyChanged: () {},
      onFinished: (install) async {
        _messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(install.message)),
        );
      },
    );
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nyatet',
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      // Dompet Pribadi memakai palet pilihan pengguna (default ungu).
      theme: ref.watch(privateWalletProvider)
          ? NyatetTheme.private(ref.watch(walletPaletteProvider))
          : NyatetTheme.light(),
      // Web: layar lebar tetap tampil selebar HP supaya tata letak sama.
      builder: kIsWeb
          ? (context, child) => ColoredBox(
                color: const Color(0xFFE9ECEF),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: child,
                  ),
                ),
              )
          : null,
      // Jalur tol: masuk → keluarga → izin notifikasi → tutorial → app.
      home: const NotificationReader(
        child: OnboardingFlow(child: _Shell()),
      ),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(child: HomeShell()),
    );
  }
}
