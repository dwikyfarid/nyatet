import '../data/database/app_database.dart';

/// Hasil evaluasi hak akses satu aksi pada satu transaksi.
class AccessDecision {
  const AccessDecision.allow()
      : allowed = true,
        reason = null;
  const AccessDecision.deny(String this.reason) : allowed = false;

  final bool allowed;

  /// Alasan penolakan dalam bahasa user (dipakai di UI & snackbar).
  final String? reason;

  @override
  String toString() => allowed ? 'allow' : 'deny($reason)';
}

/// Hak akses transaksi sesuai D-03 / D-05, ditulis sebagai satu tempat
/// kebenaran yang dipakai UI **dan** diuji — supaya aturan role tidak
/// tersebar sebagai `if` di banyak layar.
///
/// Catatan: ini penegakan sisi klien. Server (Apps Script) tetap penegak
/// utama dan menolak permintaan yang melanggar aturan yang sama.
class AccessPolicy {
  const AccessPolicy({
    required this.email,
    required this.role,
    this.now,
    this.memberEditWindow = const Duration(days: 7),
    this.privateWallet = false,
  });

  final String email;
  final String role;

  /// Waktu acuan (bisa diinjeksi untuk pengujian batas 7 hari).
  final DateTime? now;

  /// Batas edit anggota: 7 hari sejak transaksi **dibuat** (D-05).
  final Duration memberEditWindow;

  /// Dompet yang sedang dibuka: Pribadi (true) atau Keluarga (false).
  /// Transaksi dompet lain tidak pernah terlihat; transaksi pribadi hanya
  /// milik pengguna ini (Neon 0004 menegakkan hal yang sama di server).
  final bool privateWallet;

  bool get isAdmin => role == MemberRole.admin;

  /// Pengguna ini yang mengatur gelas & tuang di dompet terbuka.
  bool get canManagePockets => privateWallet || isAdmin;

  /// Salinan untuk dompet lain.
  AccessPolicy forWallet({required bool private}) => AccessPolicy(
        email: email,
        role: role,
        now: now,
        memberEditWindow: memberEditWindow,
        privateWallet: private,
      );

  AccessDecision canView(Transaction t) {
    if (t.isPrivate != privateWallet) {
      return AccessDecision.deny(privateWallet
          ? 'Transaksi keluarga ada di dompet Keluarga'
          : 'Transaksi pribadi ada di dompet Pribadi');
    }
    if (t.isPrivate) {
      return t.memberEmail == email
          ? const AccessDecision.allow()
          : const AccessDecision.deny('Transaksi pribadi milik orang lain');
    }
    if (isAdmin) return const AccessDecision.allow();
    if (t.memberEmail == email) return const AccessDecision.allow();
    return const AccessDecision.deny(
        'Anggota hanya melihat transaksinya sendiri');
  }

  AccessDecision canCreate() => const AccessDecision.allow();

  /// Transaksi yang mengubah dana tujuan (D-23). Koreksi hanya oleh admin
  /// supaya progres tujuan tidak bisa diturunkan diam-diam oleh anggota.
  static const Set<String> goalTransactionTypes = {
    TransactionType.goalDeposit,
    TransactionType.goalWithdrawal,
  };

  static const String goalCorrectionReason =
      'Setoran tujuan hanya bisa dikoreksi admin.';

  AccessDecision canEdit(Transaction t) {
    if (t.isPrivate) return _ownPrivate(t);
    if (isAdmin) return const AccessDecision.allow();
    if (goalTransactionTypes.contains(t.type)) {
      return const AccessDecision.deny(goalCorrectionReason);
    }
    if (t.memberEmail != email) {
      return const AccessDecision.deny(
          'Hanya transaksi sendiri yang bisa diedit');
    }
    final created = t.createdAt;
    final reference = now ?? DateTime.now();
    if (reference.difference(created) > memberEditWindow) {
      return const AccessDecision.deny(
        'Transaksi lebih dari 7 hari sejak dibuat tidak bisa diedit',
      );
    }
    return const AccessDecision.allow();
  }

  AccessDecision canDelete(Transaction t) {
    if (t.isPrivate) return _ownPrivate(t);
    if (isAdmin) return const AccessDecision.allow();
    // D-23: alasan khusus untuk transaksi tujuan, bukan pesan umum.
    if (goalTransactionTypes.contains(t.type)) {
      return const AccessDecision.deny(goalCorrectionReason);
    }
    return const AccessDecision.deny('Anggota tidak bisa menghapus transaksi');
  }

  /// Ukuran gelas (alokasi): admin di dompet Keluarga, pemilik di Pribadi.
  AccessDecision canManageAllocations() => canManagePockets
      ? const AccessDecision.allow()
      : const AccessDecision.deny(
          'Hanya admin yang mengelola kategori & budget');

  /// Hanya admin yang mengelola kategori & budget (D-03).
  AccessDecision canManageCategories() => isAdmin
      ? const AccessDecision.allow()
      : const AccessDecision.deny(
          'Hanya admin yang mengelola kategori & budget');

  AccessDecision canManageGoals() => isAdmin
      ? const AccessDecision.allow()
      : const AccessDecision.deny('Hanya admin yang mengelola tujuan dana');

  AccessDecision _ownPrivate(Transaction t) => t.memberEmail == email
      ? const AccessDecision.allow()
      : const AccessDecision.deny('Transaksi pribadi milik orang lain');
}
