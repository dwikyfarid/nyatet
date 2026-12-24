import 'package:drift/drift.dart';

import '../data/database/app_database.dart';
import '../data/repository/transaction_repository.dart';
import 'access_policy.dart';
import 'delete_reason.dart';
import 'pocket/pocket_id.dart';
import 'pocket/pocket_repository.dart';

/// Dilempar saat UI mencoba aksi yang tidak diizinkan role. Pesannya sudah
/// siap ditampilkan ke user.
class AccessDenied implements Exception {
  AccessDenied(this.reason);
  final String reason;

  @override
  String toString() => reason;
}

/// Lapisan use-case F6: membaca & mengubah transaksi dengan hak akses D-03
/// ditegakkan di satu tempat (bukan tersebar di widget).
class TransactionService {
  TransactionService(this._db, this._repo, this._pockets);

  final AppDatabase _db;
  final TransactionRepository _repo;
  final PocketRepository _pockets;

  static const String _goalSpendAdminOnly =
      'Hanya admin yang boleh mengeluarkan uang dari kantong tujuan';

  static const String _goalOutOnly = 'Kantong tujuan hanya untuk pengeluaran';

  /// Daftar transaksi yang boleh dilihat [policy], dengan pencarian teks
  /// (UX-03: cari + scroll, 200 transaksi tetap <1 detik karena difilter di
  /// query SQL, bukan di widget).
  Future<List<Transaction>> listVisible(
    AccessPolicy policy, {
    String query = '',
  }) async {
    final q = _db.select(_db.transactions)
      ..where((t) => t.isDeleted.equals(false))
      ..orderBy([(t) => OrderingTerm.desc(t.date)]);

    // Dompet terbuka saja; pribadi = milik sendiri (Neon 0004).
    q.where((t) => t.isPrivate.equals(policy.privateWallet));
    // Anggota hanya melihat transaksinya sendiri (D-03).
    if (!policy.isAdmin || policy.privateWallet) {
      q.where((t) => t.memberEmail.equals(policy.email));
    }

    // F17/D-59: koma memisah kata kunci, semuanya wajib cocok (AND).
    for (final term in searchTerms(query)) {
      final like = '%${term.toLowerCase()}%';
      q.where(
        (t) =>
            t.merchant.lower().like(like) |
            t.note.lower().like(like) |
            t.account.lower().like(like) |
            t.memberEmail.lower().like(like) |
            t.txnNo.lower().like(like),
      );
    }
    return q.get();
  }

  Future<Transaction?> byId(String id) => _db.transactionById(id);

  Future<String> createManual({
    required AccessPolicy policy,
    required DateTime date,
    required String type,
    required double amount,
    String? categoryId,
    String? memberEmail,
    String? note,
    String? merchant,
    String? refNo,
    String? goalId,
  }) async {
    final decision = policy.canCreate();
    if (!decision.allowed) throw AccessDenied(decision.reason!);
    if (amount <= 0) {
      throw AccessDenied('Nominal harus lebih dari nol');
    }
    if (goalId != null && type != TransactionType.outFlow) {
      throw ArgumentError(_goalOutOnly);
    }
    if (type == TransactionType.outFlow && goalId != null) {
      if (policy.privateWallet) throw ArgumentError(_goalOutOnly);
      if (!policy.isAdmin) throw AccessDenied(_goalSpendAdminOnly);
      final balances = await _pockets.balances(policy);
      final saldo = balances.byPocket[GoalPocket(goalId)] ?? 0;
      if (amount > saldo) {
        throw AccessDenied('Melebihi saldo kantong tujuan');
      }
    }
    // Admin boleh mencatat atas nama anggota; anggota selalu atas namanya.
    // Dompet Pribadi selalu atas nama pemiliknya.
    final owner = policy.isAdmin && !policy.privateWallet
        ? (memberEmail ?? policy.email)
        : policy.email;
    return _repo.create(
      date: date,
      type: type,
      amount: amount,
      memberEmail: owner,
      source: TransactionSource.manual,
      categoryId: categoryId,
      note: note,
      merchant: merchant,
      goalId: goalId,
      isPrivate: policy.privateWallet,
    );
  }

  /// F5: transaksi dari foto nota (`source = ocr`). [receiptPath] = foto
  /// lokal; diunggah ke Drive saat sync dan diganti URL-nya (`receipt_url`).
  Future<String> createFromReceipt({
    required AccessPolicy policy,
    required DateTime date,
    required double amount,
    required String receiptPath,
    String? categoryId,
    String? merchant,
    String? note,
    String? rawText,
  }) async {
    final decision = policy.canCreate();
    if (!decision.allowed) throw AccessDenied(decision.reason!);
    if (amount <= 0) {
      throw AccessDenied('Nominal harus lebih dari nol');
    }
    return _repo.create(
      date: date,
      type: TransactionType.outFlow,
      amount: amount,
      memberEmail: policy.email,
      source: TransactionSource.ocr,
      categoryId: categoryId,
      merchant: merchant,
      note: note,
      receiptUrl: receiptPath,
      rawText: rawText,
      isPrivate: policy.privateWallet,
    );
  }

