# Tetangga

Modular, multi-tenant community management platform untuk komunitas warga
Indonesia — perumahan cluster, apartemen, dan kampung — dalam satu codebase.
Tujuannya: menggantikan grup WhatsApp + spreadsheet + buku catatan tulisan tangan
untuk pengelolaan komunitas yang lebih terstruktur dan transparan.

> Status: pre-PMF, MVP shipped, target 50 tenant tahun pertama.

---

## Overview

Tetangga terdiri dari tiga komponen yang berbagi satu Supabase backend:

```
                ┌─────────────────────────────┐
                │       Supabase Backend      │
                │  PostgreSQL + RLS · Auth    │
                │  Storage · Realtime · EF    │
                └──────────────┬──────────────┘
                               │
            ┌──────────────────┼──────────────────┐
            ↓                  ↓                  ↓
     ┌─────────────┐   ┌──────────────┐   ┌──────────────┐
     │  Mobile App │   │ Admin Panel  │   │    FCM       │
     │  (Flutter)  │   │  (Next.js)   │   │   (push)     │
     └─────────────┘   └──────────────┘   └──────────────┘
```

- **`tetangga_app/`** — Flutter mobile app (iOS + Android) untuk warga & admin
- **`admin-panel/`** — Next.js web admin panel untuk Pak RT / Bendahara
- **`tetangga_app/supabase/`** — DB migrations, Edge Functions, RLS policies

Tenant isolation enforced di database via PostgreSQL Row-Level Security pada
setiap tabel yang scoped per komunitas.

---

## Modul Saat Ini

| Modul | Fungsi | Status |
|---|---|---|
| **Papan Warga** | Timeline post warga (text + foto + tag + komentar + search + like) | ✅ |
| **Pengumuman Resmi** | Pengumuman admin (priority, pinned, read receipt, notifikasi) | ✅ |
| **Iuran** | Kategori iuran, pencatatan pembayaran, tracker per bulan, pengeluaran, balance | ✅ |
| **Laporan Darurat** | Laporan emergency dengan kategori, foto, response timeline | ✅ |
| **Marketplace** | Jual-beli antar warga dengan kontak WhatsApp | ✅ |
| **Lainnya** | Profil, biometric login, kelola warga, settings, platform admin tools | ✅ |

Modul bersifat **plug-in**: tiap tenant dapat enable/disable lewat Admin Panel
tanpa perlu redeploy. Penambahan modul baru tidak butuh perubahan di modul lain
(loose coupling via EventBus + CoreServices).

---

## Onboarding V2 — Admin-First Registration

Flow registrasi warga sekarang dikontrol admin (tidak ada self-registration):

1. Admin pre-register warga via Admin Panel (manual atau bulk CSV)
2. Warga buka mobile app → masukkan No HP
3. Edge Function `check-phone` resolve status:
   - `not_found` → "Hubungi admin RT"
   - `unclaimed` → tampil welcome + Set Password
   - `active` → tampil password field
4. Set password (Edge Function `claim-account`) → auto-login
5. Akun aktif

Alasan: pre-PMF target user adalah Pak RT — bukan warga yang antusias install
sendiri. Admin yang tahu siapa warga sah, jadi dia yang gate-keep.

Detail: `docs/onboarding-flow-v2.md` dan `.kiro/specs/onboarding-v2/`.

---

## Tech Stack

### Mobile (`tetangga_app/`)

- Flutter 3.x + Dart 3.x
- `flutter_bloc` — state management
- `go_router` (`StatefulShellRoute`) — navigasi
- `supabase_flutter` — backend SDK
- `drift` — SQLite local cache + offline queue
- `firebase_messaging` — push notifications
- `flutter_secure_storage` — JWT + biometric credentials
- `local_auth` — Face ID / fingerprint
- `glados` + `bloc_test` + `mocktail` — testing

### Admin Panel (`admin-panel/`)

