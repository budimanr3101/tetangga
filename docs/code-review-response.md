# Tanggapan Code Review — Tetangga App

> Dokumen ini menjawab kritik code review per-poin, dengan verifikasi terhadap codebase
> yang sebenarnya. Sebagian klaim valid dan harus difix; sebagian setengah benar; satu
> klaim besar (service role key di client) keliru. Saya pisahkan: **valid → action plan**,
> **partly valid → klarifikasi + action plan**, **incorrect → penjelasan**.

Tanggal review: 2026-05-25
Reviewer: external (anon)
Penanggap: Kiro (AI assistant)

---

## TL;DR

| Status | Jumlah | Catatan |
|--------|--------|---------|
| ✅ Valid (perlu fix) | 11 | Inkonsistensi pola, no DI, no test, no i18n, dll. |
| ⚠️ Sebagian benar | 4 | Polling Midtrans, Lainnya Module, IuranSimplePage vs IuranDashboardPage, Hero tag |
| ❌ Tidak akurat | 2 | "Service role key di client", "withOpacity vs withValues mix" |

Kritiknya 80% on-point. Mayoritas perlu ditangani, tapi prioritasnya tidak sama: keamanan
& test paling penting, refactor pola bisa bertahap.

---

## ❌ Klaim yang Tidak Akurat

### 1. "Service role key hardcoded di client (lainnya_module.dart)"

**Status: SALAH.**

Hasil grep `service_role|SERVICE_ROLE|serviceRole` di seluruh `tetangga_app/lib/**/*.dart`
nol match. Yang ada di `lib/core/config/env_config.dart` adalah:

```dart
defaultValue: 'eyJ...role":"anon"...'
```

Token JWT itu di-decode payload-nya `"role":"anon"` — **anon key**, bukan service role.
Anon key memang **dirancang untuk ditaruh di client** oleh Supabase; perlindungan datanya
berasal dari Row Level Security policies di database.

Tetap ada catatan minor:
- Hardcoding sebagai `defaultValue` di kode **tidak ideal** — lebih baik wajib di-pass
  via `--dart-define` atau `.env` saja, supaya kalau key di-rotate tidak perlu rebuild.
- Pastikan `service_role` JWT betul-betul **tidak pernah** masuk Edge Function code yang
  ter-deploy ke client side. Saat ini Edge Function jalan di Supabase server, jadi aman.

**Rekomendasi:** ubah `defaultValue` jadi `''` dan throw kalau env tidak di-set, supaya
ada signal jelas kalau konfigurasi salah.

### 2. "withOpacity() vs withValues(alpha:) dipakai campur aduk"

**Status: SALAH.**

Hasil grep `withOpacity\(` di `tetangga_app/lib/**/*.dart` → **0 match**. Seluruh codebase
sudah pakai `withValues(alpha:)`. Tidak ada migrasi yang perlu dilakukan.

---

## ✅ Klaim Valid — Perlu Difix

### 1. Inkonsistensi pola: BLoC+Repository vs Supabase langsung di widget

**Verifikasi:** benar.
- BLoC + Repository: `papan_warga`, `pengumuman`, `iuran` (kategori, payment, expenditure)
- Supabase langsung di widget + setState: `marketplace_page.dart`, `laporan_darurat_page.dart`,
  `lainnya_module.dart`, beberapa bagian `iuran_simple_page.dart`.

**Dampak:** dev baru bingung mau ikut pola yang mana. Module yang langsung pakai
`Supabase.instance.client` susah di-test karena tidak bisa diganti mocknya.

**Action plan (bertahap):**

1. Tetapkan **pola standar**: `UI Widget → BLoC → Repository → SupabaseClient`. Tulis di
   `.kiro/steering/architecture.md` sebagai always-include rule.
2. Refactor satu modul "berantakan" per sprint. Urut prioritas:
   - `marketplace` → buat `MarketplaceRepository`, `MarketplaceBloc`
   - `laporan_darurat` → `LaporanRepository`, `LaporanBloc`
   - `notifications` → `NotificationsRepository`, `NotificationsBloc`