  /// Tebakan kategori dari transaksi terakhir dengan merchant yang sama
  /// (spec UI v2 §6.2). Null bila merchant belum pernah dicatat.
  Future<String?> guessCategoryForMerchant(String merchant) async {
    final name = merchant.trim().toLowerCase();
    if (name.isEmpty) return null;
    final q = _db.select(_db.transactions)
      ..where((t) =>
          t.isDeleted.equals(false) &
          t.categoryId.isNotNull() &
          t.merchant.lower().equals(name))
      ..orderBy([(t) => OrderingTerm.desc(t.date)])
      ..limit(1);
    final last = await q.getSingleOrNull();
    return last?.categoryId;
  }

  Future<void> updateManual({
    required AccessPolicy policy,
    required Transaction txn,
    required DateTime date,
    required String type,
    required double amount,
    String? categoryId,
    String? note,
    String? refNo,
  }) async {
    final decision = policy.canEdit(txn);
    if (!decision.allowed) throw AccessDenied(decision.reason!);
    if (amount <= 0) {
      throw AccessDenied('Nominal harus lebih dari nol');
    }
    // goalId ikut terbawa saat edit: belanja tujuan tak boleh diubah jadi
    // jenis lain (baris setor/tarik lama boleh diedit tanpa ganti jenis).
    if (txn.goalId != null &&
        type != txn.type &&
        type != TransactionType.outFlow) {
      throw ArgumentError(_goalOutOnly);
    }
    // Mengedit belanja kantong tujuan: admin saja; tidak dibatasi saldo.
    if ((type == TransactionType.outFlow ||
            txn.type == TransactionType.outFlow) &&
        txn.goalId != null &&
        !policy.isAdmin) {
      throw AccessDenied(_goalSpendAdminOnly);
    }
    await _repo.update(
      id: txn.id,
      actorEmail: policy.email,
      date: date,
      type: type,
      amount: amount,
      source: txn.source,
      categoryId: categoryId,
      account: txn.account,
      merchant: txn.merchant,
      note: note,
      receiptUrl: txn.receiptUrl,
      rawText: txn.rawText,
      goalId: txn.goalId,
    );
  }

  /// Soft delete hanya untuk admin (D-03, D-04). [reason] wajib; `other`
  /// butuh [note] tidak kosong (kalau tidak: [ArgumentError]).
  Future<void> delete({
    required AccessPolicy policy,
    required Transaction txn,
    required DeleteReason reason,
    String? note,
  }) async {
    final decision = policy.canDelete(txn);
    if (!decision.allowed) throw AccessDenied(decision.reason!);
    final trimmed = note?.trim();
    final cleanNote = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    if (reason == DeleteReason.other && cleanNote == null) {
      throw ArgumentError('Catatan wajib diisi untuk alasan "Lainnya"');
    }
    await _repo.softDelete(
      txn.id,
      policy.email,
      reasonCode: reason.code,
      note: cleanNote,
    );
  }

  /// "Batal" sesaat setelah mencatat. Yang boleh menghapus memakai jalur hapus
  /// biasa; anggota (D-03) hanya bisa menarik miliknya selama belum terkirim.
  Future<void> undoCreate({
    required AccessPolicy policy,
    required String id,
  }) async {
    final txn = await _db.transactionById(id);
    if (txn == null || txn.isDeleted) return;
    if (policy.canDelete(txn).allowed) {
      return delete(policy: policy, txn: txn, reason: DeleteReason.inputError);
    }
    final withdrawn = txn.memberEmail == policy.email &&
        await _repo.withdrawUnsent(
          id,
          policy.email,
          reasonCode: DeleteReason.inputError.code,
        );
    if (!withdrawn) {
      throw AccessDenied('Sudah terkirim. Minta admin menghapusnya');
    }
  }

  /// Rekap alasan hapus per sumber transaksi (hanya admin yang melihatnya).
  Future<Map<(DeleteReason, String), int>> deleteReasonCounts() =>
      _repo.deleteReasonCounts();
}

/// Kata kunci cari: dipisah koma, spasi di tepi dibuang, kosong diabaikan.
List<String> searchTerms(String query) => [
      for (final part in query.split(','))
        if (part.trim().isNotEmpty) part.trim(),
    ];
