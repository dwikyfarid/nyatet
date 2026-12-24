// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/budget_repository.dart';
import '../providers.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';
import 'glass_form_screen.dart';

/// L8 — Kelola gelas (F7): semua gelas dan sumber uang masuk. Ketuk untuk
/// mengubah nama, bentuk, dan warnanya; hanya admin.
class BudgetScreen extends ConsumerStatefulWidget {
  const BudgetScreen({super.key});

  @override
  ConsumerState<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends ConsumerState<BudgetScreen> {
  String _type = TransactionType.outFlow;

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(sessionProvider).isAdmin;
    final inactive = ref.watch(budgetShowInactiveProvider);
    final rows = ref.watch(budgetStatusProvider);
    final spends = _type == TransactionType.outFlow;

    return TetesPage(
      bottom: !isAdmin
          ? null
          : Builder(
              builder: (context) => SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton.icon(
                    key: const Key('gelas-tambah'),
                    style: tetesPill(TetesStyle.gold, TetesStyle.ink),
                    onPressed: () => openGlassForm(context, type: _type),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(spends ? 'Tambah gelas' : 'Tambah sumber'),
                  ),
                ),
              ),
            ),
      body: Builder(
        builder: (context) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            SkyHeader(
              title: SkyHeader.heading('Kelola gelas'),
              mascot: false,
              child: TetesSegments<String>(
                keyPrefix: 'kelola',
                onSky: true,
                items: const [
                  (TransactionType.outFlow, 'Gelas'),
                  (TransactionType.inFlow, 'Sumber masuk'),
                ],
                value: _type,
                onChanged: (v) => setState(() => _type = v),
              ),
            ),
            if (!isAdmin)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'Hanya admin yang bisa mengelola gelas',
                  style: TetesStyle.body(15, color: TetesStyle.grey),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: rows.when(
                loading: () => const NyatetSkeletonCard(height: 200),
                error: (e, _) => NyatetErrorSection(
                  message: 'Gelas gagal dimuat',
                  onRetry: () => ref.invalidate(budgetStatusProvider),
                ),
                data: (list) => _Glasses(
                  rows: [
                    for (final r in list)
                      if (r.category.type == _type) r,
                  ],
                  editable: isAdmin,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TetesChip(
                  key: const Key('kelola-nonaktif'),
                  label: 'Tampilkan yang nonaktif',
                  selected: inactive,
                  onTap: () => ref
                      .read(budgetShowInactiveProvider.notifier)
                      .state = !inactive,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glasses extends ConsumerWidget {
  const _Glasses({required this.rows, required this.editable});

  final List<CategoryBudgetStatus> rows;
  final bool editable;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final looks = ref.watch(glassLooksProvider);
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text('Belum ada di sini',
            style: TetesStyle.body(15, color: TetesStyle.grey)),
      );
    }
    return LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final r in rows)
            _GlassCard(
              category: r.category,
              look: looks.txn(r.category.type, r.category.name),
              width: (box.maxWidth - 2 * _gap) / 3,
              onTap: editable
                  ? () => openGlassForm(context, category: r.category)
                  : null,
            ),
        ],
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({
    required this.category,
    required this.look,
    required this.width,
    required this.onTap,
  });

  final Category category;
  final GlassLook look;
  final double width;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Material(
          color: category.isActive ? look.soft : TetesStyle.line,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('kelola-${category.id}'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
              child: Column(
                children: [
                  ExcludeSemantics(
                    child: VesselIcon.look(
                      look,
                      size: 68,
                      level: category.isActive ? 0.55 : 0,
                      face: category.isActive
                          ? VesselFace.biasa
                          : VesselFace.tidur,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(category.name, style: TetesStyle.body(15)),
                  ),
                  if (!category.isActive)
                    Text('Nonaktif',
                        style: TetesStyle.body(13, color: TetesStyle.grey)),
                ],
              ),
            ),
          ),
        ),
      );
}
