import 'package:drift/drift.dart' show OrderingTerm;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../config/dev_tools.dart';
import '../data/database/app_database.dart';
import '../data/repository/draft_repository.dart';
import '../data/repository/transaction_repository.dart';
import '../domain/access_policy.dart';
import '../domain/allocation_repository.dart';
import '../domain/budget_repository.dart';
import '../domain/delete_reason.dart';
import '../domain/edit_history.dart';
import '../domain/period_report.dart';
import '../domain/pocket/family_settings_repository.dart';
import '../domain/pocket/pocket_ledger.dart';
import '../domain/pocket/pocket_repository.dart';
import '../domain/report_service.dart';
import '../domain/search_service.dart';
import '../domain/transaction_filters.dart';
import '../domain/transaction_service.dart';
import '../ocr/fallback_ocr_engine.dart';
import '../ocr/mlkit_ocr_engine.dart';
import '../ocr/ocr_models.dart';
import '../ocr/paddle_ocr_engine.dart';
import '../ocr/receipt_scan_service.dart';
import '../update/apk_bridge.dart';
import '../update/github_api.dart';
import '../update/update_models.dart';
import '../update/update_service.dart';

/// D-47: status alat uji (Menu pengujian). Bisa di-override di widget test.
final devToolsEnabledProvider = Provider<bool>((ref) => kDevToolsEnabled);

/// Database tunggal selama aplikasi hidup.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});

/// Riwayat edit satu transaksi (hanya bila sesi boleh melihatnya).
final editHistoryProvider =
    FutureProvider.autoDispose.family<List<HistoryEntry>, String>(
  (ref, txnId) => EditHistory(ref.watch(databaseProvider))
      .historyFor(txnId, policy: ref.watch(accessPolicyProvider)),
);

final transactionRepositoryProvider = Provider<TransactionRepository>(
  (ref) => TransactionRepository(ref.watch(databaseProvider)),
);

final draftRepositoryProvider = Provider<DraftRepository>(
  (ref) => DraftRepository(
    ref.watch(databaseProvider),
    ref.watch(transactionRepositoryProvider),
  ),
);

/// F5: PP-OCR (arm64) dulu, ML Kit sebagai cadangan. Keduanya offline.
final ocrEngineProvider = Provider<OcrEngine>((ref) {
  final engine = FallbackOcrEngine(
    primary: PaddleOcrEngine.isSupported ? PaddleOcrEngine() : null,
    fallback: MlKitOcrEngine(),
  );
  ref.onDispose(engine.dispose);
  return engine;
});

final receiptScanServiceProvider = Provider<ReceiptScanService>(
  (ref) => ReceiptScanService(ref.watch(ocrEngineProvider)),
);

final transactionServiceProvider = Provider<TransactionService>(
  (ref) => TransactionService(
    ref.watch(databaseProvider),
    ref.watch(transactionRepositoryProvider),
    ref.watch(pocketRepositoryProvider),
  ),
);

/// Identitas berjalan. F1 (login Google) belum dibangun, jadi sesi lokal
/// memakai admin default; role bisa diganti untuk menguji hak akses anggota.
class Session {
  const Session({required this.email, required this.role, this.name = ''});

  final String email;
  final String role;
  final String name;

  AccessPolicy get policy => AccessPolicy(email: email, role: role);

  bool get isAdmin => role == MemberRole.admin;

  Session copyWith({String? email, String? role, String? name}) => Session(
        email: email ?? this.email,
        role: role ?? this.role,
        name: name ?? this.name,
      );
}

final sessionProvider = StateProvider<Session>(
  (ref) => const Session(
    email: 'bapak@example.com',
    role: MemberRole.admin,
    name: 'Bapak',
  ),
);

final accessPolicyProvider = Provider<AccessPolicy>(
  (ref) => ref.watch(sessionProvider).policy,
);

/// Kata kunci pencarian transaksi (UX-03).
final searchQueryProvider = StateProvider<String>((ref) => '');

