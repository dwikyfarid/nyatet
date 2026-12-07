// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../domain/pocket/pocket_id.dart';
import '../format.dart';
import '../v2/tokens.dart';

/// Status tampilan sebuah kantong.
enum PocketStatus { aman, hampirHabis, minus }

/// Minus (< 0) merah; kantong kategori 0..20% dari alokasi bulan ini
/// (termasuk tepat 0, asal alokasinya > 0) amber; selain itu netral. Kantong tujuan tidak pernah amber.
PocketStatus pocketStatus({
  required PocketId id,
  required double balance,
  required double monthAllocation,
}) {
  if (balance < 0) return PocketStatus.minus;
  if (id is CategoryPocket &&
      monthAllocation > 0 &&
      balance <= monthAllocation * 0.2) {
    return PocketStatus.hampirHabis;
  }
  return PocketStatus.aman;
}

/// Satu kantong di daftar Beranda: nama, saldo, teks status (selalu ada,
/// bukan hanya warna) dan alokasi bulan ini.
class PocketTile extends StatelessWidget {
  const PocketTile({
    super.key,
    required this.id,
    required this.name,
    required this.balance,
    required this.monthAllocation,
    this.onTap,
  });

  final PocketId id;
  final String name;
  final double balance;
  final double monthAllocation;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = NyatetTokens.of(context);
    final status = pocketStatus(
      id: id,
      balance: balance,
      monthAllocation: monthAllocation,
    );
    final (label, icon, fg, bg) = switch (status) {
      PocketStatus.minus => ('Minus', Icons.error_outline, t.redText, t.redBg),
      PocketStatus.hampirHabis => (
          'Hampir habis',
          Icons.warning_amber_rounded,
          t.amberText,
          t.amberBg,
        ),
      PocketStatus.aman => ('Aman', Icons.check_circle_outline, t.label, null),
    };
    final sub = [
      label,
      if (monthAllocation > 0)
        id is GoalPocket
            ? 'Setoran ${formatRupiah(monthAllocation)}'
            : 'Alokasi ${formatRupiah(monthAllocation)}',
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: Container(
        color: bg,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(id is GoalPocket ? Icons.flag_outlined : icon, color: fg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name),
                  Text(sub, style: TextStyle(fontSize: 12, color: fg)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatRupiah(balance),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: status == PocketStatus.aman ? null : fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
