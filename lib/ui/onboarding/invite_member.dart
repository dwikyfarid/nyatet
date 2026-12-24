// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' show BooleanExpressionOperators, OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/database/app_database.dart' show Member, MemberRole;
import '../../data/remote/family_service.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
import '../widgets/quick_record.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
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

/// Anggota yang masih di keluarga, urut nama.
final familyMembersProvider = FutureProvider.autoDispose<List<Member>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.members)
        ..where((m) => m.status.equals('removed').not())
        ..orderBy([(m) => OrderingTerm.asc(m.name)]))
      .get();
});

/// Kode gabung dalam enam kotak huruf.
class CodeBoxes extends StatelessWidget {
  const CodeBoxes(this.code, {super.key, this.filled = Colors.white});

  final String code;

  /// Warna kotak yang sudah terisi.
  final Color filled;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: 'Kode ${code.split('').join(' ')}',
        excludeSemantics: true,
        child: Row(
          spacing: 6,
          children: [
            for (var i = 0; i < 6; i++)
              Expanded(
                child: Container(
                  height: 60,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i < code.length ? filled : kTetesSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: FittedBox(
                    child: Text(
                      i < code.length ? code[i] : '',
                      style: TetesStyle.title(28),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Undang anggota (admin): buat kode, bagikan, dan lihat siapa saja di sini.
class InviteScreen extends ConsumerStatefulWidget {
  const InviteScreen({super.key});

  @override
  ConsumerState<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends ConsumerState<InviteScreen> {
  bool _busy = false;
  String? _code;

  Future<void> _create(BuildContext context) async {
    final recorder = QuickRecorder.of(context);
    setState(() => _busy = true);
    InviteResult? result;
    try {
      result = await ref.read(familyServiceProvider).createInvite();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _code = result?.code;
        });
      }
    }
    if (result.code == null) {
      recorder
          .warn(familyFailureMessage(result.failure ?? FamilyFailure.unknown));
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _code;
    final members = ref.watch(familyMembersProvider).value ?? const <Member>[];
    return TetesPage(
      bottom: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: Builder(
          builder: (context) => FilledButton(
            style: tetesPill(TetesStyle.gold, TetesStyle.ink),
            onPressed: _busy
                ? null
                : code == null
                    ? () => _create(context)
                    : () => ref.read(shareTextProvider)(inviteShareText(code)),
            child: Text(code == null ? 'Buat kode' : 'Bagikan kode'),
          ),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SkyHeader(
            title: SkyHeader.heading('Undang'),
            mood: code == null ? TetesMood.senang : TetesMood.girang,
            child: Text(
              'Nyatet lebih seru bareng-bareng',
              style: TetesStyle.title(22, color: Colors.white),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (code != null) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: TetesStyle.cream,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Kode gabung', style: TetesStyle.body(15)),
                        const SizedBox(height: 8),
                        CodeBoxes(code),
                        const SizedBox(height: 8),
                        Text('Berlaku 7 hari, sekali pakai',
                            style: TetesStyle.body(14)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                if (members.isNotEmpty)
                  Text('Anggota', style: TetesStyle.title(18)),
                for (final m in members)
                  TetesRow(
                    label: m.name,
                    value: m.role == MemberRole.admin ? 'Admin' : 'Anggota',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
