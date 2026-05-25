# Product Requirements Document — Tetangga App

| | |
|---|---|
| **Document version** | 1.0 |
| **Last updated** | 2026-05-25 |
| **Status** | Living document — updated each release |
| **Owner** | Product (Budiman Raharjo) |
| **Engineering** | Kiro + collaborators |
| **Source of truth for engineering** | `.kiro/specs/tetangga-app/requirements.md` (EARS), `.kiro/specs/tetangga-app/design.md`, `.kiro/specs/onboarding-v2/*` |
| **Source of truth for visuals** | `.kiro/steering/ui-design-system.md` |
| **Source of truth for engineering practices** | `.kiro/steering/{architecture,engineering-practices,security}.md` |

This PRD is the **business and product** view. Engineering specs cover implementation
detail and acceptance criteria in EARS form. When the two documents disagree, the
product side (this PRD) defines intent; engineering specs define the exact behaviour
to ship.

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Problem & Opportunity](#2-problem--opportunity)
3. [Goals & Success Metrics](#3-goals--success-metrics)
4. [Target Users & Personas](#4-target-users--personas)
5. [Scope](#5-scope)
6. [Product Architecture](#6-product-architecture)
7. [Module: Papan Warga (Community Board)](#7-module-papan-warga-community-board)
8. [Module: Pengumuman Resmi (Official Announcements)](#8-module-pengumuman-resmi-official-announcements)
9. [Module: Iuran (Dues Dashboard)](#9-module-iuran-dues-dashboard)
10. [Module: Laporan Darurat (Emergency Reports)](#10-module-laporan-darurat-emergency-reports)
11. [Module: Marketplace (Dagangan)](#11-module-marketplace-dagangan)
12. [Module: Lainnya (More — Profile & Settings)](#12-module-lainnya-more--profile--settings)
13. [Cross-Cutting: Auth & Onboarding](#13-cross-cutting-auth--onboarding)
14. [Cross-Cutting: Notifications](#14-cross-cutting-notifications)
15. [Cross-Cutting: Multi-Tenancy & Tenant Config](#15-cross-cutting-multi-tenancy--tenant-config)
16. [Admin Panel (Web)](#16-admin-panel-web)
17. [Platform Admin Capabilities](#17-platform-admin-capabilities)
18. [Account Transfer](#18-account-transfer)
19. [Configurable Tags](#19-configurable-tags)
20. [Non-Functional Requirements](#20-non-functional-requirements)
21. [Tech Stack](#21-tech-stack)
22. [Compliance & Legal](#22-compliance--legal)
23. [Roadmap & Phases](#23-roadmap--phases)
24. [Open Questions & Risks](#24-open-questions--risks)
25. [Appendix: Known Debt](#25-appendix-known-debt)

---

## 1. Executive Summary

**Tetangga App** is a modular, multi-tenant community management platform designed
to replace fragmented WhatsApp groups for Indonesian residential communities
(perumahan cluster, apartemen, kampung). It serves three community types from a
single codebase with per-tenant customisation: branding, terminology, role
definitions, and active modules.

The platform consists of:

- A **Flutter mobile app** (iOS + Android) for residents and on-the-go admins.
- A **Next.js admin panel** (responsive web) for tenant administrators handling
  bulk operations.
- A **Supabase backend** (PostgreSQL + Auth + Storage + Edge Functions + Realtime)
  shared by both clients.
- A **plug-in module architecture** so new community features (KamRev, KAS,
  inventory) can be added without re-deploying core infrastructure.

The MVP ships six modules:
1. Papan Warga — community timeline
2. Pengumuman Resmi — official announcements with priority + read receipts
3. Iuran — dues categories, payment recording, expenditure tracking, balance
4. Laporan Darurat — emergency reports with admin/security response flow
5. Marketplace — community buy/sell
6. Lainnya — profile, settings, biometric, member management

Plus the platform-level capabilities for tenant creation, account transfer, and
module activation.

---

## 2. Problem & Opportunity

### 2.1 Problem

Indonesian residential communities (RT/RW, cluster perumahan, apartemen) currently
manage themselves via:

- **WhatsApp groups** — flooded with chatter, important info gets buried, no
  formal record, no accountability for dues.
- **Google Forms / spreadsheets** — fragile, requires admin tech literacy, no
  notifications.
- **Paper books** — for iuran tracking, no transparency, easily lost.
- **Bespoke apps** — built by individual communities, never maintained, abandoned
  within a year.

Specific pain points:
- Residents miss important announcements buried in chat.
- Treasurers spend hours each month chasing payments.
- Disputes around dues collection and spending — no auditable record.
- New residents can't easily join the right channels or know who's who.
- Multiple WhatsApp groups for posts, announcements, security, classifieds.

### 2.2 Opportunity

A purpose-built platform that:

- **Separates official from social** — pengumuman vs papan warga
- **Builds in transparency** — public balance, expenditure ledger
- **Reduces admin burden** — bulk payment recording, automated reminders
- **Adapts per community** — apartemen calls it "tower/lantai", cluster calls it
  "blok", kampung calls it "RT" — terminology configurable
- **Modular** — communities only see modules they enabled

Estimated addressable market in Indonesia:
- 30,000+ cluster perumahan
- 15,000+ apartment buildings
- 80,000+ RT in urban kampung areas

Initial target: 50 tenants in Jabodetabek within 12 months of GA.

---

## 3. Goals & Success Metrics

### 3.1 Product Goals

**G1.** Residents stay informed without doom-scrolling WhatsApp.
**G2.** Treasurers reduce monthly admin overhead by ≥50%.
**G3.** Communities improve dues compliance rate vs. their pre-app baseline.
**G4.** Admins onboard their entire community in under 1 week.
**G5.** Platform supports new community types without code changes (extensibility).

### 3.2 Success Metrics (per tenant)

| Metric | Target by month 3 |
|---|---|
| Active monthly users / total residents | ≥ 70% |
| Posts per week | ≥ 5 (community of 50 households) |
| Announcement read rate within 48 h | ≥ 80% |
| Dues collection rate | improved by ≥ 10pp vs. baseline |
| Time to first payment recorded after invite | ≤ 7 days |
| Crash-free session rate | ≥ 99.5% |

### 3.3 Non-Goals (MVP)

- ❌ Real-time chat / DMs between residents (use WhatsApp)
- ❌ Multi-tenant membership (one user = one tenant in MVP)
- ❌ Booking / facility reservation (post-MVP module)
- ❌ Visitor management (post-MVP module)
- ❌ Multi-language (post-MVP — Indonesian only at launch)
- ❌ Web app for residents (only mobile + web admin panel)
- ❌ Custom integrations per tenant (no per-customer code)

---

## 4. Target Users & Personas

### 4.1 Persona — Pak RT (Ketua Komunitas)

- Age 45–65, mid-tech literacy.
- Mobile-first, uses WhatsApp daily, occasionally checks email.
- Wants: easy way to broadcast announcements, see who paid dues, manage members.
- Pain: gets blamed for late info, manual payment chasing.
- Devices: Android phone, occasionally tablet at home.

### 4.2 Persona — Bendahara (Treasurer)

- Age 35–55, varying tech literacy.
- Spreadsheet user, comfortable with data entry.
- Wants: bulk payment recording, financial reports, expenditure log.
- Pain: end-of-month chasing, disputed payments, manual reconciliation.
- Devices: Android phone for daily, laptop for bulk work (uses admin panel).

### 4.3 Persona — Warga (Resident)

- Age 25–60, range of tech literacy.
- Mobile-only (Android typical, iPhone in upper-tier complexes).
- Wants: quick scan of community news, pay/check dues, sell stuff occasionally.
- Pain: WhatsApp groups too noisy, missed important info, doesn't trust collection.
- Devices: smartphone only.

### 4.4 Persona — Sekuriti / Security Officer

- Age 25–50, low–mid tech literacy.
- Shift workers, may share device with team.
- Wants: see emergency reports, mark as resolved, track patrol activity.
- Pain: getting woken at night by phone calls for routine issues; lack of paper trail.
- Devices: communal Android tablet at security post.

### 4.5 Persona — Platform Admin

- Tetangga App operator (us).
- Creates new tenants, monitors platform health, handles cross-tenant issues.
- Devices: laptop primarily.

---

## 5. Scope

### 5.1 In Scope (MVP — already shipped)

- Multi-tenant infrastructure with RLS
- Authentication: phone + password (mobile), email + password (admin panel)
- Onboarding V2: admin pre-registers warga → warga claims via app
- Six modules listed in Executive Summary
- Admin panel: dashboard, residents, announcements, iuran, modules, tags, settings
- Platform admin: tenant creation, switch tenant, transfer log
- Push notifications via FCM
- Offline read cache for timeline
- Account transfer with audit log
- Indonesian UI

### 5.2 In Scope (Phase 2 — next 6 months)

- Realtime updates for papan_warga and pengumuman
- Replace Midtrans polling with Realtime
- i18n: English support
- Skeleton loading + standardised empty/error states
- Property-based tests for all critical correctness laws (already designed in spec)
- CI/CD pipeline (GitHub Actions)
- Sentry telemetry

### 5.3 Out of Scope (Future Phases)

- Resident-to-resident DMs
- Booking / reservation
- Visitor management
- Inventory / asset tracking
- KAS RT (separate from Iuran)
- Multi-tenant per user
- Resident-facing web app
- Custom integrations per tenant
- Voice / video calling

---

## 6. Product Architecture

### 6.1 Layered View

```
┌────────────────────────────────────────────────┐
│  Mobile App (Flutter)        Admin Panel (Next.js) │
│  ────────────────────       ─────────────────  │
│  UI Shell + Modules          Pages + Server Actions │
│         │                            │          │
│         └──────────┬─────────────────┘          │
│                    ↓                            │
│           Supabase Backend (shared)             │
│  ─────────────────────────────────────────      │
│  Auth | DB + RLS | Storage | Realtime | EF | FCM│
└────────────────────────────────────────────────┘
```

### 6.2 Module-Plug Architecture

Each Feature_Module:
- Owns its database tables (no foreign keys to other modules' tables)
- Implements `FeatureModule` interface (id, name, init, dispose, build root, etc.)
- Registers itself at compile-time, activates at runtime per tenant
- Communicates with other modules only via EventBus + CoreServices
- Can be enabled/disabled per tenant without code changes

This is **the** key architectural commitment. New features = new modules.

### 6.3 Tenant Isolation

- Every tenant-scoped table has `tenant_id UUID NOT NULL REFERENCES tenants(id)`
- Every RLS policy filters by `tenant_id = get_tenant_id()` from JWT
- Storage buckets prefix paths with `<tenant_id>/`
- Notifications scoped to recipients within same tenant

### 6.4 Platform Admin Bypass

`Super_Admin_Platform` users (created in `platform_admins` table) can switch
between tenants. Their JWT carries the active tenant_id, so RLS still works
correctly per active tenant. The bypass is in `is_platform_admin()` helper used
in select/insert policies for tenant management tables only.

---

## 7. Module: Papan Warga (Community Board)

### 7.1 Purpose

A timeline where residents post community-relevant updates (lost item, neighbour
notice, suggestion, jual-beli, etc.). Replaces noisy WhatsApp group threads with
structured, searchable, taggable posts.

### 7.2 Capabilities

- **Create post**: text + up to 3 images (5 MB each), select from active tags
  configured by tenant.
- **Browse**: reverse-chronological infinite scroll, 20 per page, pull-to-refresh.
- **Search**: full-text on content (PostgreSQL `to_tsvector('indonesian', ...)`),
  filter by tag, combinable.
- **Comment**: thread per post; comment count badge; post author + admin can
  delete comments.
- **Like / unlike**: optimistic toggle.
- **Notification**: post author notified on new comment.
- **Image viewer**: tap thumbnail → fullscreen pinch-zoom + swipe between images.

### 7.3 Validation Rules

- Post must have text OR ≥1 image (not both empty).
- Tag must exist in tenant's `papan_warga_tags` and be `is_active = true`.
- Image: JPG/PNG/WEBP, max 5 MB each, max 3 per post.
- Content sanitised via `InputSanitizer` (HTML stripped, scripts neutralised).

### 7.4 Permissions

| Action | Resident | Admin | Super Admin |
|---|---|---|---|
| Create post | ✅ | ✅ | ✅ |
| Comment | ✅ | ✅ | ✅ |
| Delete own post | ✅ | ✅ | ✅ |
| Delete any post | ❌ | ✅ | ✅ |
| Delete own comment | ✅ | ✅ | ✅ |
| Delete any comment | ❌ | ✅ | ✅ |
| Manage tags | ❌ | ✅ | ✅ |

### 7.5 UX Notes

- Tag dropdown shows only `is_active = true` tags ordered by `sort_order`.
- Default tags per community type are seeded at tenant creation.
- Empty state: "Belum ada postingan. Jadi yang pertama!"
- Soft delete or hard? **Hard delete**, with confirmation.

### 7.6 Edge Cases

- Tag deactivated after a post used it → existing posts retain the tag, but the tag
  is hidden from the picker for new posts.
- Author leaves community → post stays, author label becomes "Warga (sudah keluar)".
- Image upload fails after partial success → orphaned images cleaned by storage retention.

---

## 8. Module: Pengumuman Resmi (Official Announcements)

### 8.1 Purpose

A separate, admin-only channel for **official** community communication: meeting
notices, security alerts, scheduled maintenance, regulation changes. Distinct
from Papan Warga to give admin posts visibility and reach tracking.

### 8.2 Capabilities

- **Create announcement**: title, body (multi-paragraph), priority
  (`normal` / `important` / `urgent`), pinned flag, optional images / PDF
  attachments.
- **Pin**: pinned announcements always at top of list, regardless of date.
- **Read tracking**: per-user read receipt, displays read count + percentage to
  admins, lists unread residents on demand.
- **Notifications**:
  - `normal` → no push, in-app only.
  - `important` → push to all residents.
  - `urgent` → push + sound + bypass notification preferences (cannot be muted).
- **Edit**: admin can edit own announcement (or any if super_admin).
- **Delete**: admin only.

### 8.3 Validation Rules

- Title and body required (non-empty after trim).
- Priority enum: `normal | important | urgent`.
- Attachments: same constraints as Papan Warga images.
- Body sanitised via `InputSanitizer`.

### 8.4 Permissions

| Action | Resident | Admin | Super Admin |
|---|---|---|---|
| View announcements | ✅ | ✅ | ✅ |
| Mark as read (auto on open) | ✅ | ✅ | ✅ |
| Create announcement | ❌ | ✅ | ✅ |
| Edit own announcement | ❌ | ✅ | ✅ |
| Edit any announcement | ❌ | ❌ | ✅ |
| Pin / unpin | ❌ | ✅ | ✅ |
| Delete | ❌ | ✅ | ✅ |
| View read stats | ❌ | ✅ | ✅ |

### 8.5 UX Notes

- Visual distinction by priority: left-border colour (teal / amber / red).
- Unread indicator (small dot) on resident's list.
- Detail view shows attachments inline (images preview, PDF button).
- Read count "Dibaca 32/45 warga" shown to admin on detail.

### 8.6 Edge Cases

- Resident joins after announcement created → not counted in `total_recipients`,
  shown as unread until they open it (or skipped — TBD).
- Resident deactivated → keep their read receipts but exclude from current unread
  list.

---

## 9. Module: Iuran (Dues Dashboard)

### 9.1 Purpose

End-to-end dues management: define categories, record payments, view individual
status, view community compliance, log expenditure, calculate balance, send
reminders. Replaces spreadsheets and physical books with a single source of
truth.

### 9.2 Capabilities

#### 9.2.1 Categories

- Admin defines: name, description, amount, frequency
  (`monthly | quarterly | annual | one-time`), optional per-unit-type amounts
  (e.g., corner units pay more).
- Modifications apply to **future** periods only; historical records immutable.

#### 9.2.2 Payment Recording

- Individual: pick category, period, resident, amount (auto-filled), payment date,
  optional proof image.
- Bulk: pick category + period, multi-select residents → records in batch.
- Duplicate prevention: unique constraint
  `(tenant_id, resident_id, category_id, period_start)`.
- Triggers `PaymentRecordedEvent` for downstream listeners.

#### 9.2.3 Tracker (Admin View)

- Filter by category + bulan + tahun.
- Stats: total warga, sudah bayar (% kepatuhan), belum bayar, terkumpul / target.
- Per-resident table: status, tanggal bayar, jumlah, bukti foto.
- Action: Tandai Lunas, Batalkan, kirim WhatsApp reminder, ekspor CSV.

#### 9.2.4 Resident View

- Own status per category for current period.
- Own payment history with date, amount, category, period.
- Aggregate community stats (no individual breakdown).
- Total balance: collected − spent = remaining.

#### 9.2.5 Expenditure

- Admin logs: description, amount, category, date, optional proof image.
- Categories per tenant: `iuran_expenditure_categories`.
- Visible to all residents (transparency).

#### 9.2.6 Reminders

- Manual: admin triggers for unpaid residents in a category/period.
- Automated: cron Edge Function on configurable day-of-month → push to all unpaid.
- Reminder text includes outstanding amount + category.

### 9.3 Permissions

| Action | Resident | Admin | Super Admin |
|---|---|---|---|
| View own payments | ✅ | ✅ | ✅ |
| View community aggregate | ✅ | ✅ | ✅ |
| View per-unit matrix | ❌ | ✅ | ✅ |
| Record payment | ❌ | ✅ | ✅ |
| Delete payment | ❌ | ✅ | ✅ |
| Manage categories | ❌ | ✅ | ✅ |
| Log expenditure | ❌ | ✅ | ✅ |
| Trigger reminder | ❌ | ✅ | ✅ |

### 9.4 Validation Rules

- Amount > 0
- Period_end ≥ period_start
- Payment_date can be future-dated (e.g., advance payment)
- Proof image: JPG/PNG/WEBP, max 5 MB

### 9.5 UX Notes

- Color coding: green for Lunas, amber for Belum Bayar.
- Bulk recording uses checkboxes with "Pilih Semua" toggle.
- Tracker is the most-used admin screen — prioritise loading speed.

### 9.6 Edge Cases

- Mid-period rate change → applies to next period; existing records keep old amount.
- Resident transfers account mid-period → payment history follows the unit, not the
  individual.
- Deleted payment → balance recalculates, but expenditure / collection event log
  retains original record for audit.

---

## 10. Module: Laporan Darurat (Emergency Reports)

### 10.1 Purpose

Channel for residents to report on-site emergencies — kebakaran, pencurian,
banjir, kecelakaan, hal mencurigakan — to the security team and admins. Keeps
record + status timeline, lets responders attach response images.

### 10.2 Capabilities

- **Create report**: category (preset list), description, optional location text,
  optional images (max 5 MB each).
- **Status flow**:
  - `dilaporkan` (received)
  - `diproses` (responder accepted)
  - `selesai` (resolved)
- **Respond**: admin / security adds response note + optional images, advances status.
- **Timeline view**: shows each status step with timestamp, responder, note, images.
- **Notifications**:
  - On create → push to all admins + security role.
  - On status change → push to reporter.
- **Image viewer**: tap any image → fullscreen pinch-zoom + swipe.

### 10.3 Permissions

| Action | Resident | Security | Admin | Super Admin |
|---|---|---|---|---|
| Create report | ✅ | ✅ | ✅ | ✅ |
| View own reports | ✅ | ✅ | ✅ | ✅ |
| View all reports | ❌ | ✅ | ✅ | ✅ |
| Respond / advance status | ❌ | ✅ | ✅ | ✅ |
| Delete report | ❌ | ❌ | ✅ | ✅ |

### 10.4 UX Notes

- Color: red border for `dilaporkan`, amber for `diproses`, green for `selesai`.
- Response form is a bottom sheet from the detail screen.
- Reports aged > 30 days hidden by default, accessible via filter.

### 10.5 Edge Cases

- Reporter goes offline → report queued in OfflineQueue, sent when back online.
- Multiple responders accept simultaneously → only one wins, others see updated
  status.
- Anonymous reports: not supported in MVP. All reports linked to authenticated user.

---

## 11. Module: Marketplace (Dagangan)

### 11.1 Purpose

Community classifieds — residents sell used goods to neighbours. Trust comes from
the closed-community context. Replaces WhatsApp jual-beli groups.

### 11.2 Capabilities

- **Create item**: title, description (optional), price, kategori
  (`elektronik | furniture | pakaian | mainan | dapur | otomotif | lainnya`),
  kondisi (`baru | seperti_baru | bekas_bagus | bekas`), images (max 3),
  WhatsApp number (auto-filled from profile, editable).
- **Browse**: grid view, filter by kategori, search by title/description.
- **Detail**: full info, image gallery, "Hubungi via WhatsApp" deep-link.
- **My items**: edit, mark as `tersedia` / `dipesan` / `terjual`, delete.
- **Price formatting**: input formatter shows thousands separator
  (`1500000` → `1.500.000`); helper text shows magnitude (`Rp 1,5 juta`).

### 11.3 Permissions

| Action | Resident | Admin |
|---|---|---|
| Create item | ✅ | ✅ |
| Edit own item | ✅ | ✅ |
| Delete own item | ✅ | ✅ |
| Delete any item | ❌ | ✅ |

### 11.4 UX Notes

- Price field auto-formats while typing.
- WhatsApp number prefilled from `profiles.phone`, editable per listing.
- Sold items grayed out but visible (provides "what's been sold lately" context).

### 11.5 Edge Cases

- Item with deactivated kategori → still visible, picker shows only active categories.
- Seller leaves community → item auto-marked `terjual` (or removed — TBD).
- Reporting / moderation: not in MVP. Admin can delete inappropriate listings.

---

## 12. Module: Lainnya (More — Profile & Settings)

### 12.1 Purpose

Catch-all for: own profile, settings, biometric login, notifications, member
management (admin), platform tools (super admin). Currently a god-module that
will be split.

### 12.2 Capabilities (sections)

- **Profile**: display name, unit, phone (read-only), avatar upload.
- **Login Biometrik**: opt-in toggle (off by default).
- **Notifikasi**: per-module enable/disable, except urgent (always on).
- **Pengumuman quick view**: link into Pengumuman module.
- **Laporan Darurat shortcut**: visible if module active.
- **Kelola Warga** (admin only): list residents, change status, assign roles.
- **Pengaturan Komunitas** (admin only): branding, terminology, modules, tags.
- **Platform Admin** (super_admin_platform only): switch tenant, create tenant.

### 12.3 UX Notes

- Currently rendered as a long scroll — will be split into sub-pages
  (`ProfilePage`, `SettingsPage`, `BiometricSettingsPage`, etc.) per `architecture.md`.

### 12.4 Edge Cases

- Account in `pending` state → only Profile + Logout visible.
- Suspended account → cannot access this module; redirected to support screen.

---

## 13. Cross-Cutting: Auth & Onboarding

### 13.1 Onboarding V2 — Admin-First Registration

Per `.kiro/specs/onboarding-v2/`:

1. **Admin pre-registers** warga via admin panel: name, phone, unit, role.
2. **Warga downloads app**, enters phone.
3. **Phone status check** (Edge Function `check-phone`):
   - `not_found` → "Hubungi admin RT untuk didaftarkan"
   - `unclaimed` → "Selamat datang, {nama}! Set password untuk aktivasi"
   - `needs_reset` → "Set password baru" (admin reset case)
   - `active` → "Masukkan password" → login
4. **Set password screen** (for `unclaimed` / `needs_reset`):
   - Welcome with display_name + unit_label
   - Password + Confirm Password (min 6 chars)
   - On submit → Edge Function `claim-account` → auto-login
5. **Logged in** → land on home (Papan Warga).

This flow eliminates resident self-registration friction (no invite codes for
warga) and gives admins full control over membership.

### 13.2 Login Methods

- **Phone + password**: primary, mobile app.
- **Email + password**: admin panel, plus admins created via tenant creation
  (real email instead of synthesized `phone@tetangga.app`).
- **Username + password**: legacy, residents who chose this in v1.
- **Biometric**: opt-in, requires prior password login + Settings toggle.

### 13.3 Session

- JWT 1 h, refresh token 30 d.
- Stored in `flutter_secure_storage` (Keychain / Keystore).
- Logout invalidates refresh token server-side.
- Auto-refresh on app open if refresh token valid.

### 13.4 First-Time User Flow

```
App open → Splash → Auth check
                    │
        ┌───────────┴───────────┐
        ↓                       ↓
   Has session            No session
        │                       │
        ↓                       ↓
   Validate JWT             Login Page
        │                       │
        ↓                       ↓
   Load tenant config      Phone-first flow (V2)
        │                       │
        ↓                       ↓
   Activate modules        On success → Home
        │
        ↓
       Home
```

### 13.5 Multi-Tenant Switch (Platform Admin)

Platform admins see a sidebar entry "Switch Tenant" → list of all tenants → on
click, JWT updated with new `tenant_id` claim → page reloads scoped to new tenant.

---

## 14. Cross-Cutting: Notifications

### 14.1 Channels

- **Push (FCM)**: foreground, background, terminated app.
- **In-app**: notification bell, persisted list via `notifications` table.

### 14.2 Types

| Type | Source | Default scope |
|---|---|---|
| `new_comment` | Papan Warga | post author |
| `new_announcement` | Pengumuman | all residents (if priority `important`+) |
| `urgent_announcement` | Pengumuman | all residents, **bypass preferences** |
| `payment_reminder` | Iuran | unpaid residents |
| `report_created` | Laporan Darurat | admins + security role |
| `report_status_changed` | Laporan Darurat | reporter |

### 14.3 User Preferences

- Per-module on/off toggle (`notification_preferences` table).
- `urgent_announcement` cannot be disabled.
- Defaults: all on for first-time users.

### 14.4 Delivery Resilience

- Invalid / expired FCM tokens removed from `device_tokens` table; batch continues.
- One failure does not abort batch.
- Retry not implemented (FCM has its own retry).

---

## 15. Cross-Cutting: Multi-Tenancy & Tenant Config

### 15.1 Per-Tenant Customisation

Stored in `tenants` table:

- **Branding**: primary_color (hex), logo_url, secondary_color.
- **Terminology**: JSON map (`unit → "Blok"`, `zone → "Cluster"`, etc.).
- **Structural hierarchy**: array of strings (`["blok", "nomor"]` for cluster).
- **Active modules**: text[] of module IDs.
- **Settings**: JSON (`require_admin_approval`, etc.).

### 15.2 Community Type Defaults

| Type | Hierarchy | Tag presets | Terminology |
|---|---|---|---|
| `cluster` | `["blok", "nomor"]` | info, jual-beli, kehilangan, diskusi, keamanan | unit→Blok, zone→Cluster |
| `apartment` | `["tower", "lantai", "unit"]` | info, jual-beli, kehilangan, diskusi, fasilitas, parkir | unit→Unit, zone→Tower |
| `kampung` | `["rt", "rw", "nomor"]` | info, jual-beli, kehilangan, diskusi, gotong-royong | unit→Rumah, zone→RT |

### 15.3 Module Activation

- Stored as `active_module_ids` in `tenants.active_module_ids`.
- Toggling a module: data preserved when off, reactivation restores access.
- Dependencies validated before activation.

### 15.4 Roles

Per-tenant roles in `role_definitions`:

- System defaults: `super_admin`, `admin`, `resident` (cannot be deleted).
- Custom: tenant-defined (e.g., `ketua_rt`, `bendahara`, `security`).
- Each role has `permissions: text[]` (e.g., `manage_iuran`, `create_announcement`).

---

## 16. Admin Panel (Web)

### 16.1 Purpose

Replaces resorting to spreadsheets for bulk operations. Optimised for tablet +
desktop. Same Supabase backend, same RLS, same data as mobile app.

### 16.2 Pages

| Path | Purpose |
|---|---|
| `/login` | Email + password |
| `/` (dashboard) | Stats: residents, posts this month, unread %, dues collection |
| `/residents` | List, approve, suspend, role assignment, pre-registered tab |
| `/residents/add` | Manual or bulk CSV import of pre-registered warga |
| `/announcements` | List, create, pin, delete |
| `/announcements/new` | Create with title, body, attachments, priority |
| `/iuran` | Index → 5 sub-pages |
| `/iuran/categories` | CRUD dues categories |
| `/iuran/payments` | Bulk payment recording |
| `/iuran/tracker` | Per-month per-category status table (NEW) |
| `/iuran/expenditures` | Log expenditures, view balance |
| `/iuran/publish` | Broadcast tagihan to all warga |
| `/modules` | Toggle per-tenant modules |
| `/tags` | CRUD Papan Warga tags |
| `/settings` | Branding, terminology, invite code, approval setting |
| `/platform/switch` | (super admin) switch tenant |
| `/platform/tenants` | (super admin) create + manage tenants |
| `/platform/transfers` | (super admin) account transfer audit log |

### 16.3 Design

Per `.kiro/steering/ui-design-system.md` adapted for desktop:

- Sidebar nav (collapsible mobile)
- Card-based content
- Tables for bulk operations
- Modal dialogs for confirms / forms

### 16.4 Authentication

Same Supabase Auth as mobile. Only users with `admin` / `super_admin` /
`platform_admin` roles can access — middleware (`src/middleware.ts`) enforces.

---

## 17. Platform Admin Capabilities

### 17.1 Tenant Creation Wizard

Steps:
1. Community name (e.g., "Cluster Diamond")
2. Community type (cluster / apartment / kampung)
3. Initial admin: phone, name, email
4. Confirmation

On submit:
- Creates `tenants` row with defaults.
- Generates unique invite code.
- Seeds `role_definitions` with system roles.
- Activates all MVP modules.
- Creates initial admin user (with email login enabled — `Edge Function create-user`).
- Returns invite code + admin credentials for onboarding.

### 17.2 Tenant Management

- View all tenants.
- Edit tenant details (name, branding).
- Deactivate tenant (soft delete; data retained but inaccessible).
- Hard delete tenant (only via `delete-tenant` Edge Function with confirmation).

### 17.3 Cross-Tenant Login

Platform admin logs into admin panel → sidebar lists all tenants → switching
updates JWT `app_metadata.tenant_id` → all subsequent queries scoped to selected
tenant.

### 17.4 Audit Log

`account_transfer_log` viewable by platform admins, ordered by time, with masked
phones.

---

## 18. Account Transfer

### 18.1 Use Cases

- Resident gets new phone number.
- Unit changes hands (sold, rented, family member takes over).
- Phone lost; admin issues replacement.

### 18.2 Flow

1. Admin opens resident detail → "Transfer Akun".
2. Enter new phone + confirmation.
3. System:
   - Updates `profiles.phone`.
   - Revokes all current sessions for the user.
   - Resets `has_claimed = false` so new phone goes through claim-account flow.
   - Inserts row into `account_transfer_log` with masked old + new phone.
4. New phone holder downloads app → enters phone → set password → claims account.

### 18.3 Data Preservation

- Profile data (name, unit, status) preserved.
- Payment history preserved (linked to `profiles.id`, not phone).
- Posts and comments preserved.
- Notifications history preserved.

### 18.4 Audit

Every transfer logged. Fields: resident_id, old_phone (masked), new_phone (masked),
admin_user_id, timestamp. Retained indefinitely.

---

## 19. Configurable Tags

### 19.1 Purpose

Replace hardcoded post tags with per-tenant configuration. Different communities
have different conversation patterns — mosque-centric kampung wants
`gotong-royong`, apartemen wants `parkir`.

### 19.2 Capabilities

- Admin defines tags: name (slug), display_name, sort_order, is_active.
- Add, rename, reorder, deactivate (soft — preserves existing posts).
- Validation enforced application-side, not database CHECK constraint.
- Default tags seeded based on community type.

### 19.3 Permissions

| Action | Resident | Admin | Super Admin |
|---|---|---|---|
| View tags (in picker) | ✅ | ✅ | ✅ |
| Manage tags | ❌ | ✅ | ✅ |

### 19.4 Edge Cases

- Tag deactivated while posts use it → posts retain tag, picker hides it.
- Tag name (slug) collision → unique constraint on `(tenant_id, name)`.

---

## 20. Non-Functional Requirements

### 20.1 Performance (per spec I2)

| Metric | Target |
|---|---|
| Home screen first paint on 4G | ≤ 2s |
| Timeline pagination (next 20) | ≤ 1s |
| Post submission (text only) | ≤ 3s |
| Admin panel page load | ≤ 3s |

### 20.2 Scalability (per spec I3)

| Metric | Target |
|---|---|
| Residents per tenant | up to 500 |
| Concurrent tenants per Supabase project | up to 50 |
| Concurrent active users per tenant (peak) | up to 100 |

### 20.3 Availability

- Backend (Supabase): inherits Supabase SLA (99.9% target).
- App: works offline for read; writes queue and sync on reconnect.

### 20.4 Security (per spec I4)

- TLS 1.2+ in transit.
- RLS on every table.
- Tokens in platform-native secure storage.
- Input sanitisation on all UGC.
- See `.kiro/steering/security.md` for full details.

### 20.5 Accessibility

- Touch targets min 44×44 px.
- Color contrast WCAG AA (where feasible — reviewed manually, not auto-tested).
- Screen reader labels on icons (Indonesian).
- No reliance on colour alone for status.

### 20.6 Localisation

- MVP: Indonesian only.
- Phase 2: English + selected daerah languages.
- Currency: Rupiah, format `Rp 150.000`.
- Dates: relative ≤ 7 days, absolute beyond.

---

## 21. Tech Stack

### 21.1 Mobile App

- **Flutter 3.x** (stable channel)
- **State**: `flutter_bloc` 9.x
- **Routing**: `go_router` 15.x with `StatefulShellRoute`
- **Local DB**: `drift` 2.x (SQLite-based)
- **Backend SDK**: `supabase_flutter` 2.x
- **Push**: `firebase_messaging` 15.x
- **Auth storage**: `flutter_secure_storage`
- **Biometric**: `local_auth`
- **Connectivity**: `connectivity_plus`

### 21.2 Admin Panel

- **Next.js 14** (App Router)
- **TypeScript**
- **Tailwind CSS**
- **Supabase JS SDK** (`@supabase/supabase-js`)
- **Heroicons**
- **Headless UI** for dialogs

### 21.3 Backend

- **Supabase** (PostgreSQL 15 + Auth + Storage + Realtime + Edge Functions)
- **Edge Functions**: Deno (TypeScript), `import_map.json`
- **Push**: Firebase Cloud Messaging via Edge Function
- **Payments**: Midtrans (sandbox + production)

### 21.4 Testing

- Mobile: `flutter_test`, `bloc_test`, `mocktail`, `glados` (PBT)
- Admin panel: `vitest`, `@testing-library/react` (where applicable)

### 21.5 CI/CD

- **Phase 2**: GitHub Actions running analyze + test + build per push.
- **Distribution Phase 2**: TestFlight (iOS), Firebase App Distribution (Android),
  Vercel auto-deploy (admin panel).

---

## 22. Compliance & Legal

### 22.1 Privacy Policy

Hosted at `docs/privacy-policy.md`. Covers:
- What data is collected (phone, name, unit, payments, posts).
- How it's used (community management only, no third-party sharing).
- Storage location (Supabase, Asia-Southeast region).
- User rights (data export, deletion).
- Contact: privacy@tetangga.app.

### 22.2 Terms of Service

Hosted at `docs/terms-of-service.md`. Covers:
- Eligibility (Indonesian residents in registered communities).
- Acceptable use (no harassment, no commercial abuse beyond marketplace).
- Account responsibilities.
- Termination.
- Limitation of liability.

### 22.3 Data Residency

- Supabase project in `ap-southeast-1` (Singapore).
- No data transferred outside ASEAN.
- FCM payloads contain no PII (just notification IDs).

### 22.4 Indonesian Regulation

- UU PDP (Undang-Undang Perlindungan Data Pribadi) compliant — privacy notice,
  consent on registration, data deletion on request.
- Data breach notification within 72h per UU PDP requirements.

---

## 23. Roadmap & Phases

### 23.1 Phase 1 — MVP (Shipped)

- Multi-tenant infra + RLS
- Auth (V1 + V2 onboarding)
- All six modules listed
- Admin panel with all major pages
- Platform admin capabilities
- Indonesian-only UI

### 23.2 Phase 2 — Hardening (Next 3 months)

Per remediation roadmap in `docs/code-review-response.md`:

1. Property tests activated (Property 1, 7, 12, ...) — safety net first
2. CI/CD setup
3. Hapus dead code (`IuranDashboardPage`)
4. Fix Hero tag pattern
5. Refactor `marketplace` to BLoC + Repository (pilot for pattern standard)
6. Realtime for `papan_warga` and `pengumuman`
7. Split `lainnya_module`
8. `freezed` + `json_serializable` rollout

### 23.3 Phase 3 — UX & Scale (3–6 months)

- i18n (English first)
- Skeleton loader + standardised states
- Refactor `laporan_darurat` and `notifications` to BLoC + Repo
- Replace Midtrans polling with Realtime
- Dependency injection via `get_it`
- Admin panel: search across modules

### 23.4 Phase 4 — New Modules (6–12 months)

Candidates (priority TBD by user feedback):

- **Booking Fasilitas**: gym, swimming pool, function room reservation.
- **Visitor Management**: pre-register tamu, security check-in/out.
- **Inventory / Aset**: shared community equipment tracking.
- **KAS Sosial**: separate from Iuran for ad-hoc collections (sumbangan kematian, etc.).
- **Forum Diskusi**: threaded discussions (more structured than Papan Warga).

### 23.5 Phase 5 — Platform Growth (12 months+)

- Self-service tenant creation (onboarding wizard for community admins)
- White-label for property management companies
- API for third-party integrations
- Web app for residents (companion to mobile)

---

## 24. Open Questions & Risks

### 24.1 Open Questions

1. **Marketplace moderation**: how do we handle inappropriate listings? MVP: admin
   delete only. Future: report-flag flow.
2. **Anonymous emergency reports**: MVP rejects (every report has authenticated
   author). Should we allow in cases like reporting a neighbour?
3. **Multi-tenant per user**: e.g., a person who owns units in 2 clusters. Currently
   not supported. Demand unclear.
4. **Currency other than Rupiah**: not on roadmap. Reconsider if expansion outside
   Indonesia.

### 24.2 Risks

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Supabase outage | Low | High | Multi-region failover (Phase 5) |
| Service role key leak | Low | Critical | CI scanner + key rotation procedure |
| Adoption stall (low DAU) | Medium | High | Direct admin support during onboarding; feedback loop |
| Spam in Papan Warga | Medium | Medium | Content moderation tools post-MVP |
| Legal: warga sues over dispute (data accuracy) | Low | Medium | Audit logs + admin sign-off on changes |
| Tech debt slows delivery | High | Medium | `engineering-practices.md` enforced via CI |

---

## 25. Appendix: Known Debt

This is the list of acknowledged technical debt with an assigned remediation phase.
Sourced from `docs/code-review-response.md`.

### 25.1 Pattern Inconsistency

| Module | Issue | Fix in phase |
|---|---|---|
| `marketplace` | Direct Supabase calls from widgets, no BLoC | Phase 2 |
| `laporan_darurat` | Same | Phase 3 |
| `notifications` | Partial implementation | Phase 3 |
| `lainnya_module` | God module (~1200 lines) | Phase 2 (split into sub-pages) |

### 25.2 Duplicate Code

| Code | Current location | Should be |
|---|---|---|
| `ThousandsSeparatorFormatter` | `marketplace_page.dart` | `lib/core/utils/price_format.dart` |
| `_priceHelperText` / `_trimZeros` | duplicated in marketplace + my_items | same as above |
| `_formatPrice` | duplicated | `lib/core/utils/currency.dart` |

### 25.3 Dead Code

| Item | Action |
|---|---|
| `IuranDashboardPage` | Delete (Phase 2) |

### 25.4 Test Gaps

- Property tests designed in spec but never executed (sub-tasks `*` in `tasks.md`)
- Zero widget tests
- Zero integration tests
- Zero BLoC tests

All addressed in Phase 2.

### 25.5 Other

| Issue | Phase |
|---|---|
| No CI/CD | Phase 2 |
| No `freezed` / `json_serializable` | Phase 2 (rolling) |
| No i18n | Phase 3 |
| Polling Midtrans | Phase 3 (replace with Realtime) |
| Hero tags using free-form text | Phase 2 |
| `context.read` from `initState` (one site) | Phase 2 |
| No DI framework | Phase 3 (after pattern standardised) |

---

## Document Maintenance

- Update this PRD when: a module changes scope, a new module ships, a phase
  completes, or success metrics shift materially.
- Engineering specs (`.kiro/specs/**`) are the contract for engineering;
  this PRD is the contract for product alignment.
- Disagreement between docs → escalate to Product owner; never silently diverge.
