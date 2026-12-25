import 'package:drift/drift.dart' show OrderingTerm, ComparableExpr;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'v2/tokens.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../config/dev_tools.dart';
import '../config/neon_config.dart';
import '../data/database/app_database.dart';
import '../data/onboarding/neon_onboarding_probe.dart';
import '../data/onboarding/onboarding_store.dart';
import '../data/remote/data_api_client.dart';
import '../data/remote/family_service.dart';
import '../data/remote/google_id_token.dart';
import '../data/remote/neon_auth_client.dart';
import '../data/notification/notification_bridge.dart';
import '../data/notification/notification_capture.dart';
import '../data/repository/draft_repository.dart';
import '../data/repository/transaction_repository.dart';
import '../domain/access_policy.dart';
import '../domain/allocation_repository.dart';
import '../domain/onboarding/onboarding_step.dart';
import '../domain/budget_repository.dart';
import '../domain/daily_allowance.dart';
import '../domain/delete_reason.dart';
import '../domain/edit_history.dart';
import '../domain/income_average.dart';
import '../domain/period_report.dart';
import '../domain/pocket/family_settings_repository.dart';
import '../domain/pocket/pocket_id.dart';
import '../domain/gamification.dart';
import '../domain/pocket/pocket_ledger.dart';
import '../domain/pocket/pocket_repository.dart';
import '../domain/quick_entry.dart';
import '../domain/report_service.dart';
import '../domain/search_service.dart';
import '../domain/transaction_filters.dart';
import '../domain/transaction_service.dart';
import '../ocr/ocr_models.dart';
import '../ocr/ocr_engine_factory.dart';
import '../ocr/receipt_scan_service.dart';
import '../update/apk_bridge.dart';
import '../update/github_api.dart';
import '../update/update_models.dart';
import '../update/update_service.dart';
import 'widgets/vessel.dart' show GlassLooks;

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
  final engine = createOcrEngine();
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

/// Dompet yang dibuka: false = Keluarga, true = Pribadi (milik pengguna ini
/// saja). Semua repository uang, laporan, dan kebijakan akses mengikuti ini.
final privateWalletProvider = StateProvider<bool>((ref) => false);

/// Palet dompet Pribadi, disimpan per HP.
class WalletPaletteNotifier extends Notifier<WalletPalette> {
  static const prefsKey = 'wallet_palette';

  @override
  WalletPalette build() {
    _load();
    return WalletPalette.ungu;
  }

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(prefsKey);
      if (saved != null) state = WalletPalette.parse(saved);
    } catch (e) {
      debugPrint('Palet pribadi tak terbaca: $e');
    }
  }

  Future<void> set(WalletPalette palette) async {
    state = palette;
    try {
      await (await SharedPreferences.getInstance())
          .setString(prefsKey, palette.name);
    } catch (e) {
      debugPrint('Palet pribadi tak tersimpan: $e');
    }
  }
}

final walletPaletteProvider =
    NotifierProvider<WalletPaletteNotifier, WalletPalette>(
  WalletPaletteNotifier.new,
);

final accessPolicyProvider = Provider<AccessPolicy>(
  (ref) => ref
      .watch(sessionProvider)
      .policy
      .forWallet(private: ref.watch(privateWalletProvider)),
);

/// Kata kunci pencarian transaksi (UX-03).
final searchQueryProvider = StateProvider<String>((ref) => '');

/// Pengguna ini boleh membagi/menuang & mengubah gelas di dompet terbuka.
final canManagePocketsProvider = Provider<bool>(
  (ref) => ref.watch(accessPolicyProvider).canManagePockets,
);

/// Daftar transaksi yang boleh dilihat sesi berjalan.
final visibleTransactionsProvider = FutureProvider<List<Transaction>>((ref) {
  final service = ref.watch(transactionServiceProvider);
  final policy = ref.watch(accessPolicyProvider);
  final query = ref.watch(searchQueryProvider);
  return service.listVisible(policy, query: query);
});

/// Jembatan ke pembaca notifikasi Android; `bootstrap` memasang yang asli.
final notificationBridgeProvider =
    Provider<NotificationBridge>((ref) => const NoNotificationBridge());

