// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../format.dart';
import '../providers.dart';
import '../widgets/transaction_detail.dart';
import 'tetes_style.dart';
import 'tx_avatar.dart';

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
    return CustomScrollView(
      controller: controller,
      slivers: [
        ...dayGroupedSlivers(
          rows: rows,
          grouped: grouped,
          categories: categories,
          names: names,
          now: ref.watch(nowProvider)(),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

/// Isi [DayGroupedList] untuk layar yang menggulir kepala bersama daftarnya.
List<Widget> dayGroupedSlivers({
  required List<Transaction> rows,
  required bool grouped,
  required Map<String, Category> categories,
  required Map<String, String> names,
  required DateTime now,
}) {
  Widget list(List<Transaction> rows) => SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (_, i) => TransactionRow(
          txn: rows[i],
          category: categories[rows[i].categoryId],
          memberName: memberLabel(names, rows[i].memberEmail),
        ),
      );
  if (!grouped) return [list(rows)];
  return [
    for (final entry in groupRowsByDay(rows).entries)
      SliverMainAxisGroup(
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _DayHeader(day: entry.key, rows: entry.value, now: now),
          ),
          list(entry.value),
        ],
      ),
  ];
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
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final base = '${day.day} ${kBulanPendek[day.month - 1]}'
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
      TransactionSource.ocr => 'Foto nota',
      TransactionSource.manual => 'Manual',
      _ => v,
    };

class _DayHeader extends SliverPersistentHeaderDelegate {
  _DayHeader({required this.day, required this.rows, required this.now});

  final DateTime day;
  final List<Transaction> rows;
  final DateTime now;

  @override
  double get minExtent => 40;
  @override
  double get maxExtent => 40;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final net = dayNet(rows);
    final style = TetesStyle.body(14, color: TetesStyle.grey, heavy: true);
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

/// Satu baris transaksi: wadah gelasnya, nama, `gelas, anggota, jam`, dan
/// nominal bertanda.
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
    final place = txnPlace(txn.type, category?.name);
    final title = txn.merchant ?? txn.note ?? place;
    return InkWell(
      onTap: () => showTransactionDetail(context, ref, txn),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(vertical: 8),
        constraints: const BoxConstraints(minHeight: 62),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: TetesStyle.line, width: 2)),
        ),
        child: Row(
          children: [
            TxnIcon(type: txn.type, category: category?.name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TetesStyle.body(16, color: TetesStyle.ink, heavy: true),
                  ),
                  Text(
                    [if (title != place) place, memberName, time].join(', '),
                    style: TetesStyle.body(14, color: TetesStyle.grey),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              signedAmount(txn.type, txn.amount),
              style: TetesStyle.title(17, color: amountColor(txn.type)),
            ),
          ],
        ),
      ),
    );
  }
}