3. Tambahkan lint rule custom (atau code review checklist) yang flag
   `Supabase.instance.client` di file di bawah `lib/features/**/ui/**`.

---

### 2. No Dependency Injection

**Verifikasi:** benar. Grep `get_it|GetIt|riverpod|Provider.of|MultiProvider|RepositoryProvider`
→ 0 match. Service di-konstruksi manual di `app_initializer.dart` dan di-pass via constructor
ke `CoreServices`, lalu modul-modul dengan BLoC pakai `BlocProvider`. Tapi tidak ada DI
sentral untuk repositories / services di luar `CoreServices` bundle.

**Dampak:** susah swap implementasi (mis. `MockSupabaseClient` untuk test). Manual
threading dependency lewat constructor bisa kerja, tapi gampang breaking saat tree dalam.

**Action plan:**

- Pakai **`get_it`** (sederhana, tidak invasive) atau pakai pattern existing
  `RepositoryProvider` (sudah part of `flutter_bloc`).
- Daftarkan satu `getIt.registerSingleton<SupabaseClient>(...)` di `bootstrap.dart`.
- Repositories ambil client lewat `getIt.get<SupabaseClient>()`.
- Untuk test, override registration dengan mock sebelum `runApp`.

Ini **bukan** prerequisite untuk refactor #1, jalan paralel.

---

### 3. Tidak ada testing

**Verifikasi:** benar. `find tetangga_app -name "*_test.dart"` → kosong (di luar
`build/` cache). Spec `tasks.md` punya banyak property tests yang belum di-execute
(tasks dengan `*` di akhir).

**Dampak:** zero safety net. Setiap fix berpotensi regress. PBT yang sudah didesain
di spec tidak pernah ditulis.

**Action plan (urut prioritas):**

1. Aktifkan property tests yang sudah didesain di `.kiro/specs/tetangga-app/tasks.md`
   sub-tasks `*` (Property 1, 7, 12, dst.)
2. Widget test untuk flow kritis: login, claim account, create post.
3. Integration test (`integration_test` package) untuk satu happy path: login → posting
   → komentar.
4. Setup CI yang jalanin `flutter test` dan `flutter analyze` di setiap PR.

Estimasi: ~2 minggu untuk coverage minimum yang berarti.

---

### 4. Tidak ada i18n

**Verifikasi:** benar. Semua string Indonesian hardcoded inline. `pubspec.yaml` memang punya
`flutter_localizations`, tapi tidak dipakai. `flutter gen-l10n` belum dijalankan.

**Dampak:** kalau klien butuh Bahasa Inggris atau bahasa daerah → rewrite tiap widget.

**Action plan:**

- Aktifkan `flutter_localizations` + `intl`. Buat `lib/l10n/app_id.arb` dan `app_en.arb`.
- Migrasi bertahap. Strategi praktis: setiap kali edit widget, pindahin string ke `.arb`.
- Tetapkan policy di steering: string baru wajib lewat `AppLocalizations.of(context)`.

Bisa ditunda kalau client memang single-locale, tapi tetap recommended untuk discipline.

---

### 5. Loading state minim

**Verifikasi:** benar. Mayoritas pakai `CircularProgressIndicator`, hanya sebagian
admin panel pakai shimmer/skeleton. Belum konsisten.

**Action plan:**

- Bikin widget standar: `AppSkeletonLoader`, `AppEmptyState`, `AppErrorState` di
  `lib/core/widgets/states/`.
- Refactor 1 layar per sprint untuk pakai widget ini.
- Steering rule: "Halaman list wajib pakai `AppSkeletonLoader`, bukan
  `CircularProgressIndicator`."

---

### 6. Realtime kurang dimanfaatkan

**Verifikasi:** benar. Notifications memang sudah pakai `PostgresChanges`. Tapi:
- `papan_warga` tidak realtime — user perlu pull-to-refresh untuk lihat post baru.
- `pengumuman` tidak realtime — pengumuman urgent tidak muncul tanpa refresh.

