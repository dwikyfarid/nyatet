// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/onboarding/neon_onboarding_probe.dart';
import '../../data/remote/family_service.dart';
import '../../domain/onboarding/onboarding_step.dart';
import '../providers.dart';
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
      return StepScaffold(
        step: OnboardingStep.family,
        body: 'Buat buku keluarga baru, atau gabung dengan kode dari admin.',
        actions: [
          FilledButton(
            onPressed: () => setState(() => _mode = _Mode.create),
            child: const Text('Buat buku keluarga baru'),
          ),
          OutlinedButton(
            onPressed: () => setState(() => _mode = _Mode.join),
            child: const Text('Gabung dengan kode'),
          ),
          TextButton(
            onPressed: _switchAccount,
            child: const Text('Ganti akun Google'),
          ),
        ],
      );
    }
    final create = _mode == _Mode.create;
    return StepScaffold(
      step: OnboardingStep.family,
      body: create
          ? 'Kamu jadi admin buku keluarga ini.'
          : 'Minta kode 6 huruf dari admin keluarga.',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _first,
            textCapitalization: create
                ? TextCapitalization.words
                : TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: create ? 'Nama buku keluarga' : 'Kode undangan',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nama kamu'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ],
      ),
      actions: [
        FilledButton(
          onPressed: _valid && !_busy ? _submit : null,
          child: Text(create ? 'Buat' : 'Gabung'),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () => setState(() {
                    _mode = _Mode.choose;
                    _error = null;
                  }),
          child: const Text('Kembali'),
        ),
      ],
    );
  }
}
