import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Basis data file `nyatet.sqlite` di folder dokumen app.
QueryExecutor openAppConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'nyatet.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

/// Basis data di memori (tes).
QueryExecutor openMemoryConnection() => NativeDatabase.memory();
