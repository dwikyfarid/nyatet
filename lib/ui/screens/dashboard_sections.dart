// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/period_report.dart';
import '../../domain/report_service.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/keluar_bars.dart';
import '../v2/period_labels.dart';
import '../v2/state_views.dart';
import '../v2/tetes_style.dart';
import '../widgets/tetes_controls.dart';
import '../widgets/vessel.dart';
import 'level_drill_screen.dart';

/// Empat angka periode dan perbandingannya dengan periode sebelumnya.
class DashboardStats extends StatelessWidget {
  const DashboardStats({
    super.key,
    required this.data,
    required this.view,
    required this.onTile,
    required this.onTimba,
  });

  final DashboardData data;
  final PeriodView view;
  final void Function(String title, Basket? basket) onTile;
  final VoidCallback onTimba;

  @override
  Widget build(BuildContext context) {
    final c = data.totals.current;
    final p = data.totals.previous;
    Widget tile(String label, double v, Color color, VoidCallback onTap) =>
        Expanded(
          child: TetesStat(
            key: Key('dash-tile-$label'),
            label: label,
            amount: formatRupiah(v),
            color: color,
            onTap: onTap,
          ),
        );

    String diff(String label, double now, double before) {
      final d = now - before;
      if (d == 0) return '$label sama';
      return '$label ${d > 0 ? 'naik' : 'turun'} ${formatRupiah(d.abs())}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: 8,
          children: [
            tile('Masuk', c.masuk, VesselTone.krem.soft,
                () => onTile('Masuk', Basket.masuk)),
            tile('Keluar', c.terpakai, VesselTone.biru.soft,
                () => onTile('Keluar', Basket.terpakai)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          spacing: 8,
          children: [
            tile('Ditimba', data.ditimba, VesselTone.hijau.soft, onTimba),
            tile('Sisa kas', data.sisa, VesselTone.toska.soft,
                () => onTile('Sisa kas', null)),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Dibanding ${periodTitle(view, data.totals.previousStart)}: '
          '${diff('keluar', c.terpakai, p.terpakai)}, '
          '${diff('masuk', c.masuk, p.masuk)}',
          key: const Key('dash-compare'),
          style: TetesStyle.body(14, color: TetesStyle.grey),
        ),
      ],
    );
  }
}

/// Batang uang keluar + angka bagian yang terpilih.
class DashboardChart extends StatelessWidget {
  const DashboardChart({
    super.key,
    required this.view,
    required this.buckets,
    required this.selected,
    required this.onColumn,
  });

  final PeriodView view;
  final List<PeriodBucket> buckets;
  final int? selected;
  final ValueChanged<int> onColumn;

  @override
  Widget build(BuildContext context) {
    final i = selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          switch (view) {
            PeriodView.year => 'Keluar per bulan',
            PeriodView.month => 'Keluar per minggu',
            _ => 'Keluar per hari',
          },
          style: TetesStyle.title(20),
        ),
        const SizedBox(height: 8),
        KeluarBars(
          view: view,
          buckets: buckets,
          selected: i,
          onTap: onColumn,
        ),
        if (i != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: kTetesSoft,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('chart-label-row'),
                onTap: () => onColumn(i),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bucketPeriodLabel(view, buckets[i]),
                              style: TetesStyle.title(16),
                            ),
                            Text(
                              'Keluar ${formatRupiah(buckets[i].terpakai)}, '
                              'masuk ${formatRupiah(buckets[i].masuk)}',
                              style: TetesStyle.body(14),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Uang keluar per anggota atau gelas, atau asal uang masuk.
class DashboardGroupSection extends ConsumerWidget {
  const DashboardGroupSection({
    super.key,
    required this.view,
    required this.anchor,
    required this.onGroup,
    required this.argsFor,
  });

  final PeriodView view;
  final DateTime anchor;
  final ValueChanged<LevelDrillArgs> onGroup;
  final LevelDrillArgs Function(String title,
      {Basket? basket, String? categoryId, String? memberEmail}) argsFor;

  static final List<VesselTone> _memberTones = [
    Vessel.es.tone,
    VesselTone.biru,
    VesselTone.hijau,
    Vessel.mangkuk.tone,
    Vessel.tas.tone,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final per = ref.watch(lihatPerProvider);
    final groups = ref
        .watch(dashboardGroupsProvider((view: view, anchor: anchor, per: per)));
    final names = ref.watch(memberNamesProvider).value ?? const {};
    final looks = ref.watch(glassLooksProvider);

    LevelDrillArgs drill(GroupTotal g, String label) => switch (per) {
          LihatPer.anggota =>
            argsFor(label, basket: Basket.terpakai, memberEmail: g.id),
          LihatPer.kategori =>
            argsFor(label, basket: Basket.terpakai, categoryId: g.id),
          LihatPer.pemasukan =>
            argsFor(label, basket: Basket.masuk, categoryId: g.id),
        };

    Widget row(int i, GroupTotal g, double max) {
      final label =
          per == LihatPer.anggota ? memberLabel(names, g.id) : g.label;
      final vessel = switch (per) {
        LihatPer.anggota => null,
        LihatPer.kategori => looks.glass(g.label),
        LihatPer.pemasukan => looks.txn(TransactionType.inFlow, null),
      };
      return TetesBarRow(
        key: Key('group-${g.id}'),
        label: label,
        amount: g.total,
        share: max <= 0 ? 0 : g.total / max,
        vessel: vessel,
        tone: vessel == null ? _memberTones[i % _memberTones.length] : null,
        onTap: () => onGroup(drill(g, label)),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          switch (per) {
            LihatPer.anggota => 'Keluar per anggota',
            LihatPer.kategori => 'Keluar per gelas',
            LihatPer.pemasukan => 'Masuk dari mana',
          },
          style: TetesStyle.title(20),
        ),
        const SizedBox(height: 8),
        TetesSegments<LihatPer>(
          keyPrefix: 'lihat-per',
          items: const [
            (LihatPer.anggota, 'Anggota'),
            (LihatPer.kategori, 'Gelas'),
            (LihatPer.pemasukan, 'Masuk'),
          ],
          value: per,
          onChanged: (v) => ref.read(lihatPerProvider.notifier).state = v,
        ),
        const SizedBox(height: 8),
        groups.when(
          loading: () => const NyatetSkeletonCard(height: 120),
          error: (e, _) => NyatetErrorSection(
            message: 'Rincian gagal dimuat',
            onRetry: () => ref.invalidate(dashboardGroupsProvider),
          ),
          data: (list) => list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Belum ada di periode ini',
                    style: TetesStyle.body(15, color: TetesStyle.grey),
                  ),
                )
              : Column(
                  children: [
                    for (final (i, g) in list.indexed)
                      row(i, g, list.first.total),
                  ],
                ),
        ),
      ],
    );
  }
}
