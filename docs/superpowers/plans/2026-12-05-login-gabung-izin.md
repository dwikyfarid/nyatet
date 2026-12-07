# Login → Keluarga → Izin → Tutorial ("tol") Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Pengguna baru melewati satu jalur berurutan (masuk Google → buat/gabung keluarga → izin notifikasi → tutorial → siap) dan tidak bisa mencatat transaksi sebelum **semua** langkah beres (keputusan Dwiky 5 Des: tol penuh; pengecualian: izin notifikasi boleh ditolak dengan peringatan lunak, lalu catat manual); data keluarga tersinkron ke Supabase.

**Architecture:** Satu gerbang (`OnboardingGate`) menghitung langkah pertama yang belum selesai dari status lokal + sesi Supabase. Semua pintu catat (`openQuickAdd`, simpan draf, foto nota) lewat `ensureReadyToRecord()`. Backend = Supabase (Auth Google, Postgres + RLS, RPC untuk keluarga/kode). `SyncTransport` yang sudah ada mendapat implementasi `SupabaseSyncTransport`.

**Tech Stack:** Flutter, Riverpod 3, drift, shared_preferences, `supabase_flutter`, `google_sign_in`, Kotlin `NotificationListenerService`, Supabase Postgres.

**Spec:** `docs/superpowers/specs/2026-12-05-login-gabung-izin-design.md`

## Global Constraints

- Login Google hanya scope email + profil; tidak ada scope Drive/Sheets.
- Kode undangan: 6 huruf, berlaku 7 hari, sekali pakai, dibagikan lewat share sheet Android (tanpa tautan khusus).
- Satu akun = satu keluarga.
- Aturan peran ditegakkan server (RLS): anggota tidak bisa hapus; edit milik sendiri ≤7 hari; anggota hanya melihat transaksinya sendiri.
- Foto nota tidak diunggah; hanya hasil baca.
- Teks notifikasi tidak disimpan; hanya nominal, arah, waktu, sumber.
- Copy bahasa Indonesia, gaya cockpit v2 (SPEC-UI-v2 §1). Uji layar wajib lolos `screen_harness` (360dp, skala teks 1.0/1.3).
- Menu pengujian tidak boleh ada di build rilis (D-47).

> **Tambahan 7 Des 2026:** langkah `householdSetup` (setup kantong, hanya admin; anggota dianggap selesai) disisipkan setelah `family`, sebelum `notificationAccess` — dari desain `docs/superpowers/specs/2026-12-07-kantong-design.md` (branch `claude/project-thread-pjku8j`). Gerbang jadi 5 langkah. Kontrak: `OnboardingProbe.hasHouseholdSetup()` (dihitung dari data), slot layar `householdSetupScreenProvider` (null = tombol tiruan).

## Strategi & urutan tahap

Tiap tahap = 1 PR, bisa diuji sendiri, maks 2 PR terbuka (D-69).

| Tahap | Isi | Butuh dari Dwiky |
|---|---|---|
| **0. Gerbang tol (lokal)** | State machine langkah, layar penuntun, semua pintu catat lewat gerbang. Langkah Masuk/Keluarga masih tiruan. | — (sudah diputuskan: semua wajib) |
| **1. Supabase backend** | Tabel, RLS, RPC `create_family` / `create_invite` / `join_family`, uji SQL. | Izin pakai slot proyek gratis ke-2 |
| **2. Login + keluarga** | Google Sign-In → Supabase Auth, layar Buat/Gabung, bagikan kode, `sessionProvider` dari server. | OAuth Client ID Android (SHA-1) di Google Cloud |
| **3. Sinkron** | `SupabaseSyncTransport` menggantikan `NoopSyncTransport`; pull/push + konflik last-write-wins. | — |
| **4. Baca notifikasi (F3)** | Layanan Kotlin, layar izin + pilih bank, panduan setelan terbatas (sideload), parser → draf. | Contoh notifikasi ≥5 per app |
| **5. Tutorial** | Dari thread tutorial; dipasang sebagai langkah ke-4 gerbang. | — |
| **6. Siap uji tertutup** | Hapus akun (F12), halaman privasi (F9), Data Safety. | Email kontak + hosting privasi |

