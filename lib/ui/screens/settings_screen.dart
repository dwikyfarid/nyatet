// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_links.dart';
import '../legal_links.dart';
import '../onboarding/invite_member.dart';
import '../onboarding/onboarding_flow.dart';
import '../../update/update_models.dart';
import '../../update/update_service.dart';
import '../providers.dart';
import '../v2/tokens.dart';
import '../widgets/update_dialog.dart';
import 'delete_reasons_screen.dart';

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

  Future<void> _checkNow() async {
    if (_busy) return;
    setState(() => _busy = true);
    final service = ref.read(updateServiceProvider);
    final result = await service.check();
    if (!mounted) return;
    setState(() {
      _result = result;
      _lastChecked = result.checkedAt;
      _busy = false;
    });
    if (result.hasUpdate) {
      await _showUpdate(service, result.release!);
    } else if (result.status == UpdateStatus.upToDate) {
      // UX: menekan tombol harus selalu memberi jawaban, termasuk saat
      // hasilnya "tidak ada versi baru".
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Diperiksa ${_clock(result.checkedAt)} — sudah versi terbaru',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message ?? 'Tidak bisa cek update')),
      );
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

  String _clock(DateTime at) {
    final local = at.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}';
  }

  String _timeLabel(DateTime? at) {
    if (at == null) return 'Belum pernah';
    final local = at.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final updateEnabled = ref.watch(updateEnabledProvider);
    final installed = ref.watch(installedVersionProvider);
    final result = _result;
    final failure = result != null &&
        (result.status == UpdateStatus.failed ||
            result.status == UpdateStatus.offline);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          installed.when(
            loading: () => const ListTile(
              title: Text('Versi aplikasi'),
              subtitle: Text('Memuat…'),
            ),
            error: (_, __) => const ListTile(
              title: Text('Versi aplikasi'),
              subtitle: Text('Tidak bisa dibaca'),
            ),
            data: (v) => ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Versi aplikasi'),
              subtitle: Text(v.label),
            ),
          ),
          const Divider(),
          // Hanya admin yang boleh mengubah; anak melihatnya nonaktif.
          SwitchListTile(
            secondary: const Icon(Icons.donut_small_outlined),
            title: const Text('Tampilkan alokasi & saldo kantong untuk anak'),
            value: ref.watch(showAllocationToChildProvider).value ?? false,
            onChanged: ref.watch(sessionProvider).isAdmin
                ? (v) async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await ref
                          .read(showAllocationToChildProvider.notifier)
                          .set(v);
                    } catch (e) {
                      messenger.showSnackBar(
                        SnackBar(content: Text('Gagal menyimpan saklar: $e')),
                      );
                    }
                  }
                : null,
          ),
          // F2: undang anggota lewat kode (backend Neon, admin saja).
          if (ref.watch(sessionProvider).isAdmin &&
              ref.watch(neonBackendEnabledProvider) &&
              ref.watch(onboardingGateEnabledProvider))
            const InviteMemberTile(),
          if (ref.watch(sessionProvider).isAdmin)
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Alasan hapus'),
              subtitle: const Text('Rekap transaksi yang dihapus'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DeleteReasonsScreen(),
                ),
              ),
            ),
          const Divider(),
          // F9/F12: tautan kebijakan privasi & hapus data. URL dari satu
          // konstanta; dibuka lewat intent ACTION_VIEW ke browser. Kalau URL
          // belum diisi, baris nonaktif dan alasannya ditulis (bukan halaman
          // kosong).
          _LegalRow(
            icon: Icons.privacy_tip_outlined,
            title: 'Kebijakan privasi',
            url: AppLinks.privacyPolicy,
          ),
          _LegalRow(
            icon: Icons.delete_forever_outlined,
            title: 'Hapus data akun',
            url: AppLinks.deleteData,
          ),
          if (updateEnabled) ...[
            const Divider(),
            ListTile(
              leading: const Icon(Icons.system_update_alt),
              title: const Text('Cek update sekarang'),
              subtitle: Text('Terakhir dicek: ${_timeLabel(_lastChecked)}'),
              trailing: _busy
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.chevron_right),
              onTap: _busy ? null : _checkNow,
            ),
            if (failure)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Card(
                  child: ListTile(
                    leading: const Icon(Icons.cloud_off),
                    title: Text(result.message ?? 'Tidak bisa cek update'),
                    trailing: TextButton(
                      onPressed: _busy ? null : _checkNow,
                      child: const Text('Coba lagi'),
                    ),
                  ),
                ),
              ),
            if (result?.status == UpdateStatus.upToDate)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: ListTile(
                  leading: Icon(Icons.check_circle_outline),
                  title: Text('Sudah versi terbaru'),
                ),
              ),
          ],
          // Palet dompet Pribadi (per HP).
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Warna dompet pribadi'),
            subtitle: Wrap(
              key: const Key('wallet-palette'),
              spacing: 8,
              children: [
                for (final p in WalletPalette.values)
                  ChoiceChip(
                    label: Text(p.label),
                    selected: ref.watch(walletPaletteProvider) == p,
                    avatar: CircleAvatar(backgroundColor: p.primary, radius: 6),
                    onSelected: (_) =>
                        ref.read(walletPaletteProvider.notifier).set(p),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris tautan legal (D-45). URL kosong → baris nonaktif dengan alasan;
/// URL terisi → membuka browser lewat intent ACTION_VIEW.
class _LegalRow extends ConsumerWidget {
  const _LegalRow({
    required this.icon,
    required this.title,
    required this.url,
  });

  final IconData icon;
  final String title;
  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = LegalLinkState.resolve(url);

    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle:
          Text(state.enabled ? url : (state.reason ?? 'Halaman belum terbit')),
      trailing: state.enabled ? const Icon(Icons.open_in_new) : null,
      enabled: state.enabled,
      onTap: !state.enabled
          ? null
          : () async {
              final opened =
                  await ref.read(legalLauncherProvider)(Uri.parse(url.trim()));
              if (!opened && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Tidak bisa membuka browser')),
                );
              }
            },
    );
  }
}