/// Daftar transaksi yang boleh dilihat sesi berjalan.
final visibleTransactionsProvider = FutureProvider<List<Transaction>>((ref) {
  final service = ref.watch(transactionServiceProvider);
  final policy = ref.watch(accessPolicyProvider);
  final query = ref.watch(searchQueryProvider);
  return service.listVisible(policy, query: query);
});

/// Nama tampilan per email anggota (baris transaksi menampilkan nama,
/// bukan email). Email tanpa baris anggota memakai bagian sebelum `@`.
final memberNamesProvider = FutureProvider<Map<String, String>>((ref) async {
  final db = ref.watch(databaseProvider);
  final rows = await db.select(db.members).get();
  return {for (final m in rows) m.email: m.name};
});

String memberLabel(Map<String, String> names, String email) =>
    names[email] ?? email.split('@').first;

/// Antrean draf notifikasi (F4).
final draftQueueProvider = FutureProvider<List<TransactionDraft>>(
  (ref) => ref.watch(draftRepositoryProvider).listQueue(),
);

/// Draf yang masih menunggu keputusan — sumber angka progres "x dari y".
final pendingDraftsProvider = FutureProvider<List<TransactionDraft>>(
  (ref) => ref.watch(draftRepositoryProvider).listPending(),
);

/// Daftar kategori aktif (dipakai pemilih kategori, alokasi, cockpit).
final categoriesProvider = FutureProvider<List<Category>>((ref) async {
  final db = ref.watch(databaseProvider);
  return (db.select(db.categories)
        ..where((c) => c.isActive.equals(true))
        ..orderBy([(c) => OrderingTerm.asc(c.name)]))
      .get();
});

final reportServiceProvider = Provider<ReportService>(
  (ref) => ReportService(ref.watch(databaseProvider)),
);

final allocationRepositoryProvider = Provider<AllocationRepository>(
  (ref) => AllocationRepository(
    ref.watch(databaseProvider),
    ref.watch(reportServiceProvider),
    ref.watch(pocketRepositoryProvider),
    ref.watch(familySettingsProvider),
  ),
);

/// Bulan yang sedang dilihat (cockpit, alokasi). Format `YYYY-MM`.
final budgetRepositoryProvider = Provider<BudgetRepository>(
  (ref) => BudgetRepository(
    ref.watch(databaseProvider),
    ref.watch(reportServiceProvider),
    ref.watch(pocketRepositoryProvider),
  ),
);

/// Setelan keluarga (perkiraan pemasukan, saldo pembuka, cutover kantong).
final familySettingsProvider = Provider<FamilySettingsRepository>(
  (ref) => FamilySettingsRepository(ref.watch(databaseProvider)),
);

final pocketRepositoryProvider = Provider<PocketRepository>(
  (ref) => PocketRepository(
    ref.watch(databaseProvider),
    ref.watch(familySettingsProvider),
  ),
);

/// Saldo kas + kantong; disegarkan bersama [cashSummaryProvider].
final pocketBalancesProvider = FutureProvider<PocketBalances>(
  (ref) => ref.watch(pocketRepositoryProvider).balances(
        ref.watch(accessPolicyProvider),
      ),
);

/// Kategori + budget + terpakai bulan berjalan (F7/L8).
/// F15: chip status kategori di L8 (aktif / nonaktif).
final budgetShowInactiveProvider = StateProvider<bool>((ref) => false);

final budgetStatusProvider = FutureProvider<List<CategoryBudgetStatus>>((ref) {
  return ref.watch(budgetRepositoryProvider).status(
        ref.watch(accessPolicyProvider),
        ref.watch(selectedMonthProvider),
        includeInactive: ref.watch(budgetShowInactiveProvider),
      );
});

final selectedMonthProvider = StateProvider<String>(
  (ref) => ReportService.monthKey(DateTime.now()),
);