**Dampak:** UX terasa "ketinggalan zaman" untuk app komunitas.

**Action plan:**

- `RealtimeService` sudah ada di design (`lib/core/realtime/realtime_service.dart`,
  task 14.2 di spec). Implementasi mungkin belum lengkap.
- Subscribe `papan_warga_posts` dan `pengumuman_announcements` dengan filter `tenant_id`,
  forward ke EventBus, dengar dari TimelineBloc/AnnouncementListBloc untuk insert
  optimistic ke list.

---

### 7. Duplicate code

**Verifikasi:** benar. Saya sendiri yang baru-baru ini menambah duplicate ini di task
sebelumnya (formatter harga di marketplace + my_items). Confession: saya copy
`_priceHelperText`/`_trimZeros` ke `my_items_page.dart` daripada extract ke shared file.
Itu trade-off yang salah dipilih saat itu — speed > cleanliness.

**Action plan:**

- Pindah `ThousandsSeparatorFormatter`, `_priceHelperText`, `_trimZeros` ke
  `lib/core/utils/price_format.dart`.
- Pindah `_buildExistingImageTile` / `_buildNewImageTile` ke
  `lib/core/widgets/image_picker_grid.dart`.
- Pindah `_formatPrice` (display Rp) ke `lib/core/utils/currency.dart`.
- Refactor pemakai untuk import dari shared module.

Effort kecil, payoff besar. Lakukan saat next pass.

---

### 8. Error handling lemah (`catch (_) {}`)

**Verifikasi:** benar. Banyak pemakaian `catch (_) {}` yang silent. Salah satunya
saya yang nulis (`_prefillWhatsAppFromProfile`).

**Dampak:**
- Bug invisible — user lihat empty field tanpa tahu kenapa.
- Tidak ada telemetry untuk debugging production.

**Action plan:**

- Tetapkan policy: `catch` wajib log lewat shared logger (lihat poin 9).
- Untuk fail-soft case (mis. prefill WA): tetap log warn-level, jangan benar-benar
  silent.
- Replace pattern dengan helper `safely(() => ..., onError: (e, st) => log.warn(...))`.

---

### 9. Tidak ada API layer abstraction

**Verifikasi:** benar — repository pakai `SupabaseClient` langsung. Kalau ganti backend
(misal pindah ke Postgres self-host atau Hasura), butuh rewrite repositories.

**Dampak:** vendor lock-in ke Supabase. Migrasi mahal.

**Realita:** Untuk produk seukuran ini, kemungkinan pindah dari Supabase rendah dan
Supabase bukan hanya backend tapi juga auth, storage, realtime — abstraction layer akan
duplikasi banyak surface area.

**Action plan:**

- **Tidak prioritas** kecuali ada plan konkret pindah backend. Cost > benefit untuk
  sekarang.
- Kalau memang ingin abstract, focus di repositories saja: definisikan interface
  `IPostRepository`, lalu `SupabasePostRepository` implements it. Itu sudah cukup.

---

### 10. Tidak ada code generation (freezed / json_serializable)

**Verifikasi:** benar. Manual `fromJson` di tiap model. Rawan typo.

**Action plan:**

- Tambahkan `freezed` + `json_serializable` di `dev_dependencies`.
- Migrasi model bertahap: model yang paling sering berubah dulu (Post, Profile, Announcement).
- Generate via `dart run build_runner build --delete-conflicting-outputs`.
- CI runner harus jalankan code generation sebelum analyze/test.

---

### 11. Tidak ada CI/CD

**Verifikasi:** benar. Tidak ada `.github/workflows/`, no GitLab CI, no fastlane.

**Action plan:**

- GitHub Actions workflow: `flutter analyze`, `flutter test`, `dart format --set-exit-if-changed`.
- Untuk admin panel: `npm run lint`, `npm run build`, `tsc --noEmit`.
- Build APK on push to `main`, store as artifact.
- Phase 2: TestFlight / Firebase App Distribution dari CI.

