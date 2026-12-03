// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../format.dart';
import '../providers.dart';
import '../widgets/transaction_detail.dart';
import 'category_icon.dart';

/// Daftar transaksi per hari dengan header lengket + total harian
/// (SPEC v2 §3.2, §8.3). Satu komponen untuk Transaksi (U5) dan Level
/// drill (U8) — baris diketuk membuka Detail transaksi yang sama.
class DayGroupedList extends ConsumerWidget {
  const DayGroupedList({
    super.key,
    required this.controller,
    required this.rows,
    required this.grouped,
    required this.categories,
    required this.names,
  });

  final ScrollController controller;

  /// Baris sudah tersaring + terurut; urutan hari mengikuti urutan baris.
  final List<Transaction> rows;

  /// `false` = daftar rata tanpa header hari (urut nominal / merchant).
  final bool grouped;
  final Map<String, Category> categories;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(nowProvider)();
    Widget tile(Transaction t) => TransactionRow(
          txn: t,
          category: categories[t.categoryId],
          memberName: memberLabel(names, t.memberEmail),
        );

    if (!grouped) {
      return CustomScrollView(
        controller: controller,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 24),
            sliver: SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) => tile(rows[i]),
            ),
          ),
        ],
      );
    }

    final groups = groupRowsByDay(rows);
    return CustomScrollView(
      controller: controller,
      slivers: [
        for (final entry in groups.entries)
          SliverMainAxisGroup(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate:
                    _DayHeader(day: entry.key, rows: entry.value, now: now),
              ),
              SliverList.builder(
                itemCount: entry.value.length,
                itemBuilder: (_, i) => tile(entry.value[i]),
              ),
            ],
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

/// Kelompok hari (tanggal lokal 00:00) dengan urutan kemunculan baris.
Map<DateTime, List<Transaction>> groupRowsByDay(List<Transaction> rows) {
  final groups = <DateTime, List<Transaction>>{};
  for (final t in rows) {
    final d = t.date.toLocal();
    groups.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(t);
  }
  return groups;
}

/// `Hari ini, 28 Nov` / `Kemarin, 27 Nov` / `26 Nov`.
String dayHeaderLabel(DateTime day, {DateTime? now}) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final base = '${day.day} ${months[day.month - 1]}'
      '${day.year == today.year ? '' : ' ${day.year}'}';
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Hari ini, $base';
  if (diff == 1) return 'Kemarin, $base';
  return base;
}

/// Total harian = masuk − keluar − disisihkan (transfer netral).
double dayNet(List<Transaction> rows) => rows.fold(0.0, (sum, t) {
      return switch (t.type) {
        TransactionType.inFlow ||
        TransactionType.goalWithdrawal =>
          sum + t.amount,
        TransactionType.outFlow ||
        TransactionType.goalDeposit =>
          sum - t.amount,
        _ => sum,
      };
    });

/// Label sumber transaksi untuk baris & ringkasan filter.
String sourceLabel(String v) => switch (v) {
      TransactionSource.notif => 'Notifikasi',
      TransactionSource.ocr => 'OCR',
      TransactionSource.manual => 'Manual',
      _ => v,
    };

class _DayHeader extends SliverPersistentHeaderDelegate {
  _DayHeader({required this.day, required this.rows, required this.now});

  final DateTime day;
  final List<Transaction> rows;
  final DateTime now;

  @override
  double get minExtent => 36;
  @override
  double get maxExtent => 36;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final net = dayNet(rows);
    final style = Theme.of(context)
        .textTheme
        .labelLarge
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          Expanded(
            child: Text(
              dayHeaderLabel(day, now: now),
              style: style,
              maxLines: 1,
            ),
          ),
          Text(
            '${net >= 0 ? '+' : '−'}${formatRupiah(net.abs())}',
            style: style,
            maxLines: 1,
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_DayHeader old) =>
      old.day != day || old.rows != rows || old.now != now;
}

/// Satu baris transaksi: ikon kategori, nama, `kategori · anggota · jam`,
/// nomor transaksi kecil, nominal dengan penanda jenis ▲▼◆⇄.
class TransactionRow extends ConsumerWidget {
  const TransactionRow({
    super.key,
    required this.txn,
    required this.category,
    required this.memberName,
  });

  final Transaction txn;
  final Category? category;
  final String memberName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final local = txn.date.toLocal();
    final time = '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    final sub = [
      category?.name ?? labelTipe(txn.type),
      memberName,
      time,
      if (txn.source != TransactionSource.manual) sourceLabel(txn.source),
    ].join(' · ');
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => showTransactionDetail(context, ref, txn),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            CategoryAvatar(name: category?.name, type: txn.type),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    txn.merchant ?? txn.note ?? labelTipe(txn.type),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(sub, style: theme.textTheme.bodySmall),
                  if (txn.txnNo != null)
                    Text(
                      txn.txnNo!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${typeMarker(txn.type)} '
              '${formatRupiah(txn.amount).replaceFirst('Rp ', '')}',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
