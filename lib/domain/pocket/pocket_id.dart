/// Identitas sebuah kantong uang: Belum dibagi, kantong kategori, atau tujuan.
sealed class PocketId {
  const PocketId();

  /// Menerjemahkan hasil [encode] kembali menjadi [PocketId].
  static PocketId decode(String raw) {
    if (raw.startsWith('cat:')) return CategoryPocket(raw.substring(4));
    if (raw.startsWith('goal:')) return GoalPocket(raw.substring(5));
    return const Unallocated();
  }

  /// Bentuk teks stabil untuk disimpan: `unallocated`, `cat:<id>`, `goal:<id>`.
  String encode();
}

/// Kantong "Belum dibagi".
final class Unallocated extends PocketId {
  const Unallocated();

  @override
  String encode() => 'unallocated';

  @override
  bool operator ==(Object other) => other is Unallocated;

  @override
  int get hashCode => 0x756e616c;
}

/// Kantong milik satu kategori pengeluaran.
final class CategoryPocket extends PocketId {
  const CategoryPocket(this.categoryId);

  /// Id kategori ('' berarti tanpa kategori).
  final String categoryId;

  @override
  String encode() => 'cat:$categoryId';

  @override
  bool operator ==(Object other) =>
      other is CategoryPocket && other.categoryId == categoryId;

  @override
  int get hashCode => Object.hash('cat', categoryId);
}

/// Kantong milik satu tujuan tabungan.
final class GoalPocket extends PocketId {
  const GoalPocket(this.goalId);

  /// Id tujuan.
  final String goalId;

  @override
  String encode() => 'goal:$goalId';

  @override
  bool operator ==(Object other) =>
      other is GoalPocket && other.goalId == goalId;

  @override
  int get hashCode => Object.hash('goal', goalId);
}