/// Satu tempat untuk menyegarkan semua angka uang setelah mutasi.
/// Kalau hanya daftar transaksi yang di-invalidate, cockpit tetap menampilkan
/// angka lama sampai aplikasi dibuka ulang (D-16/D-17). Daftar ini satu-satunya
/// sumber untuk kedua varian (WidgetRef & ProviderContainer); provider yang
/// diturunkan dari provider di bawah (mis. `filteredTransactionsProvider`)
/// ikut segar lewat `watch`.
List<ProviderOrFamily> get moneyProviders => [
      visibleTransactionsProvider,
      cashSummaryProvider,
      pocketBalancesProvider,
      unallocatedProvider,
      allocationRowsProvider,
      categorySpendProvider,
      goalsProvider,
      goalHistoryProvider,
      budgetStatusProvider,
      draftQueueProvider,
      pendingDraftsProvider,
      globalSearchProvider,
      dashboardDataProvider,
      dashboardGroupsProvider,
      periodRowsProvider,
    ];

extension MoneyRefresh on WidgetRef {
  /// Dipakai layar setelah simpan/ubah/hapus transaksi.
  void refreshMoneyProviders() {
    for (final p in moneyProviders) {
      invalidate(p);
    }
  }
}

extension MoneyRefreshContainer on ProviderContainer {
  /// Varian untuk uji provider tanpa widget.
  void refreshMoneyProviders() {
    for (final p in moneyProviders) {
      invalidate(p);
    }
  }
}

/// Tab aktif beranda (indeks logis tetap): 0 beranda, 1 transaksi,
/// 2 alokasi, 3 tujuan. Saat Alokasi disembunyikan (lihat
/// [allocationVisibleProvider]) indeks 2 tidak dipakai, indeks lain tetap.
final homeTabProvider = StateProvider<int>((ref) => 0);

/// Saklar admin: anak boleh melihat Alokasi (default nonaktif). Disimpan
/// lokal di SharedPreferences.
// TODO(sync): pindahkan ke pengaturan keluarga yang disinkronkan setelah
// backend D-39 terbit; saat ini hanya per perangkat.
class ShowAllocationToChildNotifier extends StateNotifier<bool> {
  ShowAllocationToChildNotifier({bool? initial}) : super(initial ?? false) {
    if (initial == null) _load();
  }

  static const prefsKey = 'show_allocation_to_child';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getBool(prefsKey);
      if (v != null && mounted) state = v;
    } catch (_) {
      // Prefs tak terbaca: tetap pada default nonaktif.
    }
  }

  Future<void> set(bool value) async {
    state = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefsKey, value);
  }
}

final showAllocationToChildProvider =
    StateNotifierProvider<ShowAllocationToChildNotifier, bool>(
  (ref) => ShowAllocationToChildNotifier(),
);

/// Apakah Alokasi tampil untuk role saat ini: admin selalu, anak hanya bila
/// saklar aktif.
final allocationVisibleProvider = Provider<bool>(
  (ref) =>
      ref.watch(sessionProvider).isAdmin ||
      ref.watch(showAllocationToChildProvider),
);

final cashSummaryProvider = FutureProvider<CashSummary>((ref) {
  final service = ref.watch(reportServiceProvider);
  final policy = ref.watch(accessPolicyProvider);
  final monthKey = ref.watch(selectedMonthProvider);
  return service.summary(policy, DateTime.parse('$monthKey-01'));
});

final unallocatedProvider = FutureProvider<double>((ref) {
  final service = ref.watch(reportServiceProvider);
  final policy = ref.watch(accessPolicyProvider);
  final monthKey = ref.watch(selectedMonthProvider);
  return service.unallocated(policy, DateTime.parse('$monthKey-01'));
});

final allocationRowsProvider = FutureProvider<List<Budget>>((ref) {
  final repo = ref.watch(allocationRepositoryProvider);
  return repo.allocationsFor(ref.watch(selectedMonthProvider));
});

/// F7: terpakai per kategori pada bulan terpilih (keranjang `terpakai` saja).
final categorySpendProvider = FutureProvider<Map<String, double>>((ref) async {
  final service = ref.watch(reportServiceProvider);
  final policy = ref.watch(accessPolicyProvider);
  final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');
  final groups = await service.byCategory(policy, month, Basket.terpakai);
  return {for (final g in groups) g.id: g.total};
});

final goalsProvider = FutureProvider<List<GoalProgress>>((ref) {
  final repo = ref.watch(allocationRepositoryProvider);
  return repo.goalsWithProgress(ref.watch(accessPolicyProvider));
});

