// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../domain/allocation_repository.dart';
import '../../domain/pocket/pocket_id.dart';
import '../../domain/report_service.dart';
import '../format.dart';
import '../providers.dart';
import '../v2/number_source_sheet.dart';

/// Asal angka "Ditimba": per impian, lalu lima timba terbaru. [legacy] =
/// setoran lama yang masih berupa transaksi.
Future<void> showTimbaSource(
  BuildContext context,
  WidgetRef ref, {
  required String period,
  required String range,
  required List<PocketMove> moves,
  double legacy = 0,
}) {
  final names = {
    for (final p in ref.read(goalsProvider).value ?? const <GoalProgress>[])
      p.goal.id: p.goal.name,
  };
  String wish(PocketMove m) =>
      names[switch ((
        PocketId.decode(m.toPocket),
        PocketId.decode(m.fromPocket)
      )) {
        (GoalPocket(:final goalId), _) ||
        (_, GoalPocket(:final goalId)) =>
          goalId,
        _ => '',
      }] ??
      'Impian lama';

  final perWish = <String, double>{};
  for (final m in moves) {
    perWish[wish(m)] = (perWish[wish(m)] ?? 0) + ReportService.timbaAmount(m);
  }
  return showNumberSourceSheet(
    context,
    NumberSourceData(
      title: 'Ditimba',
      periodLabel: period,
      value: legacy + ReportService.timbaTotal(moves),
      formulaLines: [
        for (final e in perWish.entries) (e.key, e.value),
        if (legacy != 0) ('Setoran lama', legacy),
      ],
      count: moves.length,
      unit: 'kali timba',
      rangeLabel: range,
      topRows: [
        for (final m in moves.take(5))
          (
            '${wish(m)}, ${formatTanggal(m.date)}',
            ReportService.timbaAmount(m),
          ),
      ],
    ),
  );
}
