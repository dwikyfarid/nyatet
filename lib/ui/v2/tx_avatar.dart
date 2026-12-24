// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../format.dart';
import '../providers.dart';
import '../widgets/vessel.dart';
import 'tetes_style.dart';

/// Gambar satu transaksi: wadah gelasnya, atau panah tukar untuk Pindah.
class TxnIcon extends ConsumerWidget {
  const TxnIcon({super.key, required this.type, this.category, this.size = 40});

  final String type;
  final String? category;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ExcludeSemantics(
        child: type == TransactionType.transfer
            ? Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFFDFE7FF),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.swap_horiz_rounded,
                  size: size * 0.65,
                  color: SkyColors.of(context).deep,
                ),
              )
            : VesselIcon.look(
                ref.watch(glassLooksProvider).txn(type, category),
                size: size,
              ),
      );
}

/// Ke/dari mana uangnya, satu-dua kata.
String txnPlace(String type, String? category) => switch (type) {
      TransactionType.goalDeposit => 'Tuang ke wishlist',
      TransactionType.goalWithdrawal => 'Ambil dari wishlist',
      TransactionType.outFlow => category ?? 'Tanpa gelas',
      _ => category ?? labelTipe(type),
    };

bool _adds(String type) =>
    type == TransactionType.inFlow || type == TransactionType.goalWithdrawal;

/// `+Rp 5.000`, `−Rp 5.000`, atau tanpa tanda untuk Pindah.
String signedAmount(String type, double amount) => [
      if (type != TransactionType.transfer) _adds(type) ? '+' : '−',
      formatRupiah(amount),
    ].join();

Color amountColor(String type) =>
    _adds(type) ? const Color(0xFF1F6B42) : TetesStyle.ink;