// ---------------------------------------------------------------------------
// REL-03/REL-04 — cek update hanya untuk build sideload. Build `play`
// meng-override [updateEnabledProvider] menjadi false dan tidak pernah
// membaca [updateServiceProvider], jadi tidak ada permintaan ke api.github.com.
// ---------------------------------------------------------------------------

final updateEnabledProvider = Provider<bool>((ref) => true);

Future<InstalledVersion> _installedVersion() async {
  final info = await PackageInfo.fromPlatform();
  return InstalledVersion(
    versionName: info.version,
    versionCode: int.tryParse(info.buildNumber) ?? 0,
  );
}

final installedVersionProvider = FutureProvider<InstalledVersion>(
  (ref) => _installedVersion(),
);

final updateServiceProvider = Provider<UpdateService>(
  (ref) => UpdateService(
    api: GitHubUpdateApi(),
    bridge: const MethodChannelApkBridge(),
    installedVersion: _installedVersion,
    store: PrefsUpdateStore(),
    network: const ConnectivityProbe(),
  ),
);

// ---------------------------------------------------------------------------
// F15/D-50 — cari global + filter per layar (semua dari data lokal)
// ---------------------------------------------------------------------------

final searchServiceProvider = Provider<SearchService>(
  (ref) => SearchService(ref.watch(databaseProvider)),
);

final globalQueryProvider = StateProvider<String>((ref) => '');

final globalSearchProvider = FutureProvider<GlobalSearchResult>((ref) {
  final query = ref.watch(globalQueryProvider).trim();
  if (query.isEmpty) {
    return const GlobalSearchResult(
      query: '',
      transactions: [],
      categories: [],
      goals: [],
      members: [],
    );
  }
  return ref
      .watch(searchServiceProvider)
      .search(ref.watch(accessPolicyProvider), query);
});

/// Filter transaksi (L3). null = Semua.
final txTypeFilterProvider = StateProvider<String?>((ref) => null);
final txSourceFilterProvider = StateProvider<String?>((ref) => null);
final txCategoryFilterProvider = StateProvider<String?>((ref) => null);
final txMemberFilterProvider = StateProvider<String?>((ref) => null);
final txSortProvider = StateProvider<TxSort>((ref) => TxSort.dateDesc);

/// F15/D-16: posisi gulir daftar transaksi disimpan supaya hasil cari yang
/// mengetuk "anggota" mendarat di posisi/filter yang sama, bukan beranda reset.
final txScrollOffsetProvider = StateProvider<double>((ref) => 0);

/// Pilihan anggota untuk panel filter (dari data lokal).
final txMemberChoicesProvider = FutureProvider<List<String>>((ref) async {
  final rows = await ref.watch(visibleTransactionsProvider.future);
  return rows.map((t) => t.memberEmail).toSet().toList()..sort();
});

/// Daftar transaksi setelah filter + urutan layar.
final filteredTransactionsProvider = FutureProvider<List<Transaction>>(
  (ref) async {
    final rows = await ref.watch(visibleTransactionsProvider.future);
    // Chip bulan global (SPEC v2 §7.1): daftar ikut bulan terpilih.
    final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');
    final next = DateTime(month.year, month.month + 1);
    final inMonth = rows.where((t) {
      final d = t.date.toLocal();
      return !d.isBefore(month) && d.isBefore(next);
    }).toList();
    return applyTransactionFilters(
      inMonth,
      type: ref.watch(txTypeFilterProvider),
      source: ref.watch(txSourceFilterProvider),
      categoryId: ref.watch(txCategoryFilterProvider),
      memberEmail: ref.watch(txMemberFilterProvider),
      sort: ref.watch(txSortProvider),
    );
  },
);

/// Sumber "sekarang" tunggal untuk perhitungan berbasis waktu (mis. sisa bulan
/// tenggat tujuan). Tes menimpanya dengan jam beku.
final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Riwayat setoran/penarikan satu tujuan (hanya yang boleh dilihat role).
final goalHistoryProvider =
    FutureProvider.autoDispose.family<List<Transaction>, String>((ref, goalId) {
  final repo = ref.watch(allocationRepositoryProvider);
  return repo.goalTransactions(ref.watch(accessPolicyProvider), goalId);
});