- Next.js 14 App Router + TypeScript
- Tailwind CSS
- `@supabase/supabase-js`
- Heroicons + Headless UI
- Vitest

### Backend

- Supabase (PostgreSQL 15 + Auth + Storage + Realtime + Edge Functions)
- Edge Functions: Deno + TypeScript (`tetangga_app/supabase/functions/`)
- FCM untuk push delivery
- Midtrans untuk pembayaran (sandbox + production)

---

## Repository Structure

```
.
├── tetangga_app/                      Flutter mobile app
│   ├── lib/
│   │   ├── core/                      Auth, modules, events, notifications,
│   │   │                               offline, realtime, storage, tenant, ...
│   │   ├── features/                  Self-contained modules
│   │   │   ├── papan_warga/           ← BLoC + Repository ✅
│   │   │   ├── pengumuman/            ← BLoC + Repository ✅
│   │   │   ├── iuran/                 ← BLoC + Repository ✅
│   │   │   ├── laporan_darurat/       ← refactor pending
│   │   │   ├── marketplace/           ← refactor pending
│   │   │   ├── lainnya/               ← split + refactor pending
│   │   │   └── notifications/        ← partial
│   │   ├── shell/                     UI shell, theme, login
│   │   ├── app_initializer.dart
│   │   └── main.dart
│   ├── supabase/
│   │   ├── migrations/                SQL migrations (apply in order)
│   │   └── functions/                 Edge Functions
│   ├── ios/  android/                 native config
│   └── pubspec.yaml
│
├── admin-panel/                       Next.js web admin panel
│   ├── src/
│   │   ├── app/                       App Router pages
│   │   │   ├── (dashboard)/           Authenticated routes
│   │   │   │   ├── residents/        Warga management
│   │   │   │   ├── announcements/    Pengumuman CRUD
│   │   │   │   ├── iuran/            Categories, payments, tracker, expenditures
│   │   │   │   ├── modules/          Per-tenant module activation
│   │   │   │   ├── tags/             Papan Warga tag CRUD
│   │   │   │   ├── settings/         Branding, terminology
│   │   │   │   └── platform/         Super admin (switch tenant, transfers)
│   │   │   └── login/
│   │   ├── components/
│   │   ├── lib/                       Supabase client, tenant context, utils
│   │   └── types/
│   └── package.json
│
├── docs/                              Product & legal docs
│   ├── prd.md                         ← Product Requirements (full)
│   ├── code-review-response.md        ← Tech debt remediation roadmap
│   ├── onboarding-flow-v2.md
│   ├── privacy-policy.md
│   └── terms-of-service.md
│
├── .kiro/                             AI assistant config (Kiro)
│   ├── specs/                         Engineering specs (EARS format)
│   │   ├── tetangga-app/              Main spec (req + design + tasks)
│   │   └── onboarding-v2/             Onboarding flow spec
│   └── steering/                      Always-on rules
│       ├── architecture.md            ← Layering, DI, module rules
│       ├── engineering-practices.md   ← Testing, error handling, CI
│       ├── security.md                ← RLS, secrets, auth, PII
│       ├── ui-design-system.md        ← Visual standards
│       └── startup-coach-persona.md   ← Multi-lens decision framework
│
└── README.md (this file)
```

---

## Quick Start

### Prerequisites

- Flutter SDK ≥ 3.11
- Node.js ≥ 18.17
- Supabase project (atau local via `supabase start`)
- Firebase project (untuk FCM)

### Mobile App

```bash
cd tetangga_app
flutter pub get
cp .env.example .env.local      # isi SUPABASE_URL + ANON_KEY
flutter run
```

Note: anon key boleh ada di client — RLS yang melindungi data. Service role key
**tidak pernah** masuk ke `lib/`. Lihat `.kiro/steering/security.md`.

### Admin Panel

```bash
cd admin-panel
npm install
cp .env.local.example .env.local    # isi NEXT_PUBLIC_SUPABASE_URL + ANON_KEY
npm run dev
```