/// Apakah build ini bisa membaca notifikasi. `false` di APK sideload dan web:
/// semua ajakan menyalakan catat otomatis disembunyikan.
final autoCaptureAvailableProvider = Provider<bool>((ref) => true);

/// Pengubah notifikasi bank/e-wallet menjadi draf (F3).
final notificationCaptureProvider = Provider<NotificationCapture>(
  (ref) => NotificationCapture(
    db: ref.watch(databaseProvider),
    drafts: ref.watch(draftRepositoryProvider),
    bridge: ref.watch(notificationBridgeProvider),
  ),
);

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

/// Riwayat pengguna ini untuk usulan catat cepat (tanpa kata kunci cari).
final recordHistoryProvider = FutureProvider<List<Transaction>>(
  (ref) => ref
      .watch(transactionServiceProvider)
      .listVisible(ref.watch(accessPolicyProvider)),
);

/// "Sering dicatat" di Beranda.
final frequentEntriesProvider = FutureProvider<List<FrequentEntry>>(
  (ref) async {
    final categories = await ref.watch(categoriesProvider.future);
    return frequentEntries(
      await ref.watch(recordHistoryProvider.future),
      now: ref.watch(nowProvider)(),
      categoryIds: {for (final c in categories) c.id},
    );
  },
);

/// Kategori draf: pilihan di draf, atau tebakan dari tempat yang sama.
final draftCategoryProvider =
    FutureProvider.autoDispose.family<String?, TransactionDraft>(
  (ref, draft) async =>
      draft.categoryId ??
      (draft.merchant == null
          ? null
          : await ref
              .watch(transactionServiceProvider)
              .guessCategoryForMerchant(draft.merchant!)),
);

/// Daftar kategori aktif (dipakai pemilih kategori, alokasi, cockpit).
final categoriesProvider = FutureProvider<List<Category>>((ref) async {
  final db = ref.watch(databaseProvider);
  return (db.select(db.categories)
        ..where((c) => c.isActive.equals(true))
        ..orderBy([(c) => OrderingTerm.asc(c.name)]))
      .get();
});

/// Bentuk dan warna tiap gelas, termasuk yang nonaktif (riwayatnya tampil).
final _glassLooksLoader = FutureProvider<GlassLooks>((ref) async {
  await ref.watch(categoriesProvider.future);
  final db = ref.watch(databaseProvider);
  return GlassLooks.from(await db.select(db.categories).get());
});

final glassLooksProvider = Provider<GlassLooks>(
  (ref) => ref.watch(_glassLooksLoader).value ?? const GlassLooks({}),
);