---

## ⚠️ Klaim Sebagian Benar

### 1. Polling di Midtrans

**Verifikasi:** benar — `PaymentWebviewPage` pakai timer polling.

**Klarifikasi:** ini compromise yang sadar. Real-time dari client butuh:
- WebSocket dari Midtrans (mereka tidak menyediakan).
- Server-Sent Events dari Edge Function (perlu Edge Function long-lived, tidak match
  serverless model Supabase).
- Push notification setelah webhook diterima (best, tapi reliance pada FCM yang bisa delay).

**Solusi yang lebih baik:**

- Client subscribe Realtime ke `payment_transactions` dengan filter `id = txId`.
- Webhook Midtrans (sudah ada Edge Function) update row → realtime notify client.
- Polling jadi fallback (3 attempt) kalau realtime drop.

Action: implement Realtime pada `payment_transactions`, drop polling-only approach.

---

### 2. Lainnya Module = God Module

**Verifikasi:** benar. `lainnya_module.dart` ~1200+ lines, handle profile, settings,
admin panels, biometric settings, scrollable home dengan inline pengumuman.

**Klarifikasi:** ini adalah evolusi dari "Settings" page yang tumbuh. SRP memang
dilanggar.

**Action plan:**

- Pisah jadi sub-pages: `ProfilePage`, `SettingsPage`, `BiometricSettingsPage`,
  `KelolaWargaPage` (sudah ada), `AdminPanelPage`.
- `lainnya_module.dart` jadi pure router/index.
- Setiap sub-page jadi route sendiri di go_router.

---

### 3. IuranSimplePage vs IuranDashboardPage

**Verifikasi:** kedua-duanya ada di `lib/features/iuran/ui/`. **`IuranModule.buildRoot`
return `IuranSimplePage`** — itu yang aktif. `IuranDashboardPage` ada tapi tidak
di-route dari mana-mana.

**Diagnosa:** `IuranDashboardPage` = legacy / dead code yang tertinggal saat refactor
ke versi sederhana.

**Action plan:**

- Konfirmasi via grep apakah `IuranDashboardPage` benar-benar tidak terpakai — saya
  sudah grep, tidak ada caller.
- Hapus `iuran_dashboard_page.dart`. Audit juga BLoC + repository yang khusus
  dipakai page itu.

---

### 4. Hero tags rawan collision

**Verifikasi:** sebagian benar. Pattern `'laporan-${report['id']}-$i'` cukup unik
karena `report['id']` adalah UUID. Tapi `'timeline-${title.toLowerCase()}-$i'` (yang
saya tulis di fix sebelumnya) **memang rawan** kalau dua step timeline punya title
sama.

**Action plan:**

- Audit semua hero tag, pastikan pakai UUID atau ID database, bukan free-form text.
- Untuk timeline: pakai `'timeline-${reportId}-${stepIndex}-$i'` supaya pasti unik.
- Tambah utility `heroTag(prefix, id, ...args)` yang join semuanya dengan separator
  yang tidak mungkin muncul di string user.

---

### 5. Client-side filtering di iuran

**Verifikasi:** benar — sebagian repository pakai `.where(...).toList()` di Dart untuk
filter status pembayaran.

**Klarifikasi:** untuk dataset komunitas RT/RW (~50–500 warga, 12 periode/tahun),
performa tidak akan jadi masalah signifikan. Tapi untuk klien besar atau saat tenant
agregat, ini bottleneck.

**Action plan:**

- Refactor query yang filter status (Lunas/Belum Bayar) jadi SQL: `LEFT JOIN
  iuran_payments` dengan filter `period_start = ?`.
- Pakai PostgreSQL view atau RPC untuk query yang sering: `get_payment_status_for_period`.
- Tambah index yang kurang.

Bisa ditunda sampai ada keluhan performa, tapi siapkan migration path.

---

### 6. `context.read<AuthBloc>()` dari `_checkBiometric` yang dipanggil di `initState`