Tahap 0 dikerjakan duluan karena tidak menunggu siapa pun, dan tahap 2/4/5 tinggal "mengisi" langkah yang sudah ada. Tahap 1–6 mendapat rencana rinci sendiri saat dimulai.

## Review Focus

- App dibunuh di tengah langkah (mis. di Pengaturan Android saat menyalakan izin): saat dibuka lagi harus kembali ke langkah yang sama, bukan ke awal atau ke Beranda.
- Izin notifikasi dicabut setelah onboarding selesai: saat app kembali aktif, gerbang mundur ke langkah izin (sekali); pengguna bisa menyalakan lagi atau memilih `Tetap manual`.
- Ketuk Catat berkali-kali cepat saat belum siap: hanya satu layar penuntun yang terbuka.
- Pengguna lama (sudah punya data lokal sebelum fitur ini): tidak boleh kehilangan transaksi; langsung diarahkan ke Masuk.
- Selesai penuntun dari tombol Catat: setelah langkah beres, layar Catat terbuka otomatis (tidak menyuruh ketuk ulang).

---

## Tahap 0 — Gerbang tol

### Task 1: Model langkah & status

**Files:**
- Create: `lib/domain/onboarding/onboarding_step.dart`
- Test: `test/onboarding_state_test.dart`

**Interfaces:**
- Produces:
  - `enum OnboardingStep { signIn, family, notificationAccess, tutorial }` (urutan = urutan tol)
  - `class OnboardingStatus { final Set<OnboardingStep> done; final bool notificationDeclined; }`
  - `OnboardingStep? nextStep(OnboardingStatus s)` — langkah pertama (menurut urutan enum) yang belum `done`; `notificationAccess` dianggap beres bila `done` **atau** `notificationDeclined`. `null` = siap pakai. Dipakai juga oleh gerbang catat.
  - `bool autoCaptureOff(OnboardingStatus s)` — `true` bila notifikasi tidak `done` (untuk banner Beranda).
  - `int stepNumber(OnboardingStep s)` → 1..4.

- [ ] **Step 1: Write the failing tests**

```dart
test('urutan tol: langkah pertama yang belum beres', () {
  expect(nextStep(const OnboardingStatus(done: {})), OnboardingStep.signIn);
  expect(nextStep(const OnboardingStatus(done: {OnboardingStep.signIn})), OnboardingStep.family);
  expect(nextStep(OnboardingStatus(done: OnboardingStep.values.toSet())), isNull);
});
test('izin ditolak = boleh lanjut, catat otomatis mati', () {
  final s = const OnboardingStatus(done: {OnboardingStep.signIn, OnboardingStep.family}, notificationDeclined: true);
  expect(nextStep(s), OnboardingStep.tutorial);
  expect(autoCaptureOff(s), isTrue);
});
test('lubang di tengah tetap diisi berurutan', () {
  // tutorial sudah, izin dicabut, belum pernah ditolak
  final s = const OnboardingStatus(done: {OnboardingStep.signIn, OnboardingStep.family, OnboardingStep.tutorial});
  expect(nextStep(s), OnboardingStep.notificationAccess);
});
test('nomor langkah', () {
  expect(stepNumber(OnboardingStep.signIn), 1);
  expect(stepNumber(OnboardingStep.tutorial), 4);
});
```

- [ ] **Step 2: Run** `flutter test test/onboarding_state_test.dart` — Expected: FAIL (file tidak ada).
- [ ] **Step 3: Implement** fungsi murni di atas (tanpa import Flutter).
- [ ] **Step 4: Run** perintah yang sama — Expected: PASS.
- [ ] **Step 5: Commit** `feat(onboarding): model langkah tol`