final reportServiceProvider = Provider<ReportService>(
  (ref) => ReportService(
    ref.watch(databaseProvider),
    isPrivate: ref.watch(privateWalletProvider),
  ),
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
/// Di dompet Pribadi, setelan yang sama dibaca dari `private_settings`.
final familySettingsProvider = Provider<FamilySettingsRepository>(
  (ref) => FamilySettingsRepository(
    ref.watch(databaseProvider),
    isPrivate: ref.watch(privateWalletProvider),
  ),
);

/// Setelan keluarga saja (saklar tampil-kantong), apa pun dompet terbuka.
final householdSettingsProvider = Provider<FamilySettingsRepository>(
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

/// Perkiraan pemasukan bulanan yang tersimpan; null bila belum diisi.
final incomeEstimateProvider = FutureProvider<double?>(
  (ref) => ref.watch(familySettingsProvider).incomeEstimate(),
);

/// Saran perkiraan pemasukan: median bulan penuh terakhir; null bila belum ada.
final incomeAverageProvider = FutureProvider<double?>((ref) async {
  // Sumber tak terfilter (kartu khusus admin; bukan hasil pencarian).
  final rows = await ref.watch(transactionRepositoryProvider).listActive();
  return medianMonthlyIncome(rows, ref.watch(nowProvider)());
});

/// Awal pemakaian kantong; null = keluarga belum menyelesaikan setup.
final cutoverProvider = FutureProvider<DateTime?>(
  (ref) => ref.watch(familySettingsProvider).cutover(),
);

/// Setoran tujuan lama (sebelum kantong) yang akan dibawa ke kantong tujuan
/// saat setup; sudah termasuk dalam "Uang yang ada sekarang".
final carriedGoalSavingsProvider = FutureProvider<double>((ref) async {
  final carry = await ref.watch(pocketRepositoryProvider).carriedGoalSavings();
  return carry.values.fold<double>(0, (a, b) => a + b);
});

/// Satu baris daftar kantong di Beranda.
class PocketEntry {
  const PocketEntry({
    required this.id,
    required this.name,
    required this.balance,
    required this.monthAllocation,
    this.isPrivate = false,
    this.isActive = true,
  });

  final PocketId id;
  final String name;
  final double balance;

  /// Alokasi kategori / setoran bulanan tujuan untuk bulan terpilih.
  final double monthAllocation;

  /// Milik dompet Pribadi.
  final bool isPrivate;

  /// Kategori/tujuan masih aktif (bisa dicatat).
  final bool isActive;
}

/// Kantong aktif (1 kategori `out` aktif, 1 tujuan aktif) plus kantong
/// nonaktif yang saldonya belum nol, urut kategori lalu tujuan.
final pocketEntriesProvider = FutureProvider<List<PocketEntry>>((ref) async {
  final db = ref.watch(databaseProvider);
  final repo = ref.watch(pocketRepositoryProvider);
  final balances = await ref.watch(pocketBalancesProvider.future);
  final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');
  final cats = await (db.select(db.categories)
        ..where((c) => c.type.equals(TransactionType.outFlow))
        ..orderBy([(c) => OrderingTerm.asc(c.name)]))
      .get();
  // Wishlist hanya di dompet Keluarga.
  final goals = repo.isPrivate
      ? const <Goal>[]
      : await (db.select(db.goals)
            ..where((g) => g.isDeleted.equals(false))
            ..orderBy([(g) => OrderingTerm.asc(g.name)]))
          .get();
  final out = <PocketEntry>[];
  final seen = <PocketId>{};
  for (final c in cats) {
    final id = CategoryPocket(c.id);
    final bal = balances.byPocket[id] ?? 0;
    if (!c.isActive && bal.abs() < 0.005) continue;
    seen.add(id);
    out.add(PocketEntry(
      id: id,
      name: c.name,
      balance: bal,
      monthAllocation: await repo.allocationFor(c.id, month),
      isPrivate: repo.isPrivate,
      isActive: c.isActive,
    ));
  }
  for (final g in goals) {
    final id = GoalPocket(g.id);
    final bal = balances.byPocket[id] ?? 0;
    if (g.status != 'active' && bal.abs() < 0.005) continue;
    seen.add(id);
    out.add(PocketEntry(
      id: id,
      name: g.name,
      balance: bal,
      monthAllocation: g.status == 'active' ? g.monthlyAllocation : 0,
      isActive: g.status == 'active',
    ));
  }
  for (final e in balances.byPocket.entries) {
    if (seen.contains(e.key) || e.value.abs() < 0.005) continue;
    out.add(PocketEntry(
      id: e.key,
      name: 'Tanpa kategori',
      balance: e.value,
      monthAllocation: 0,
      isPrivate: repo.isPrivate,
      isActive: false,
    ));
  }
  return out;
});

/// Satu baris riwayat kantong: transaksi atau pemindahan uang.
class PocketActivity {
  const PocketActivity.txn(Transaction this.txn) : move = null;
  const PocketActivity.move(PocketMove this.move) : txn = null;

  final Transaction? txn;
  final PocketMove? move;

  DateTime get when => txn?.date ?? move!.date;
}

/// Transaksi + pemindahan yang menyentuh satu kantong sejak awal pemakaian,
/// terbaru di atas. Anggota hanya mendapat transaksinya sendiri
/// ([AccessPolicy.canView]).
final pocketActivityProvider = FutureProvider.autoDispose
    .family<List<PocketActivity>, PocketId>((ref, id) async {
  final db = ref.watch(databaseProvider);
  final policy = ref.watch(accessPolicyProvider);
  final cutover = await ref.watch(familySettingsProvider).cutover();
  if (cutover == null) return const [];
  final txns = await (db.select(db.transactions)
        ..where((t) => t.isDeleted.equals(false)))
      .get();
  final moves = await (db.select(db.pocketMoves)
        ..where((m) => m.isDeleted.equals(false))
        ..where((m) => m.isPrivate.equals(policy.privateWallet)))
      .get();
  bool belongs(Transaction t) => switch (id) {
        Unallocated() => t.type == TransactionType.inFlow,
        GoalPocket(:final goalId) =>
          t.type == TransactionType.outFlow && t.goalId == goalId,
        CategoryPocket(:final categoryId) =>
          t.type == TransactionType.outFlow &&
              t.goalId == null &&
              (t.categoryId ?? '') == categoryId,
      };
  final key = id.encode();
  final rows = <PocketActivity>[
    for (final t in txns)
      if (countsSinceCutover(t, cutover) &&
          belongs(t) &&
          policy.canView(t).allowed)
        PocketActivity.txn(t),
    // Semua move dibuat sejak setup, jadi ikut tanpa saring tanggal (sama
    // dengan computePockets).
    for (final m in moves)
      if (m.fromPocket == key || m.toPocket == key) PocketActivity.move(m),
  ]..sort((a, b) => b.when.compareTo(a.when));
  return rows;
});

/// Transaksi masuk/keluar sejak awal pemakaian kantong (dasar sheet Total
/// kas): [count] semua transaksi, [top] hanya yang boleh dilihat peran ini,
/// terbaru di atas.
class TotalKasActivity {
  const TotalKasActivity({required this.count, required this.top});

  final int count;
  final List<Transaction> top;
}

final totalKasActivityProvider = FutureProvider.autoDispose<TotalKasActivity>(
  (ref) async {
    final db = ref.watch(databaseProvider);
    final policy = ref.watch(accessPolicyProvider);
    final cutover = await ref.watch(familySettingsProvider).cutover();
    if (cutover == null) return const TotalKasActivity(count: 0, top: []);
    final rows = (await (db.select(db.transactions)
              ..where((t) => t.isDeleted.equals(false))
              ..where((t) => t.isPrivate.equals(policy.privateWallet))
              ..where((t) => t.type
                  .isIn([TransactionType.inFlow, TransactionType.outFlow])))
            .get())
        .where((t) => countsSinceCutover(t, cutover))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return TotalKasActivity(
      count: rows.length,
      top: [
        for (final t in rows)
          if (policy.canView(t).allowed) t,
      ],
    );
  },
  // Dibaca sekali saat sheet dibuka: gagal langsung dilaporkan (snackbar),
  // tanpa menunggu percobaan ulang.
  retry: (_, __) => null,
);

/// Jatah hari ini beserta belanja hari ini yang dihitung di dalamnya
/// ([rows] hanya yang boleh dilihat role). Null = belum ada gelas harian.
final dailyAllowanceProvider = FutureProvider<
    ({DailyAllowance allowance, int count, List<Transaction> rows})?>(
  (ref) async {
    final db = ref.watch(databaseProvider);
    final policy = ref.watch(accessPolicyProvider);
    final now = ref.watch(nowProvider)();
    final cutover = await ref.watch(cutoverProvider.future);
    if (cutover == null) return null;
    final glasses = {
      for (final e in await ref.watch(pocketEntriesProvider.future))
        if (e.id case CategoryPocket(:final categoryId)
            when e.isActive &&
                isDailyGlass(e.name) &&
                (e.monthAllocation > 0 || e.balance.abs() > 0.005))
          categoryId: (name: e.name, balance: e.balance),
    };
    if (glasses.isEmpty) return null;
    final today = (await (db.select(db.transactions)
              ..where((t) => t.isDeleted.equals(false))
              ..where((t) => t.isPrivate.equals(policy.privateWallet))
              ..where((t) => t.type.equals(TransactionType.outFlow))
              ..where((t) => t.goalId.isNull())
              ..where((t) => t.categoryId.isIn(glasses.keys)))
            .get())
        .where((t) =>
            t.date.year == now.year &&
            t.date.month == now.month &&
            t.date.day == now.day &&
            countsSinceCutover(t, cutover))
        .toList();
    return (
      allowance: DailyAllowance(
        glasses: glasses.values.toList(),
        spentToday: today.fold(0, (a, t) => a + t.amount),
        daysLeft: daysLeftInMonth(now),
      ),
      count: today.length,
      rows: [
        for (final t in today)
          if (policy.canView(t).allowed) t,
      ],
    );
  },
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
      recordHistoryProvider,
      cashSummaryProvider,
      pocketBalancesProvider,
      pocketEntriesProvider,
      dailyAllowanceProvider,
      pocketActivityProvider,
      totalKasActivityProvider,
      tuangMovesProvider,
      cutoverProvider,
      showAllocationToChildProvider,
      unallocatedProvider,
      allocationRowsProvider,
      categorySpendProvider,
      gamificationProvider,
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

/// Tab aktif: 0 beranda, 1 transaksi, 2 laporan, 3 wishlist. Alokasi
/// dibuka dari tombol "Atur" di Beranda (lihat [allocationVisibleProvider]).
final homeTabProvider = StateProvider<int>((ref) => 0);

/// Saklar admin: anggota boleh melihat Alokasi & saldo kantong (default
/// nonaktif). Disimpan di setelan keluarga yang tersinkron
/// ([FamilySettingsRepository.showPocketsToMembersKey]), jadi berlaku di
/// semua HP keluarga.
class ShowAllocationToChildNotifier extends AsyncNotifier<bool> {
  /// Kunci SharedPreferences lama (per HP); hanya dibaca untuk migrasi.
  static const prefsKey = 'show_allocation_to_child';

  @override
  Future<bool> build() async {
    final settings = ref.watch(householdSettingsProvider);
    final synced = await settings.showPocketsToMembers();
    if (synced != null) return synced;
    // Migrasi sekali: saklar lama per HP yang aktif dipindah ke setelan
    // keluarga selama setelan keluarga belum ada.
    bool? legacy;
    try {
      legacy = (await SharedPreferences.getInstance()).getBool(prefsKey);
    } catch (e) {
      debugPrint('Saklar lama tak terbaca: $e');
    }
    if (legacy != true) return false;
    await settings.save(showPocketsToMembers: true);
    return true;
  }

  /// Ubah saklar dan simpan ke setelan keluarga (ikut antrean sinkron).
  /// Gagal simpan: saklar kembali ke nilai sebelumnya lalu galat dilempar.
  Future<void> set(bool value) async {
    final previous = state;
    state = AsyncData(value);
    try {
      await ref
          .read(householdSettingsProvider)
          .save(showPocketsToMembers: value);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }
}

final showAllocationToChildProvider =
    AsyncNotifierProvider<ShowAllocationToChildNotifier, bool>(
  ShowAllocationToChildNotifier.new,
);

/// Apakah Alokasi tampil untuk role saat ini: admin selalu, anak hanya bila
/// saklar aktif.
final allocationVisibleProvider = Provider<bool>(
  (ref) =>
      ref.watch(privateWalletProvider) ||
      ref.watch(sessionProvider).isAdmin ||
      (ref.watch(showAllocationToChildProvider).value ?? false),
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

/// Bintang gelas & level keluarga dari 6 bulan sebelum bulan terpilih.
final gamificationProvider = FutureProvider<Gamification>((ref) async {
  final repo = ref.watch(allocationRepositoryProvider);
  final service = ref.watch(reportServiceProvider);
  final policy = ref.watch(accessPolicyProvider);
  final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');
  final history = <MonthBudget>[];
  for (var i = 1; i <= 6; i++) {
    final m = DateTime(month.year, month.month - i);
    final budgets = await repo.allocationsFor(ReportService.monthKey(m));
    final spend = await service.byCategory(policy, m, Basket.terpakai);
    history.add(MonthBudget(
      allocated: {for (final b in budgets) b.categoryId: b.allocatedAmount},
      spent: {for (final g in spend) g.id: g.total},
    ));
  }
  return computeGamification(history);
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

/// Tab "Tuang" di Transaksi: riwayat tuang antar-gelas (pocket_moves),
/// bukan transaksi, jadi tidak lewat filter jenis.
final txTuangTabProvider = StateProvider<bool>((ref) => false);

/// Tuang (pemindahan antar-kantong) pada bulan terpilih, terbaru dulu.
final tuangMovesProvider =
    FutureProvider.autoDispose<List<PocketMove>>((ref) async {
  final db = ref.watch(databaseProvider);
  final month = DateTime.parse('${ref.watch(selectedMonthProvider)}-01');
  final next = DateTime(month.year, month.month + 1);
  final rows = await (db.select(db.pocketMoves)
        ..where((m) => m.isDeleted.equals(false))
        ..where((m) => m.isPrivate.equals(ref.watch(privateWalletProvider)))
        ..where((m) => m.date.isBiggerOrEqualValue(month))
        ..where((m) => m.date.isSmallerThanValue(next)))
      .get();
  return rows
    ..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
    });
});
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
    required this.timba,
  });

  /// Timba lewat gelas pada periode ini.
  final List<PocketMove> timba;

  /// Setoran lama + timba lewat gelas.
  double get ditimba =>
      totals.current.disisihkan + ReportService.timbaTotal(timba);

  double get sisa => totals.current.masuk - totals.current.terpakai - ditimba;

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
    return DashboardData(
      buckets: buckets,
      totals: totals,
      dayRows: day,
      timba: await ref
          .watch(reportServiceProvider)
          .timbaMoves(policy, totals.start, totals.end),
    );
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

/// Pakai backend Neon untuk langkah Masuk/Keluarga. Tes layar menimpanya
/// `false` (probe lokal berbasis flag, tanpa jaringan).
final neonBackendEnabledProvider = Provider<bool>((ref) => true);

/// Klien Neon Auth (sesi di secure storage).
final neonAuthProvider = Provider<NeonAuthClient>((ref) => NeonAuthClient(
      authBase: kNeonAuthBase,
      store: const SecureSessionTokenStore(),
    ));

/// Klien Neon Data API dengan JWT dari [neonAuthProvider].
final dataApiProvider = Provider<DataApiClient>((ref) => DataApiClient(
      base: kNeonDataApiBase,
      accessToken: ref.watch(neonAuthProvider).accessToken,
    ));

final familyServiceProvider =
    Provider<FamilyService>((ref) => FamilyService(ref.watch(dataApiProvider)));

/// ID token Google (google_sign_in); tes menimpanya.
final googleIdTokenSourceProvider =
    Provider<GoogleIdTokenSource>((ref) => PluginGoogleIdTokenSource());

/// Sumber fakta langkah luar onboarding: sesi + keluarga dari Neon, setup
/// kantong dari DB lokal. Keanggotaan dari server mengisi [sessionProvider].
final onboardingProbeProvider = Provider<OnboardingProbe>((ref) {
  final db = ref.watch(databaseProvider);
  Future<bool> household() =>
      householdSetupDone(db, isAdmin: ref.read(sessionProvider).isAdmin);
  final notificationAccess = ref.watch(notificationBridgeProvider).hasAccess;
  if (!ref.watch(neonBackendEnabledProvider)) {
    return LocalOnboardingProbe(
      household: household,
      notificationAccess: notificationAccess,
    );
  }
  return NeonOnboardingProbe(
    auth: ref.watch(neonAuthProvider),
    family: ref.watch(familyServiceProvider),
    household: household,
    notificationAccess: notificationAccess,
    onMembership: (m) {
      if (m == null) return;
      ref.read(sessionProvider.notifier).state =
          Session(email: m.email, role: m.role, name: m.name);
    },
  );
});

/// Status jalur "tol" (login → keluarga → izin notifikasi → tutorial).
final onboardingStatusProvider =
    AsyncNotifierProvider<OnboardingController, OnboardingStatus>(
  OnboardingController.new,
);

class OnboardingController extends AsyncNotifier<OnboardingStatus> {
  OnboardingStore get _store => OnboardingStore(
        ref.read(onboardingProbeProvider),
        captureAvailable: ref.read(autoCaptureAvailableProvider),
      );

  @override
  Future<OnboardingStatus> build() => _store.load();

  /// Baca ulang (mis. setelah kembali dari Pengaturan Android).
  Future<void> refresh() async => state = AsyncData(await _store.load());

  Future<void> completeTutorial() async {
    await _store.markTutorialDone();
    await refresh();
  }

  /// Pengguna memilih "Tetap manual" pada langkah izin notifikasi.
  Future<void> declineNotification() async {
    await _store.setNotificationDeclined(true);
    await refresh();
  }

  /// Hanya layar tiruan tahap 0 (masuk/keluarga belum ada backend).
  Future<void> markLocal(String prefsKey) async {
    await (await SharedPreferences.getInstance()).setBool(prefsKey, true);
    await refresh();
  }
}
