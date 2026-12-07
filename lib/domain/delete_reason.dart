/// Alasan menghapus transaksi. Kode disimpan di `transactions.delete_reason`
/// dan ikut tersinkron, jadi kode tidak boleh diubah.
enum DeleteReason {
  duplicate('duplicate', 'Dobel'),
  misparse('misparse', 'Salah baca notifikasi'),
  ownTransfer('own_transfer', 'Transfer ke rekening sendiri'),
  cancelled('cancelled', 'Batal / gagal / refund'),
  notFamily('not_family', 'Bukan uang keluarga'),
  inputError('input_error', 'Salah input / uji coba'),
  other('other', 'Lainnya (catatan wajib)');

  const DeleteReason(this.code, this.label);

  /// Kode stabil yang ditulis ke database.
  final String code;

  /// Teks untuk pengguna.
  final String label;

  /// Kode tak dikenal (mis. dari versi app lain) menjadi `null`.
  static DeleteReason? fromCode(String? code) {
    for (final r in values) {
      if (r.code == code) return r;
    }
    return null;
  }
}