/// Agregasi periode Dashboard (U8a), memakai [nowProvider] agar bisa dibekukan.
final periodReportProvider = Provider<PeriodReport>(
  (ref) => PeriodReport(
    ref.watch(reportServiceProvider),
    now: ref.watch(nowProvider),
  ),
);

// ---------------------------------------------------------------------------
// U8 — Dashboard + Level drill
// ---------------------------------------------------------------------------

/// Segmented `Tahun | Bulan | Minggu | Hari` (diingat selama app hidup).
final dashboardViewProvider =
    StateProvider<PeriodView>((ref) => PeriodView.month);

/// Pilihan `Lihat per` (D-61), terpisah dari periode dan ikut diingat.
final lihatPerProvider = StateProvider<LihatPer>((ref) => LihatPer.anggota);

/// Kunci periode Dashboard: skala + tanggal jangkar (00:00 lokal).
typedef PeriodKey = ({PeriodView view, DateTime anchor});

/// Isi Dashboard satu periode: bucket chart, 4 keranjang + pembanding, dan
/// transaksi hari (hanya tampilan Hari).
class DashboardData {
  const DashboardData({
    required this.buckets,
    required this.totals,
    required this.dayRows,
  });

  final List<PeriodBucket> buckets;
  final PeriodTotals totals;

  /// Transaksi hari berkeranjang (tanpa transfer), urut jam naik.
  final List<Transaction> dayRows;

  /// Jumlah transaksi berkeranjang (transfer tidak dihitung, sama dengan
  /// `PeriodBucket.txCount`).
  int get txCount => buckets.isEmpty
      ? dayRows.length
      : buckets.fold(0, (n, b) => n + b.txCount);
}

final dashboardDataProvider =
    FutureProvider.autoDispose.family<DashboardData, PeriodKey>(
  (ref, key) async {
    final report = ref.watch(periodReportProvider);
    final policy = ref.watch(accessPolicyProvider);
    final buckets = await report.buckets(policy, key.view, key.anchor);
    final totals = await report.totals(policy, key.view, key.anchor);
    // Satu definisi hitungan: hanya transaksi berkeranjang (transfer tidak
    // ikut), sama dengan `PeriodBucket.txCount` dan Level drill.
    final day = key.view == PeriodView.day
        ? (await report.dayTransactions(policy, key.anchor))
            .where((t) => basketOf(t.type) != null)
            .toList()
        : const <Transaction>[];
    return DashboardData(buckets: buckets, totals: totals, dayRows: day);
  },
);

/// Baris grup `Lihat per` untuk satu periode.
final dashboardGroupsProvider = FutureProvider.autoDispose.family<
    List<GroupTotal>, ({PeriodView view, DateTime anchor, LihatPer per})>(
  (ref, key) => ref.watch(periodReportProvider).groupBy(
        ref.watch(accessPolicyProvider),
        key.view,
        key.anchor,
        key.per,
      ),
);

/// Transaksi satu periode `[start, end)` untuk Level drill (filter di layar).
final periodRowsProvider = FutureProvider.autoDispose
    .family<List<Transaction>, ({DateTime start, DateTime end})>(
  (ref, r) => ref
      .watch(reportServiceProvider)
      .rangeRows(ref.watch(accessPolicyProvider), r.start, r.end),
);

/// Posisi gulir Level drill per level+filter (`LevelDrillArgs`); breadcrumb
/// naik level memulihkannya. Peta biasa: menulis offset tiap gulir tidak
/// perlu memberi tahu siapa pun.
final levelDrillScrollProvider = Provider<Map<Object, double>>((ref) => {});

/// Rekap alasan hapus per sumber (admin). Dimuat ulang tiap layar dibuka.
final deleteReasonCountsProvider =
    FutureProvider.autoDispose<Map<(DeleteReason, String), int>>(
  (ref) => ref.watch(transactionServiceProvider).deleteReasonCounts(),
);
