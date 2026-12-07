// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/remote/family_service.dart';
import '../providers.dart';
import 'family_step.dart';

/// Membuka share sheet Android dengan teks; tes menimpanya.
final shareTextProvider = Provider<Future<void> Function(String)>(
  (ref) => (text) async {
    await SharePlus.instance.share(ShareParams(text: text));
  },
);

/// Teks yang dibagikan admin ke calon anggota.
String inviteShareText(String code) =>
    'Kode gabung Nyatet: $code (berlaku 7 hari, sekali pakai)';

/// Baris Pengaturan (admin): buat kode undangan lalu bagikan.
class InviteMemberTile extends ConsumerStatefulWidget {
  const InviteMemberTile({super.key});

  @override
  ConsumerState<InviteMemberTile> createState() => _InviteMemberTileState();
}

class _InviteMemberTileState extends ConsumerState<InviteMemberTile> {
  bool _busy = false;

  Future<void> _invite() async {
    final service = ref.read(familyServiceProvider);
    final share = ref.read(shareTextProvider);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final InviteResult result;
    try {
      result = await service.createInvite();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    final code = result.code;
    if (code == null) {
      messenger.showSnackBar(SnackBar(
          content: Text(
              familyFailureMessage(result.failure ?? FamilyFailure.unknown))));
      return;
    }
    await share(inviteShareText(code));
  }

  @override
  Widget build(BuildContext context) => ListTile(
        leading: const Icon(Icons.person_add_alt_1_outlined),
        title: const Text('Undang anggota'),
        subtitle: const Text('Kode 6 huruf, berlaku 7 hari'),
        enabled: !_busy,
        onTap: _invite,
      );
}
