import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';

/// Basis data `nyatet` di penyimpanan browser (OPFS/IndexedDB) lewat
/// `web/sqlite3.wasm` dan `web/drift_worker.js`.
QueryExecutor openAppConnection() {
  return DatabaseConnection.delayed(Future(() async {
    final result = await WasmDatabase.open(
      databaseName: 'nyatet',
      sqlite3Uri: Uri.parse('sqlite3.wasm'),
      driftWorkerUri: Uri.parse('drift_worker.js'),
    );
    return result.resolvedExecutor;
  }));
}

/// Di web tidak ada basis data memori terpisah; pakai yang sama.
QueryExecutor openMemoryConnection() => openAppConnection();