### Database Migrations

```bash
cd tetangga_app
supabase db push                     # apply semua migration sesuai urutan
```

Migrations urut by filename prefix (`20240101000001_*` ... `20240601000001_*`).

### Edge Functions

```bash
cd tetangga_app
supabase functions deploy <function-name>
```

Daftar Edge Functions:

| Function | Purpose |
|---|---|
| `check-phone` | Phone status lookup untuk onboarding V2 (public, no auth) |
| `claim-account` | First-time account activation dengan rollback (public, no auth) |
| `create-user` | Admin pre-register warga / admin |
| `set-claims` | Update JWT app_metadata (tenant_id, roles) |
| `record-iuran-payments` | Bulk payment recording dengan deduplication |
| `list-iuran-bills` | Billing period aggregation |
| `create-payment` | Midtrans transaction creation |
| `midtrans-webhook` | Midtrans signature verification + status update |
| `send-notification` | FCM dispatch ke recipient list |
| `revoke-sessions` | Force-logout user (account transfer) |
| `delete-tenant` | Hard delete tenant (super admin only) |

---

## Multi-Tenancy

Setiap tenant (komunitas) punya:

- **Data isolation** lewat RLS — tenant tidak bisa lihat data tenant lain
- **Custom branding** — primary color, logo, nama komunitas
- **Configurable terminology** — "Blok" untuk cluster, "Tower/Lantai" untuk
  apartment, "RT" untuk kampung
- **Independent module activation** — toggle modul per tenant
- **Custom roles** — `admin`, `bendahara`, `security`, dst. dengan permission set
  per tenant
- **Configurable tags** untuk Papan Warga (default berbeda per community type)

Community types yang didukung: `cluster` · `apartment` · `kampung`.

---

## Design Philosophy

Utility-first, bukan social-first. User buka app untuk **menyelesaikan urusan**,
bukan scrolling. Detail visual standards: `.kiro/steering/ui-design-system.md`.

- Primary: Teal 600 (`#0D9488`) untuk trust + community
- Font: Inter (atau system default fallback)
- Spacing base 4px, border radius cards 12px
- Touch targets ≥ 44×44 px
- All UI text Bahasa Indonesia (i18n migration on roadmap)
- Tidak ada gradient gratuitous, tidak ada illustration generic, tidak ada
  emoji sebagai icon

---

## Architecture Standards

Pola wajib untuk modul baru: **UI → BLoC → Repository → SupabaseClient**.

Detail di `.kiro/steering/architecture.md`. Highlights:

- Tidak boleh `Supabase.instance.client` di file UI / widget
- Repository return domain models (bukan `Map<String, dynamic>`)
- BLoC emit typed states dengan `Equatable` atau `freezed`
- Inter-module communication hanya via EventBus / CoreServices — tidak boleh
  import langsung antar modul
- Edge Function untuk operasi privileged saja (create user, delete tenant);
  CRUD biasa langsung lewat Repository + RLS

Beberapa modul belum ikut pola ini (`marketplace`, `laporan_darurat`,
`notifications`, `lainnya_module`) dan sedang di-track untuk refactor — lihat
`docs/code-review-response.md`.

---

## Engineering Practices

Detail di `.kiro/steering/engineering-practices.md`. Singkatnya:

- **Testing**: setiap fitur baru harus punya unit + widget test. Bug fix harus
  punya regression test. Property tests dari `.kiro/specs/tetangga-app/tasks.md`
  sub-task `*` perlu diaktifkan (Phase 2).
- **Error handling**: tidak ada `catch (_) {}` silent. Repository throw typed
  exceptions, BLoC translate ke state user-friendly Indonesia.
- **Logging**: shared logger di `lib/core/logging/` (Phase 2). PII di-mask.
- **Lifecycle**: setiap `await` di `State` diikuti `if (!mounted) return;`.
- **Lint**: `flutter analyze` zero warning di CI.
- **Naming**: snake_case file, PascalCase class, camelCase var.