### Task 2: Penyimpanan status + provider

**Files:**
- Create: `lib/data/onboarding/onboarding_store.dart`
- Modify: `lib/ui/providers.dart` (tambah provider)
- Test: `test/onboarding_store_test.dart`

**Interfaces:**
- Consumes: Task 1.
- Produces:
  - `abstract interface class OnboardingProbe { Future<bool> isSignedIn(); Future<bool> hasFamily(); Future<bool> hasNotificationAccess(); }` — tahap 2/4 mengganti implementasinya; tahap 0 memakai `LocalOnboardingProbe` (baca flag SharedPreferences `onb.signedIn`, `onb.family`; notifikasi selalu `false`).
  - `class OnboardingStore { Future<OnboardingStatus> load(); Future<void> markTutorialDone(); Future<void> setNotificationDeclined(bool); }` (prefs `onb.notif.declined`; menyalakan izin kemudian tidak menghapus apa pun, `done` menang) — `done` untuk signIn/family/notificationAccess dihitung ulang dari `OnboardingProbe` tiap `load()` (bukan disimpan); tutorial disimpan di SharedPreferences `onb.done.tutorial`.
  - `final onboardingStatusProvider = AsyncNotifierProvider<OnboardingController, OnboardingStatus>` dengan `refresh()`, `completeTutorial()`, `declineNotification()`.

