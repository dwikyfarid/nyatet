// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/tokens.dart';
import '../../domain/onboarding/onboarding_step.dart';
import 'step_screens.dart';

/// Langkah "Tujuan & kantong" di gerbang onboarding (admin saja): pemasukan
/// per bulan, uang yang ada sekarang, satu tujuan, dan alokasi per kategori.
/// Simpan memulai pemakaian kantong; gerbang lanjut sendiri setelah refresh.
class HouseholdSetupScreen extends ConsumerStatefulWidget {
  /// Membuat layar setup.
  const HouseholdSetupScreen({super.key});

  @override
  ConsumerState<HouseholdSetupScreen> createState() =>
      _HouseholdSetupScreenState();
}

class _HouseholdSetupScreenState extends ConsumerState<HouseholdSetupScreen> {
  final _income = TextEditingController();
  final _opening = TextEditingController();
  final _goalName = TextEditingController();
  final _goalTarget = TextEditingController();
  final _goalMonthly = TextEditingController();
  final _alloc = <String, TextEditingController>{};
  DateTime? _due;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _income,
      _opening,
      _goalName,
      _goalTarget,
      _goalMonthly,
      ..._alloc.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _allocCtrl(String id) =>
      _alloc.putIfAbsent(id, TextEditingController.new);

  double get _allocTotal =>
      _alloc.values.fold(0.0, (s, c) => s + parseRupiah(c.text));

  Future<bool> _hasActiveGoal(AppDatabase db) async =>
      (await (db.select(db.goals)
            ..where(
              (g) => g.isDeleted.equals(false) & g.status.equals('active'),
            )
            ..limit(1))
          .getSingleOrNull()) !=
      null;

  Future<void> _save() async {
    final db = ref.read(databaseProvider);
    final policy = ref.read(accessPolicyProvider);
    final repo = ref.read(allocationRepositoryProvider);
    final settings = ref.read(familySettingsProvider);
    final pockets = ref.read(pocketRepositoryProvider);
    final now = ref.read(nowProvider)();
    final income = parseRupiah(_income.text);
    if (income <= 0) return _fail('Isi pemasukan per bulan.');
    if (_opening.text.trim().isEmpty) {
      return _fail('Isi uang yang ada sekarang (boleh Rp 0).');
    }
    final opening = parseRupiah(_opening.text);
    final needGoal = !await _hasActiveGoal(db);
    final target = parseRupiah(_goalTarget.text);
    if (needGoal) {
      if (_goalName.text.trim().isEmpty) return _fail('Isi nama tujuan.');
      if (target <= 0) return _fail('Isi target tujuan.');
    }
    final allocations = {
      for (final e in _alloc.entries)
        if (parseRupiah(e.value.text) > 0) e.key: parseRupiah(e.value.text),
    };
    if (allocations.isEmpty) return _fail('Isi alokasi minimal satu kategori.');

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // Tiap langkah aman diulang; cutover paling akhir = penanda selesai.
      if (needGoal) {
        await repo.createGoal(
          policy: policy,
          name: _goalName.text.trim(),
          targetAmount: target,
          monthlyAllocation: parseRupiah(_goalMonthly.text),
          dueDate: _due,
        );
      }
      final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      for (final e in allocations.entries) {
        await repo.setAllocation(
          policy: policy,
          monthKey: month,
          categoryId: e.key,
          amount: e.value,
        );
      }
      await settings.save(incomeEstimate: income);
      if (await settings.cutover() == null) {
        await pockets.startCutover(openingBalance: opening, at: now);
      }
      if (!mounted) return;
      ref.refreshMoneyProviders();
      await ref.read(onboardingStatusProvider.notifier).refresh();
    } on AllocationRuleViolation catch (e) {
      _fail(e.message);
    } on StateError catch (e) {
      _fail(e.message);
    } catch (e, st) {
      debugPrint('Setup rumah tangga gagal: $e\n$st');
      _fail('Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  Future<void> _pickDue() async {
    final now = ref.read(nowProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(2100),
      helpText: 'Tenggat tujuan',
    );
    if (picked != null && mounted) setState(() => _due = picked);
  }

  Widget _money(String key, String label, TextEditingController c,
      {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: Key(key),
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          RupiahInputFormatter(),
        ],
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixText: 'Rp ',
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = NyatetTokens.of(context);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final outs = [
      for (final c in categories)
        if (c.type == TransactionType.outFlow) c,
    ];
    final carried = ref.watch(carriedGoalSavingsProvider).value ?? 0;
    final left = parseRupiah(_income.text) -
        _allocTotal -
        parseRupiah(_goalMonthly.text);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Langkah ${stepNumber(OnboardingStep.householdSetup)} '
                'dari $kStepCount',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Text(stepTitle(OnboardingStep.householdSetup),
                  style: theme.textTheme.headlineSmall),
              const SizedBox(height: 16),
              _money('setup-income', 'Pemasukan per bulan', _income),
              _money(
                'setup-opening',
                'Uang yang ada sekarang (semua rekening, termasuk tabungan '
                    'tujuan)',
                _opening,
              ),
              if (carried > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '${formatRupiah(carried)} dari jumlah ini tercatat '
                    'sebagai tabungan tujuan',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              const SizedBox(height: 8),
              Text('Satu tujuan', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  key: const Key('setup-goal-name'),
                  controller: _goalName,
                  decoration: const InputDecoration(
                    labelText: 'Nama tujuan',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              _money('setup-goal-target', 'Target', _goalTarget),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Flexible(
                      child: OutlinedButton(
                        key: const Key('setup-goal-due'),
                        onPressed: _pickDue,
                        child: Text(_due == null
                            ? 'Tenggat (opsional)'
                            : 'Tenggat ${formatTanggal(_due!)}'),
                      ),
                    ),
                    if (_due != null)
                      IconButton(
                        tooltip: 'Hapus tenggat',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _due = null),
                      ),
                  ],
                ),
              ),
              _money('setup-goal-monthly', 'Setoran per bulan', _goalMonthly),
              const SizedBox(height: 8),
              Text('Alokasi per kategori', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final c in outs)
                _money('setup-alloc-${c.id}', c.name, _allocCtrl(c.id),
                    hint: '0'),
              Text(
                'Sisa belum dialokasikan ${formatRupiah(left)}',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: left < 0 ? tokens.redText : null,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: tokens.redText)),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Simpan & lanjut'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