### Run tests & analysis

```bash
# Mobile
cd tetangga_app
flutter analyze
flutter test

# Admin Panel
cd admin-panel
npm run lint
npx tsc --noEmit
```

### Build

```bash
# Mobile (release builds)
cd tetangga_app
flutter build apk --release
flutter build ios --release

# Admin Panel
cd admin-panel
npm run build
```

CI/CD via GitHub Actions on roadmap (Phase 2).

---

## Security

Lihat `.kiro/steering/security.md` untuk detail. Ringkasan:

- **Anon key** boleh ada di client (perlindungan data via RLS)
- **Service role key** hanya di Supabase Edge Function env vars — tidak pernah
  di `lib/` atau `admin-panel/src/`
- **JWT** disimpan di `flutter_secure_storage` (Keychain / Keystore)
- **RLS** enabled di setiap tabel; tidak ada `USING (true)` policy
- **Biometric** opt-in only, default off (regression sudah difix)
- **Input sanitization** untuk semua user-generated content
- **Image upload**: max 5 MB, MIME validation, path scoped per tenant
- **Audit log** untuk operasi sensitif (account transfer)

---

## Documentation

| Doc | Purpose |
|---|---|
| `docs/prd.md` | Product Requirements lengkap (25 section, modul + cross-cutting + roadmap) |
| `docs/code-review-response.md` | Tech debt remediation, prioritized roadmap |
| `docs/onboarding-flow-v2.md` | Detail flow admin-first registration |
| `docs/privacy-policy.md` | Public privacy policy |
| `docs/terms-of-service.md` | Public terms |
| `.kiro/specs/tetangga-app/requirements.md` | Engineering requirements (EARS) |
| `.kiro/specs/tetangga-app/design.md` | Architecture design |
| `.kiro/specs/tetangga-app/tasks.md` | Implementation task list (with `*` PBT sub-tasks) |
| `.kiro/specs/onboarding-v2/` | Onboarding V2 spec |
| `.kiro/steering/architecture.md` | Layering & module rules |
| `.kiro/steering/engineering-practices.md` | Testing, errors, CI |
| `.kiro/steering/security.md` | RLS, secrets, auth |
| `.kiro/steering/ui-design-system.md` | Visual standards |
| `.kiro/steering/startup-coach-persona.md` | Decision framework persona |

---

## Roadmap (high-level)

| Phase | Focus | Window |
|---|---|---|
| **Phase 1 — MVP** | Multi-tenant infra, 6 modul, admin panel, onboarding V2 | ✅ shipped |
| **Phase 2 — Hardening** | Property tests, CI/CD, refactor `marketplace`, Realtime, dead code cleanup | 0–3 bulan |
| **Phase 3 — UX & Scale** | i18n, skeleton loaders, refactor sisa modul, replace Midtrans polling, DI | 3–6 bulan |
| **Phase 4 — New Modules** | Booking fasilitas, visitor management, KAS sosial, inventory | 6–12 bulan |
| **Phase 5 — Platform Growth** | Self-service tenant creation, white-label, public API | 12+ bulan |

Detail: lihat `docs/prd.md` § 23.

---

## Environment Variables

### Mobile (`tetangga_app/.env.local`)

```
SUPABASE_URL=https://<project>.supabase.co
SUPABASE_ANON_KEY=eyJ...
```

### Admin Panel (`admin-panel/.env.local`)

```
NEXT_PUBLIC_SUPABASE_URL=https://<project>.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=eyJ...
```

### Edge Functions (Supabase dashboard)

```
SUPABASE_SERVICE_ROLE_KEY=eyJ...   ← sensitive, never in client
MIDTRANS_SERVER_KEY=...
FCM_SERVER_KEY=...
```

---

## License

Private — All rights reserved.

---

## Contact

Internal project. Untuk pertanyaan terkait codebase atau partnership, silakan
hubungi pemilik repository.
