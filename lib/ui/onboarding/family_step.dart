// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/onboarding/neon_onboarding_probe.dart';
import '../../data/remote/family_service.dart';
import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
import '../v2/tetes_style.dart';
import '../v2/tokens.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';
import 'invite_member.dart';
import 'step_screens.dart';

enum _Mode { choose, create, join }

/// Pesan untuk tiap [FamilyFailure].
String familyFailureMessage(FamilyFailure f) => switch (f) {
      FamilyFailure.codeInvalid => 'Kode tidak berlaku atau sudah dipakai.',
      FamilyFailure.alreadyInFamily => 'Akun ini sudah punya keluarga.',
      FamilyFailure.offline => 'Tidak ada internet. Coba lagi.',
      FamilyFailure.signedOut => 'Sesi berakhir. Masuk lagi.',
      FamilyFailure.notAdmin => 'Hanya admin yang bisa melakukan ini.',
      FamilyFailure.unknown => 'Gagal. Coba lagi.',
    };

/// Langkah 2: buat buku keluarga baru (admin) atau gabung dengan kode.
class FamilyStep extends ConsumerStatefulWidget {
  const FamilyStep({super.key});

  @override
  ConsumerState<FamilyStep> createState() => _FamilyStepState();
}

class _FamilyStepState extends ConsumerState<FamilyStep> {
  var _mode = _Mode.choose;
  var _busy = false;
  String? _error;
  final _first = TextEditingController(); // nama keluarga / kode
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    _first.addListener(_rebuild);
    _name.addListener(_rebuild);
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    _first.dispose();
    _name.dispose();
    super.dispose();
  }

  bool get _valid {
    final first = _first.text.trim();
    final okFirst = _mode == _Mode.join
        ? normalizeInviteCode(first).length == 6
        : first.isNotEmpty;
    return okFirst && _name.text.trim().isNotEmpty;
  }

  Future<void> _submit() async {
    final service = ref.read(familyServiceProvider);
    final ctrl = ref.read(onboardingStatusProvider.notifier);
    final auth = ref.read(neonAuthProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    FamilyFailure? failure = FamilyFailure.unknown;
    try {
      failure = _mode == _Mode.create
          ? await service.createFamily(_first.text, _name.text)
          : await service.joinFamily(_first.text, _name.text);
      if (failure == FamilyFailure.signedOut) {
        await auth.signOut();
        await MembershipCache().write(null);
      }
      if (failure == null ||
          failure == FamilyFailure.alreadyInFamily ||
          failure == FamilyFailure.signedOut) {
        await ctrl.refresh();
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = failure == null ? null : familyFailureMessage(failure);
        });
      }
    }
  }

  Future<void> _switchAccount() async {
    final ctrl = ref.read(onboardingStatusProvider.notifier);
    await ref.read(googleIdTokenSourceProvider).signOut();
    await ref.read(neonAuthProvider).signOut();
    // Keanggotaan akun lama tidak boleh dipakai akun berikutnya saat offline.
    await MembershipCache().write(null);
    await ctrl.refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (_mode == _Mode.choose) {
      return FamilyChoice(
        onCreate: () => setState(() => _mode = _Mode.create),
        onJoin: () => setState(() => _mode = _Mode.join),
        onSwitchAccount: _switchAccount,
      );
    }
    final create = _mode == _Mode.create;
    void back() => setState(() {
          _mode = _Mode.choose;
          _error = null;
        });
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) back();
      },
      child: TetesPage(
        bottom: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: FilledButton(
            key: const Key('keluarga-lanjut'),
            style: tetesPill(TetesStyle.gold, TetesStyle.ink),
            onPressed: _valid && !_busy ? _submit : null,
            child: Text(create ? 'Buat keluarga' : 'Gabung'),
          ),
        ),
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            SkyHeader(
              onBack: _busy ? () {} : back,
              title: SkyHeader.heading(create ? 'Keluarga baru' : 'Gabung'),
              actions: const [StepDrops(OnboardingStep.family)],
              mood: _error == null ? TetesMood.senang : TetesMood.cemas,
              child: Text(
                create ? 'Kamu jadi admin' : 'Masukkan kode dari admin',
                style: TetesStyle.title(22, color: Colors.white),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error case final error?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        error,
                        style: TetesStyle.body(15,
                            heavy: true,
                            color: NyatetTokens.of(context).redText),
                      ),
                    ),
                  if (create)
                    TetesField(
                      label: 'Nama keluarga',
                      child: TextField(
                        key: const Key('keluarga-nama'),
                        controller: _first,
                        textCapitalization: TextCapitalization.words,
                        style: TetesStyle.body(16, heavy: true),
                        decoration: tetesInput('Keluarga kita'),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: _CodeField(_first),
                    ),
                  TetesField(
                    label: 'Nama kamu',
                    child: TextField(
                      key: const Key('keluarga-saya'),
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      style: TetesStyle.body(16, heavy: true),
                      decoration: tetesInput('Ibu, Bapak, Kakak'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Isian kode enam huruf: yang diketik tampil di kotak-kotaknya.
class _CodeField extends StatelessWidget {
  const _CodeField(this.controller);

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          ExcludeSemantics(
            child: CodeBoxes(
              normalizeInviteCode(controller.text),
              filled: TetesStyle.cream,
            ),
          ),
          Positioned.fill(
            child: Semantics(
              label: 'Kode undangan',
              child: TextField(
                key: const Key('keluarga-kode'),
                controller: controller,
                autofocus: true,
                expands: true,
                maxLines: null,
                keyboardType: TextInputType.visiblePassword,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                showCursor: false,
                style: const TextStyle(color: Colors.transparent),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                ),
              ),
            ),
          ),
        ],
      );
}

/// Nyatet bareng siapa: buat keluarga baru, atau gabung dengan kode.
class FamilyChoice extends StatelessWidget {
  const FamilyChoice({
    super.key,
    required this.onCreate,
    required this.onJoin,
    this.onSwitchAccount,
  });

  final VoidCallback onCreate;
  final VoidCallback onJoin;
  final VoidCallback? onSwitchAccount;

  @override
  Widget build(BuildContext context) => TetesPage(
        body: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            SkyHeader(
              title: const SizedBox.shrink(),
              actions: const [StepDrops(OnboardingStep.family)],
              child: Text(
                'Halo!\nNyatet bareng siapa?',
                style: TetesStyle.title(28, color: Colors.white),
              ),
            ),
            _Choice(
              look: GlassLook.of(Vessel.rumah),
              title: 'Buat keluarga',
              text: 'Kamu jadi admin',
              onTap: onCreate,
            ),
            _Choice(
              look: GlassLook.of(Vessel.lumbung),
              title: 'Gabung',
              text: 'Pakai kode dari admin',
              onTap: onJoin,
            ),
            if (onSwitchAccount case final change?)
              Center(
                child: TextButton(
                  onPressed: change,
                  child: const Text('Ganti akun Google'),
                ),
              ),
          ],
        ),
      );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.look,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final GlassLook look;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        child: Material(
          color: look.soft,
          borderRadius: BorderRadius.circular(32),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: VesselIcon.look(look,
                        size: 92, level: 0.6, face: VesselFace.senang),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: TetesStyle.title(22)),
                        Text(text, style: TetesStyle.body(15)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
