// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../data/database/app_database.dart';

/// Ikon kategori 32dp (SPEC v2 §3.2). Kolom `icon` di tabel kategori belum
/// diisi, jadi ikon ditebak dari nama; jenis non-kategori punya ikon tetap.
IconData categoryIcon({String? name, required String type}) {
  if (type == TransactionType.transfer) return Icons.swap_horiz;
  if (type == TransactionType.goalDeposit ||
      type == TransactionType.goalWithdrawal) {
    return Icons.savings_outlined;
  }
  final n = (name ?? '').toLowerCase();
  const table = <(String, IconData)>[
    ('makan', Icons.restaurant),
    ('dapur', Icons.shopping_cart_outlined),
    ('belanja', Icons.shopping_cart_outlined),
    ('transport', Icons.local_gas_station_outlined),
    ('listrik', Icons.bolt),
    ('air', Icons.bolt),
    ('sekolah', Icons.school_outlined),
    ('pendidikan', Icons.school_outlined),
    ('sehat', Icons.medical_services_outlined),
    ('cicilan', Icons.credit_card),
    ('hiburan', Icons.movie_outlined),
    ('gaji', Icons.work_outline),
    ('rumah', Icons.home_outlined),
    ('hadiah', Icons.card_giftcard),
  ];
  for (final (key, icon) in table) {
    if (n.contains(key)) return icon;
  }
  return type == TransactionType.inFlow ? Icons.south_west : Icons.more_horiz;
}

/// Penanda jenis tanpa warna (SPEC v2 §3.2): ▲ masuk, ▼ keluar,
/// ◆ disisihkan, ⇄ transfer.
String typeMarker(String type) => switch (type) {
      TransactionType.inFlow || TransactionType.goalWithdrawal => '▲',
      TransactionType.goalDeposit => '◆',
      TransactionType.transfer => '⇄',
      _ => '▼',
    };

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({super.key, this.name, required this.type});

  final String? name;
  final String type;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          shape: BoxShape.circle,
        ),
        child: Icon(
          categoryIcon(name: name, type: type),
          size: 18,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
