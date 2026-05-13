# Tetangga

Modular multi-tenant community management platform for Indonesian residential communities. Replaces fragmented WhatsApp groups with a unified app for clusters, apartments, and kampungs.

## Overview

Tetangga consists of two main components:

- **`tetangga_app/`** — Flutter mobile app (iOS & Android)
- **`admin-panel/`** — Next.js web admin panel

Both share the same Supabase backend with Row-Level Security for tenant isolation.

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    Supabase Backend                       │
│  PostgreSQL + RLS │ Auth │ Storage │ Realtime │ Edge Fn  │
└──────────────────────────┬──────────────────────────────┘
                           │
              ┌────────────┼────────────┐
              │                         │
   ┌──────────▼──────────┐  ┌──────────▼──────────┐
   │   Flutter Mobile     │  │   Next.js Admin     │
   │   (tetangga_app)     │  │   (admin-panel)     │
   └──────────────────────┘  └─────────────────────┘
```

### Mobile App Architecture

```
tetangga_app/lib/
├── core/              # Shared platform services
│   ├── auth/          # Authentication & session
│   ├── config/        # Environment config
│   ├── events/        # Event bus (inter-module)
│   ├── modules/       # Module registry & interface
│   ├── notifications/ # Push notification service
│   ├── offline/       # Offline queue & connectivity
│   ├── realtime/      # Supabase Realtime
│   ├── security/      # Input sanitization
│   ├── storage/       # File storage & media picker
│   ├── tenant/        # Tenant config & terminology
│   └── widgets/       # Shared UI components
├── features/          # Self-contained feature modules
│   ├── papan_warga/   # Community Board
│   ├── pengumuman/    # Official Announcements
│   ├── iuran/         # Dues Dashboard
│   ├── marketplace/   # Buy/Sell
│   ├── laporan_darurat/ # Emergency Reports
│   ├── lainnya/       # Settings & Admin
│   └── notifications/ # Notification Center
├── shell/             # UI Shell (nav, theme, auth screens)
├── app_initializer.dart
├── app.dart
└── main.dart
```

## Features

### Mobile App

| Module | Description | Status |
|--------|-------------|--------|
| **Papan Warga** | Community timeline with posts, images, tags, comments, search | ✅ Production |
| **Pengumuman** | Official announcements with priority, pinning, read tracking | ✅ Production |
| **Iuran** | Dues management, payment recording, expenditure tracking, balance | ✅ Production |
| **Marketplace** | Buy/sell items within community, WhatsApp contact | ✅ Production |
| **Laporan Darurat** | Emergency reports with categories, photo evidence, admin response | ✅ Production |
| **Lainnya** | Profile, settings, admin tools (warga/role/tag management) | ✅ Production |

### Admin Panel

| Feature | Description |
|---------|-------------|
| Dashboard | Community stats, activity chart, recent activity feed |
| Resident Management | View, filter, search residents by status |
| Announcements | Create, pin, delete announcements |
| Iuran | Categories, payments, expenditures management |
| Modules | Enable/disable feature modules per tenant |
| Tags | Manage community post tags |
| Platform (Super Admin) | Multi-tenant management, transfer logs |

### Core Platform

- Multi-tenant isolation via PostgreSQL RLS
- Plugin-like module system with runtime activation
- BLoC state management with repository pattern
- Push notifications via Firebase Cloud Messaging
- Offline queue with connectivity monitoring
- Dynamic theming from tenant branding
- Role-based access control (configurable per tenant)
- Event bus for inter-module communication

## Tech Stack

### Mobile

| Layer | Technology |
|-------|-----------|
| Framework | Flutter 3.11+ / Dart |
| State | flutter_bloc |
| Navigation | go_router |
| Backend | supabase_flutter |
| Local DB | drift (SQLite) |
| Push | firebase_messaging |
| Auth | Supabase Auth + flutter_secure_storage |

### Admin Panel

| Layer | Technology |
|-------|-----------|
| Framework | Next.js 14 (App Router) |
| Styling | Tailwind CSS |
| Backend | Supabase (shared with mobile) |
| Charts | Recharts |
| Forms | react-hook-form + zod |
| Hosting | Vercel |

### Backend

| Service | Technology |
|---------|-----------|
| Database | PostgreSQL (Supabase) |
| Auth | Supabase Auth |
| Storage | Supabase Storage |
| Realtime | Supabase Realtime |
| Security | Row-Level Security policies |

## Getting Started

### Prerequisites

- Flutter SDK 3.11+
- Node.js 18+
- Supabase project (or local via `supabase start`)

### Mobile App

```bash
cd tetangga_app

# Install dependencies
flutter pub get

# Configure environment
cp .env.example .env.local
# Edit .env.local with your Supabase URL and anon key

# Run on device/emulator
flutter run
```

### Admin Panel

```bash
cd admin-panel

# Install dependencies
npm install

# Configure environment
cp .env.local.example .env.local
# Edit .env.local with your Supabase URL and anon key

# Run development server
npm run dev
```

### Database Migrations

Migrations are in `tetangga_app/supabase/migrations/` and should be applied in order:

```bash
cd tetangga_app
supabase db push
```

## Project Structure

```
.
├── tetangga_app/           # Flutter mobile app
│   ├── lib/                # Dart source code
│   ├── supabase/
│   │   └── migrations/     # SQL migrations (RLS, tables, functions)
│   ├── ios/                # iOS native config
│   ├── android/            # Android native config
│   └── pubspec.yaml
├── admin-panel/            # Next.js admin panel
│   ├── src/
│   │   ├── app/            # App Router pages
│   │   ├── components/     # Shared UI components
│   │   ├── lib/            # Utilities & Supabase clients
│   │   └── types/          # TypeScript types
│   ├── tailwind.config.ts
│   └── package.json
└── README.md
```

## Multi-Tenancy

Each community (tenant) gets:
- Isolated data via RLS policies
- Custom branding (colors, logo, name)
- Configurable terminology (Blok/Tower/RT)
- Independent module activation
- Custom roles and permissions

Supported community types:
- **Cluster** — Gated community (Blok/Nomor)
- **Apartment** — High-rise (Tower/Lantai/Unit)
- **Kampung** — Traditional neighborhood (RT/RW/Nomor)

## Design System

The app follows a utility-first design philosophy with:
- Primary color: Teal 600 (`#0D9488`)
- Font: Inter (system fallback)
- Spacing: 4px base unit
- Cards: 12px radius, subtle borders
- Touch targets: minimum 44x44px
- All UI text in Bahasa Indonesia

See `.kiro/steering/ui-design-system.md` for the complete design specification.

## Development

### Running Tests

```bash
# Mobile (Flutter)
cd tetangga_app
flutter test

# Admin Panel
cd admin-panel
npm run test
```

### Code Analysis

```bash
# Flutter
cd tetangga_app
dart analyze lib/

# Admin Panel
cd admin-panel
npm run lint
```

### Building

```bash
# Flutter (APK)
cd tetangga_app
flutter build apk --release

# Flutter (iOS)
cd tetangga_app
flutter build ios --release

# Admin Panel
cd admin-panel
npm run build
```

## Environment Variables

### Mobile (`tetangga_app/.env.local`)

```
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key
```

### Admin Panel (`admin-panel/.env.local`)

```
NEXT_PUBLIC_SUPABASE_URL=https://your-project.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=your-anon-key
```

## License

Private — All rights reserved.