**Verifikasi:** sebagian benar. `_checkBiometric` adalah `Future`, dan `context.read`
dipanggil **setelah** `await BiometricService.authenticate()` — saat itu widget sudah
mounted. Plus ada guard `if (mounted)`. Jadi praktis tidak akan crash.

Tapi **best practice tetap**: pindah `_checkBiometric` ke `WidgetsBinding.instance
.addPostFrameCallback` di `initState`, atau ke `didChangeDependencies` (idempotent),
supaya kontrak Flutter tetap respected.

**Action plan:**

- Wrap pemanggilan `_checkBiometric()` di `initState` dengan
  `WidgetsBinding.instance.addPostFrameCallback((_) => _checkBiometric())`.

---

## Yang Sudah Bagus (Saya Setuju)

1. ✅ Modular `FeatureModule` system — multi-tenant module enable/disable solid
2. ✅ TagConfigService per-tenant tag CRUD
3. ✅ Optimistic like/unlike
4. ✅ ReadTrackingBloc dengan percentage-based tracking
5. ✅ GoRouter + StatefulShellRoute untuk state preservation
6. ✅ Edge Function untuk Midtrans webhook (secret di server)
7. ✅ Onboarding V2 admin-first registration flow yang well-thought-out
8. ✅ Phone normalization yang sudah punya property tests (meski belum di-execute)

---

## Roadmap Prioritas

Urutan ini mempertimbangkan: dampak ke user, risk reduction, effort, dependency.

### Sprint Now (1–2 minggu)

1. **Aktifkan property tests yang sudah didesain** (Property 1, 7, 12 dst di spec)
   — efek terbesar terkecil effort, sudah ada blueprint.
2. **Setup CI** (`flutter analyze` + `flutter test` di GitHub Actions) — gak ada
   gunanya nulis test kalau tidak diketahui kalau break.
3. **Hapus `IuranDashboardPage`** dead code.
4. **Fix Hero tag**: gunakan UUID-based.

### Sprint Next (2–4 minggu)

5. **Refactor `marketplace` ke pola BLoC + Repository** — pilot untuk pola standar,
   sekalian de-duplicate price formatter ke `core/utils/`.
6. **Tambah Realtime ke `papan_warga`** — UX win langsung terasa.
7. **Pisah `lainnya_module.dart`** jadi sub-pages.
8. **Setup `freezed` + `json_serializable`** di model paling-sering-berubah.

### Sprint Later (rolling)

9. **i18n setup** + migrasi bertahap.
10. **Skeleton loader** widget standar + rollout.
11. **Refactor `laporan_darurat` & `notifications`** ke BLoC + Repository.
12. **Replace polling Midtrans dengan Realtime + webhook**.
13. **DI dengan `get_it`** — tunggu pola standar mantap dulu, baru introduce DI.

### Tidak Prioritas

- Backend abstraction layer — vendor lock-in dengan Supabase deliberate, swap cost-nya
  besar tapi probability low.
- Dark mode — phase 2 sesuai design system.

---

## Catatan Penutup

Code review-nya tajam dan mostly benar. Yang perlu diingat:

1. **80% saran valid** — bukan komentar nyolot, ada ground truth-nya.
2. **Service role key claim salah** — pastikan reviewer membedakan anon vs service role.
3. **Beberapa "spaghetti" itu evolusi yang sah** — `lainnya_module` tumbuh organik.
   Refactor-nya wajib, tapi bukan tanda arsitek tidak tahu apa yang diakukan.
4. **Test gap adalah masalah terbesar**, lebih besar dari semua keluhan pola. Test
   memberi safety net untuk semua refactor lainnya. Kalau cuma boleh fix satu hal,
   itu test.
5. **Saya sendiri yang bikin sebagian duplicate** (price formatter di marketplace)
   karena kompromi speed vs cleanliness. Itu utang teknis yang perlu dibayar.

---

_Dokumen ini hasil review terhadap state codebase per 2026-05-25. Update setiap kali
ada perubahan signifikan atau setelah satu item roadmap selesai._