- [ ] **Step 1: Write failing tests** dengan `SharedPreferences.setMockInitialValues` dan probe palsu:
  - `load()` dengan probe semua `false` → `done` kosong.
  - probe `hasNotificationAccess` berubah `true`→`false` → `load()` berikutnya tidak memuat `notificationAccess` di `done` (izin dicabut, Review Focus #2).
  - `markTutorialDone()` lalu `load()` dari store baru → tutorial tetap `done` (bertahan saat app dibunuh, Review Focus #1).
- [ ] **Step 2: Run** `flutter test test/onboarding_store_test.dart` — FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `feat(onboarding): simpan status langkah`

### Task 3: Pintu masuk tunggal + layar langkah

**Files:**
- Create: `lib/ui/onboarding/onboarding_flow.dart` (widget yang memilih layar dari `nextStep`)
- Create: `lib/ui/onboarding/step_screens.dart` (4 layar sementara: Masuk, Keluarga, Izin notifikasi, Tutorial; Masuk/Keluarga tahap 0 = tombol tiruan yang menyetel flag lokal, hanya di build non-rilis lewat `dev_tools.dart`)
- Modify: `lib/main.dart` (`home:` → `OnboardingFlow(child: HomeShell())`)
- Test: `test/onboarding_flow_test.dart`

**Interfaces:**
- Consumes: Task 2 `onboardingStatusProvider`.
- Produces: `class OnboardingFlow extends ConsumerWidget { const OnboardingFlow({required Widget child}); }` — tampilkan `child` hanya bila `nextStep == null`; selain itu layar langkahnya. Tidak ada tombol `Nanti saja`; satu-satunya pengecualian adalah layar izin: tombol utama `Buka Pengaturan` + tombol teks `Catat manual saja`. Tombol teks membuka dialog peringatan lunak (judul `Catat otomatis tidak aktif`, isi: tujuan Nyatet adalah mencatat otomatis dari notifikasi bank; tanpa izin aplikasi tidak berjalan maksimal dan semua transaksi harus dicatat manual; tombol `Aktifkan` / `Tetap manual`). `Tetap manual` → `declineNotification()`.
- Beranda: bila `autoCaptureOff`, satu baris banner `Catat otomatis mati · Aktifkan` (ketuk → layar izin).
- Copy tetap: judul langkah `Masuk`, `Keluarga`, `Catat otomatis`, `Cara pakai`; indikator `Langkah N dari 4`.

- [ ] **Step 1: Write failing widget tests** (pakai `screen_harness`):
  - status kosong → tampil `Langkah 1 dari 4` dan tidak ada `NavigationBar`.
  - status signIn+family done → tampil `Catat otomatis`, `Langkah 3 dari 4`, tombol `Buka Pengaturan`; `find.text('Nanti saja')` = 0.
  - ketuk `Catat manual saja` → dialog `Catat otomatis tidak aktif`; `Tetap manual` → tampil `Cara pakai`; Beranda nanti menampilkan banner `Catat otomatis mati`.
  - probe izin berubah `true` lalu app `resumed` → tampil `Cara pakai`.
  - semua done → `HomeShell` tampil.
- [ ] **Step 2: Run** `flutter test test/onboarding_flow_test.dart` — FAIL.
- [ ] **Step 3: Implement.** `AppLifecycleState.resumed` memanggil `refresh()` (kembali dari Pengaturan Android).
- [ ] **Step 4: Run** — PASS, lalu `flutter test` penuh untuk memastikan uji lama (yang membuka `NyatetApp`) diberi status selesai lewat override provider.
- [ ] **Step 5: Commit** `feat(onboarding): pintu masuk tunggal`

### Task 4: Gerbang di semua pintu catat

**Files:**
- Create: `lib/ui/onboarding/record_gate.dart`
- Modify: `lib/ui/screens/transactions_screen.dart:598` (`openQuickAdd`), `lib/ui/screens/draft_queue_screen.dart` (aksi simpan draf)
- Test: `test/record_gate_test.dart`

**Interfaces:**
- Consumes: Task 1 `nextStep`; Task 3 layar langkah.
- Produces: `Future<bool> ensureReadyToRecord(BuildContext context, WidgetRef ref)` — `true` bila boleh lanjut.
  - Ada langkah belum beres → sheet `Selesaikan dulu: <judul langkah>` + tombol `Lanjutkan` → buka layar langkah itu dan lanjut ke langkah berikutnya bila masih ada; begitu `nextStep == null`, kembalikan `true` sehingga pemanggil langsung membuka Catat (Review Focus #5). Ditutup tanpa selesai → `false`.
  - Panggilan kedua saat sheet sudah terbuka → `false` tanpa membuka sheet kedua (Review Focus #3).
- `openQuickAdd` & simpan draf: `if (!await ensureReadyToRecord(context, ref)) return;` sebelum aksi; cek `context.mounted` setelah await.

- [ ] **Step 1: Write failing widget tests:**
  - izin notifikasi dicabut (belum pernah ditolak) → ketuk Catat → muncul `Selesaikan dulu: Catat otomatis`.
  - izin ditolak via `Tetap manual` → ketuk Catat → Catat langsung terbuka.
  - family belum → ketuk Catat → muncul `Selesaikan dulu: Keluarga`; QuickAddScreen tidak terbuka.
  - setelah menyelesaikan langkah dari sheet → QuickAddScreen terbuka otomatis.
  - dua ketukan cepat → hanya satu sheet (`find.text('Selesaikan dulu: Keluarga')` = 1).
  - semua siap → Catat langsung terbuka tanpa sheet.
- [ ] **Step 2: Run** `flutter test test/record_gate_test.dart` — FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** — PASS; lalu `flutter analyze --fatal-infos` dan `flutter test`.
- [ ] **Step 5: Commit** `feat(onboarding): gerbang catat transaksi` dan buka PR tahap 0.

### Task 5: Data lokal pengguna lama

**Files:**
- Modify: `lib/data/onboarding/onboarding_store.dart`
- Test: tambah ke `test/onboarding_store_test.dart`

- [ ] **Step 1: Failing test:** database berisi transaksi + prefs tanpa kunci `onb.*` → `load()` menghasilkan `nextStep == signIn`, dan jumlah transaksi di DB tidak berubah (Review Focus #4).
- [ ] **Step 2–4:** Run FAIL → implement (tidak ada penghapusan data; hanya status) → PASS.
- [ ] **Step 5: Commit** `test(onboarding): pengguna lama tidak kehilangan data`.
