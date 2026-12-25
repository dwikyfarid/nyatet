// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_links.dart';
import '../../data/database/app_database.dart' show TransactionType;
import '../../domain/onboarding/onboarding_step.dart';
import '../../update/update_models.dart';
import '../../update/update_service.dart';
import '../format.dart';
import '../legal_links.dart';
import '../onboarding/invite_member.dart';
import '../onboarding/onboarding_flow.dart';
import '../onboarding/step_screens.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
import '../v2/tokens.dart';
import '../widgets/quick_record.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/update_dialog.dart';
import 'budget_screen.dart';
import 'delete_reasons_screen.dart';
import 'kamus_screen.dart';

/// Pengaturan (REL-03). Baris cek update hanya dirender pada build
/// `sideload`; build `play` tidak pernah membaca layanan update sama sekali.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  UpdateCheckResult? _result;
  DateTime? _lastChecked;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (ref.read(updateEnabledProvider)) {
      _loadLastChecked();
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoCheck());
    }
  }

  Future<void> _loadLastChecked() async {
    final service = ref.read(updateServiceProvider);
    final at = await service.lastCheckedAt();
    if (!mounted) return;
    setState(() => _lastChecked = at);
  }

  /// Cek otomatis: tidak memblokir UI, tidak jalan saat offline.
  Future<void> _autoCheck() async {
    final service = ref.read(updateServiceProvider);
    final result = await service.autoCheckIfDue();
    if (!mounted || result == null) return;
    setState(() {
      _result = result;
      _lastChecked = result.checkedAt;
    });
    if (result.hasUpdate) {
      await _showUpdate(service, result.release!);
    }
  }

  Future<void> _checkNow(BuildContext context) async {
    if (_busy) return;
    final recorder = QuickRecorder.of(context);
    setState(() => _busy = true);
    final service = ref.read(updateServiceProvider);
    final result = await service.check();
    if (!mounted) return;
    setState(() {
      _result = result;
      _lastChecked = result.checkedAt;
      _busy = false;
    });
    // Menekan tombol harus selalu memberi jawaban.
    if (result.hasUpdate) {
      await _showUpdate(service, result.release!);
    } else if (result.status == UpdateStatus.upToDate) {
      recorder.hint('Sudah versi terbaru');
    } else {
      recorder.warn(result.message ?? 'Tidak bisa cek pembaruan');
    }
  }

  Future<void> _showUpdate(UpdateService service, ReleaseInfo release) async {
    if (!mounted) return;
    await showUpdateDialog(
      context,
      service: service,
      release: release,
      onBusyChanged: () {
        if (mounted) setState(() => _busy = !_busy);
      },
      onFinished: (InstallResult result) async {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message)),
        );
      },
    );
  }

  /// Hasil cek terakhir di ujung kanan baris "Cek pembaruan".
  String get _updateLabel => switch (_result?.status) {
        UpdateStatus.upToDate => 'Terbaru',
        UpdateStatus.failed || UpdateStatus.offline => 'Gagal, coba lagi',
        _ => _lastChecked == null
            ? 'Belum pernah'
            : 'Dicek ${formatTanggalWaktu(_lastChecked!)}',
      };

  Future<void> _setChildAccess(BuildContext context, bool value) async {
    final recorder = QuickRecorder.of(context);
    try {
      await ref.read(showAllocationToChildProvider.notifier).set(value);
    } catch (e) {
      recorder.warn('Gagal menyimpan: $e');
    }
  }

  Future<void> _openNotifications() async {
    final ctrl = ref.read(onboardingStatusProvider.notifier);
    await ref.read(openNotificationSettingsProvider)();
    await ctrl.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final gate = ref.watch(onboardingGateEnabledProvider);
    final status = gate ? ref.watch(onboardingStatusProvider).value : null;
    final glasses = ref
        .watch(categoriesProvider)
        .value
        ?.where((c) => c.type == TransactionType.outFlow && c.isActive);
    final members = ref.watch(memberNamesProvider).value?.length ?? 0;
    final palette = ref.watch(walletPaletteProvider);

    return TetesPage(
      body: Builder(
        builder: (context) {
          void open(Widget screen) =>
              Navigator.of(context).push(tetesRoute<void>(context, screen));
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              SkyHeader(
                title: SkyHeader.heading('Pengaturan'),
                child: Text(
                  [
                    if (session.name.isNotEmpty) session.name,
                    session.isAdmin ? 'Admin keluarga' : 'Anggota keluarga',
                  ].join('\n'),
                  style: TetesStyle.body(16, heavy: true, color: Colors.white),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Keluarga', style: TetesStyle.title(18)),
                    // F2: undang anggota lewat kode (backend Neon, admin).
                    if (session.isAdmin &&
                        gate &&
                        ref.watch(neonBackendEnabledProvider))
                      TetesRow(
                        label: 'Undang anggota',
                        value: members == 0 ? null : '$members orang',
                        onTap: () => open(const InviteScreen()),
                      ),
                    if (session.isAdmin)
                      TetesRow(
                        label: 'Kelola gelas',
                        value:
                            glasses == null ? null : '${glasses.length} gelas',
                        onTap: () => open(const BudgetScreen()),
                      ),
                    // Hanya admin yang boleh mengubah; anak melihatnya mati.
                    DecoratedBox(
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: TetesStyle.line, width: 2),
                        ),
                      ),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Anak bisa lihat isi gelas',
                          style: TetesStyle.body(16,
                              heavy: true, color: TetesStyle.ink),
                        ),
                        value: ref.watch(showAllocationToChildProvider).value ??
                            false,
                        activeColor: Colors.white,
                        activeTrackColor: SkyColors.of(context).deep,
                        onChanged: session.isAdmin
                            ? (v) => _setChildAccess(context, v)
                            : null,
                      ),
                    ),
                    if (session.isAdmin)
                      TetesRow(
                        label: 'Alasan hapus',
                        onTap: () => open(const DeleteReasonsScreen()),
                      ),
                    const SizedBox(height: 24),
                    Text('Aplikasi', style: TetesStyle.title(18)),
                    TetesRow(
                      label: 'Kamus Tetes',
                      onTap: () => open(const KamusScreen()),
                    ),
                    if (status != null && status.captureAvailable)
                      TetesRow(
                        label: 'Catat otomatis',
                        value: autoCaptureOff(status) ? 'Mati' : 'Aktif',
                        onTap: _openNotifications,
                      ),
                    TetesRow(
                      key: const Key('warna-pribadi'),
                      label: 'Warna dompet pribadi',
                      leading: _Dot(palette.primary),
                      value: palette.label,
                      onTap: () => _pickPalette(context),
                    ),
                    if (ref.watch(updateEnabledProvider))
                      TetesRow(
                        label: 'Cek pembaruan',
                        value: _updateLabel,
                        trailing: _busy
                            ? const SizedBox.square(
                                dimension: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 3),
                              )
                            : null,
                        onTap: _busy ? null : () => _checkNow(context),
                      ),
                    TetesRow(
                      label: 'Versi aplikasi',
                      value: switch (ref.watch(installedVersionProvider)) {
                        AsyncData(:final value) => value.label,
                        AsyncError() => 'Tidak bisa dibaca',
                        _ => '',
                      },
                    ),
                    // F9/F12: URL kosong = baris mati dengan alasannya.
                    const _LegalRow(
                      title: 'Kebijakan privasi',
                      url: AppLinks.privacyPolicy,
                    ),
                    const _LegalRow(
                      title: 'Hapus data akun',
                      url: AppLinks.deleteData,
                      danger: true,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Palet dompet Pribadi (per HP).
Future<void> _pickPalette(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Consumer(
          builder: (context, ref, _) => Padding(
            key: const Key('wallet-palette'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Warna dompet pribadi', style: TetesStyle.title(21)),
                for (final p in WalletPalette.values)
                  Semantics(
                    selected: ref.watch(walletPaletteProvider) == p,
                    child: TetesRow(
                      label: p.label,
                      leading: _Dot(p.primary),
                      trailing: SizedBox.square(
                        dimension: 24,
                        child: ref.watch(walletPaletteProvider) == p
                            ? const Icon(Icons.check_rounded)
                            : null,
                      ),
                      onTap: () {
                        ref.read(walletPaletteProvider.notifier).set(p);
                        Navigator.of(context).pop();
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

/// Satu baris tautan legal (D-45). URL kosong = baris mati dengan alasan;
/// URL terisi membuka browser lewat intent ACTION_VIEW.
class _LegalRow extends ConsumerWidget {
  const _LegalRow({
    required this.title,
    required this.url,
    this.danger = false,
  });

  final String title;
  final String url;
  final bool danger;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = LegalLinkState.resolve(url);
    return TetesRow(
      label: title,
      labelColor: !state.enabled
          ? TetesStyle.grey
          : danger
              ? NyatetTokens.of(context).redText
              : null,
      value: state.enabled ? null : (state.reason ?? 'Halaman belum terbit'),
      trailing: state.enabled ? const Icon(Icons.open_in_new) : null,
      onTap: !state.enabled
          ? null
          : () async {
              final recorder = QuickRecorder.of(context);
              final opened =
                  await ref.read(legalLauncherProvider)(Uri.parse(url.trim()));
              if (!opened) recorder.warn('Tidak bisa membuka browser');
            },
    );
  }
}
