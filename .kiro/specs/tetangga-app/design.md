# Design Document — Tetangga App

## Overview

Tetangga App is a modular, multi-tenant community management platform built with Flutter (mobile) and Supabase (backend). The architecture separates a **Core Platform** layer from self-contained **Feature Modules** that plug in via a defined interface contract. Multi-tenancy is enforced at the database level through PostgreSQL Row-Level Security (RLS) with `tenant_id` scoping on every table.

### Key Architectural Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Module registration | Compile-time registry with runtime activation | Modules are known at build time (Flutter can't load code dynamically), but activation per tenant is runtime-configurable |
| Event bus | In-process Dart Stream + Supabase Realtime for cross-device | Keeps local communication fast; Supabase Realtime handles multi-device sync |
| Tenant config loading | Loaded at login, cached in memory + drift | Avoids repeated DB calls; drift persists for offline access |
| Module navigation | Dynamic composition from registry | UI Shell queries active modules and builds navigation at runtime |
| RLS strategy | `tenant_id` column on all tables + JWT custom claims | Single shared schema with row-level isolation; tenant_id in JWT prevents spoofing |
| Offline queue | Per-module drift queue with ordered replay | Each module manages its own pending writes; Core Platform orchestrates sync |
| Local database | drift (SQLite wrapper) | Actively maintained, SQL-based aligns with PostgreSQL mental model, replaces deprecated Isar |
| Admin panel | Next.js + Tailwind CSS on Vercel | Shares Supabase backend, responsive for tablet/desktop, fast deployment |
| PBT library | glados (primary), fast_check (fallback) | glados is Dart-native; fast_check as backup if SDK compatibility issues arise |

### System Context

```mermaid
graph TB
    subgraph "Mobile App (Flutter)"
        Shell[UI Shell]
        Core[Core Platform Layer]
        Modules[Feature Modules]
    end
    
    subgraph "Backend (Supabase)"
        Auth[Supabase Auth]
        DB[(PostgreSQL + RLS)]
        Storage[Supabase Storage]
        RT[Supabase Realtime]
        EF[Edge Functions]
    end
    
    subgraph "External Services"
        FCM[Firebase Cloud Messaging]
    end
    
    Shell --> Core
    Shell --> Modules
    Modules --> Core
    Core --> Auth
    Core --> DB
    Core --> Storage
    Core --> RT
    Core --> EF
    EF --> FCM
```

## Architecture

### Layered Architecture

The system follows a layered architecture with strict dependency rules:

```
┌─────────────────────────────────────────────────────┐
│                   UI Shell Layer                      │
│  (Navigation, Theming, Module Mounting, Branding)    │
├─────────────────────────────────────────────────────┤
│              Feature Module Layer                     │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐          │
│  │  Papan   │  │Pengumuman│  │  Iuran   │  ...     │
│  │  Warga   │  │  Resmi   │  │          │          │
│  └──────────┘  └──────────┘  └──────────┘          │
├─────────────────────────────────────────────────────┤
│              Core Platform Layer                      │
│  ┌────────┐ ┌──────────┐ ┌────────┐ ┌───────────┐  │
│  │  Auth  │ │  Module  │ │ Event  │ │Notification│  │
│  │Service │ │ Registry │ │  Bus   │ │  Engine    │  │
│  └────────┘ └──────────┘ └────────┘ └───────────┘  │
│  ┌────────┐ ┌──────────┐ ┌────────┐               │
│  │Storage │ │  Tenant  │ │Offline │               │
│  │Service │ │  Config  │ │ Queue  │               │
│  └────────┘ └──────────┘ └────────┘               │
├─────────────────────────────────────────────────────┤
│              Data Layer                              │
│  ┌────────────────┐  ┌────────────────┐            │
│  │  Supabase SDK  │  │  drift (SQLite) │            │
│  └────────────────┘  └────────────────┘            │
└─────────────────────────────────────────────────────┘
```

**Dependency Rules:**
- Feature Modules depend on Core Platform (never on each other)
- Core Platform depends on Data Layer
- UI Shell depends on Core Platform and Feature Modules (for mounting)
- Communication between modules is exclusively via Event Bus

### Module Lifecycle

```mermaid
stateDiagram-v2
    [*] --> Registered: App startup
    Registered --> Activated: Tenant has module enabled
    Activated --> Initialized: Module.initialize() called
    Initialized --> Running: Navigation mounted
    Running --> Suspended: Module disabled by admin
    Suspended --> Activated: Module re-enabled
    Running --> Disposed: App shutdown
    Disposed --> [*]
```

## Components and Interfaces

### Module Interface Contract

Every Feature Module must implement this abstract interface:

```dart
/// The contract every Feature Module must implement to integrate
/// with the Core Platform.
abstract class FeatureModule {
  /// Unique identifier for this module (e.g., 'papan_warga')
  String get moduleId;

  /// Human-readable display name (localized via tenant terminology)
  String get displayName;

  /// Module version following semver
  String get version;

  /// List of module IDs this module depends on (empty for no deps)
  List<String> get dependencies;

  /// Icon for navigation display
  IconData get icon;

  /// Navigation route path
  String get routePath;

  /// Permission declarations this module requires
  List<ModulePermission> get permissions;

  /// Notification types this module can emit
  List<NotificationType> get notificationTypes;

  /// Called when the module is activated for a tenant.
  /// Use for one-time setup, BLoC registration, etc.
  Future<void> initialize(CoreServices services);

  /// Returns the root widget/page for this module
  Widget buildRoot(BuildContext context);

  /// Called when the module is deactivated or app shuts down.
  /// Clean up resources, close streams.
  Future<void> dispose();
}

/// Permissions a module declares it needs
class ModulePermission {
  final String permissionId;
  final String displayName;
  final String description;
  final List<String> defaultRoles; // roles that get this by default

  const ModulePermission({
    required this.permissionId,
    required this.displayName,
    required this.description,
    required this.defaultRoles,
  });
}

/// Notification types a module can emit
class NotificationType {
  final String typeId;
  final String displayName;
  final bool isEmergency; // bypasses user preferences

  const NotificationType({
    required this.typeId,
    required this.displayName,
    this.isEmergency = false,
  });
}
```

### Core Services Interface

The Core Platform exposes services to modules through a single access point:

```dart
/// Services provided by Core Platform to Feature Modules
abstract class CoreServices {
  /// Current authenticated user context
  AuthContext get authContext;

  /// Tenant configuration (branding, terminology, roles)
  TenantConfig get tenantConfig;

  /// Notification dispatch service
  NotificationService get notifications;

  /// File storage service
  StorageService get storage;

  /// Event bus for inter-module communication
  EventBus get eventBus;

  /// Offline queue for pending writes
  OfflineQueue get offlineQueue;

  /// Supabase client (pre-configured with tenant context)
  SupabaseClient get supabase;
}

/// Authenticated user context
class AuthContext {
  final String userId;
  final String tenantId;
  final String displayName;
  final String unit;
  final List<String> roles;
  final Map<String, bool> permissions;

  bool hasPermission(String permissionId) => permissions[permissionId] ?? false;
  bool hasRole(String role) => roles.contains(role);
}
```

### Event Bus Interface

```dart
/// Event bus for decoupled inter-module communication
abstract class EventBus {
  /// Publish an event to all subscribers
  void publish(AppEvent event);

  /// Subscribe to events of a specific type
  Stream<T> on<T extends AppEvent>();

  /// Subscribe to all events (for logging/debugging)
  Stream<AppEvent> get allEvents;

  /// Dispose all subscriptions
  void dispose();
}

/// Base event envelope
abstract class AppEvent {
  final String eventType;
  final String sourceModule;
  final String tenantId;
  final DateTime timestamp;
  final Map<String, dynamic> payload;

  const AppEvent({
    required this.eventType,
    required this.sourceModule,
    required this.tenantId,
    required this.timestamp,
    required this.payload,
  });
}

// Example concrete events
class PostCreatedEvent extends AppEvent { /* ... */ }
class AnnouncementPublishedEvent extends AppEvent { /* ... */ }
class PaymentRecordedEvent extends AppEvent { /* ... */ }
```

### Module Registry

```dart
/// Manages module discovery, activation, and lifecycle
class ModuleRegistry {
  final List<FeatureModule> _availableModules;
  final Map<String, FeatureModule> _activeModules = {};

  /// Register all known modules at app startup (compile-time)
  ModuleRegistry(this._availableModules);

  /// Get modules active for the current tenant
  List<FeatureModule> getActiveModules(TenantConfig config) {
    return _availableModules
        .where((m) => config.activeModuleIds.contains(m.moduleId))
        .toList();
  }

  /// Activate a module: validate deps, call initialize
  Future<bool> activateModule(String moduleId, CoreServices services) async {
    final module = _availableModules.firstWhere((m) => m.moduleId == moduleId);
    
    // Validate dependencies
    for (final dep in module.dependencies) {
      if (!_activeModules.containsKey(dep)) {
        return false; // Dependency not met
      }
    }
    
    await module.initialize(services);
    _activeModules[moduleId] = module;
    return true;
  }

  /// Deactivate a module: call dispose, remove from active
  Future<void> deactivateModule(String moduleId) async {
    final module = _activeModules.remove(moduleId);
    await module?.dispose();
  }
}
```

### Notification Engine

```dart
/// Notification dispatch abstraction over FCM
abstract class NotificationService {
  /// Send to a single user
  Future<void> sendToUser({
    required String userId,
    required String title,
    required String body,
    required String notificationType,
    Map<String, String>? data,
  });

  /// Send to all users with a specific role in the tenant
  Future<void> sendToRole({
    required String role,
    required String title,
    required String body,
    required String notificationType,
    Map<String, String>? data,
  });

  /// Broadcast to all tenant residents
  Future<void> broadcast({
    required String title,
    required String body,
    required String notificationType,
    Map<String, String>? data,
  });
}
```

### Storage Service

```dart
/// File storage abstraction over Supabase Storage
abstract class StorageService {
  /// Upload a file, returns the public URL
  Future<String> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    String? contentType,
  });

  /// Get a signed URL for private access
  Future<String> getSignedUrl(String bucket, String path);

  /// Delete a file
  Future<void> delete(String bucket, String path);
}
```

### Offline Queue

```dart
/// Manages pending write operations during offline periods
abstract class OfflineQueue {
  /// Enqueue a write operation
  Future<void> enqueue(QueuedOperation operation);

  /// Get all pending operations in order
  Future<List<QueuedOperation>> getPending();

  /// Process all pending operations (called on connectivity restore)
  Future<List<QueueResult>> flush();

  /// Remove a successfully processed operation
  Future<void> remove(String operationId);
}

class QueuedOperation {
  final String id;
  final String moduleId;
  final String operationType; // 'insert', 'update', 'delete'
  final String table;
  final Map<String, dynamic> data;
  final DateTime createdAt;

  const QueuedOperation({
    required this.id,
    required this.moduleId,
    required this.operationType,
    required this.table,
    required this.data,
    required this.createdAt,
  });
}
```

### Tag Configuration Interface

```dart
/// Manages per-tenant tag configuration for Papan Warga
abstract class TagConfigService {
  /// Get all active tags for the current tenant
  Future<List<TagDefinition>> getActiveTags();

  /// Validate a tag name against the tenant's active tags
  Future<bool> isValidTag(String tagName);

  /// Admin: add a new tag
  Future<TagDefinition> addTag({required String name, required String displayName});

  /// Admin: deactivate a tag (preserves existing posts)
  Future<void> deactivateTag(String tagId);

  /// Admin: reorder tags
  Future<void> reorderTags(List<String> tagIdsInOrder);
}

class TagDefinition {
  final String id;
  final String tenantId;
  final String name;
  final String displayName;
  final int sortOrder;
  final bool isActive;

  const TagDefinition({
    required this.id,
    required this.tenantId,
    required this.name,
    required this.displayName,
    required this.sortOrder,
    required this.isActive,
  });
}
```

### Expenditure Service Interface

```dart
/// Manages expenditure tracking for the Iuran module
abstract class ExpenditureService {
  /// Log a new expenditure (admin only)
  Future<Expenditure> logExpenditure({
    required String categoryId,
    required String description,
    required int amount,
    required DateTime expenditureDate,
    String? proofImageUrl,
  });

  /// Get expenditure history with optional filters
  Future<List<Expenditure>> getExpenditures({
    String? categoryId,
    DateTime? startDate,
    DateTime? endDate,
  });

  /// Get monthly summary grouped by category
  Future<List<MonthlySummary>> getMonthlySummary(int year, int month);

  /// Calculate community balance: total collected - total spent
  Future<BalanceSummary> getBalance();
}

class Expenditure {
  final String id;
  final String tenantId;
  final String categoryId;
  final String categoryName;
  final String description;
  final int amount;
  final DateTime expenditureDate;
  final String? proofImageUrl;
  final String recordedBy;
  final DateTime createdAt;

  const Expenditure({
    required this.id,
    required this.tenantId,
    required this.categoryId,
    required this.categoryName,
    required this.description,
    required this.amount,
    required this.expenditureDate,
    this.proofImageUrl,
    required this.recordedBy,
    required this.createdAt,
  });
}

class BalanceSummary {
  final int totalCollected;
  final int totalSpent;
  final int remainingBalance;

  const BalanceSummary({
    required this.totalCollected,
    required this.totalSpent,
    required this.remainingBalance,
  });
}
```

### Account Transfer Interface

```dart
/// Manages account transfers (admin operation)
abstract class AccountTransferService {
  /// Transfer a resident's account to a new phone number
  /// Invalidates old sessions, updates phone, logs audit entry
  Future<void> transferAccount({
    required String residentId,
    required String newPhoneNumber,
  });

  /// Get transfer audit log for the tenant
  Future<List<TransferLogEntry>> getTransferLog();
}

class TransferLogEntry {
  final String id;
  final String tenantId;
  final String residentId;
  final String oldPhoneMasked;
  final String newPhoneMasked;
  final String performedBy;
  final DateTime createdAt;

  const TransferLogEntry({
    required this.id,
    required this.tenantId,
    required this.residentId,
    required this.oldPhoneMasked,
    required this.newPhoneMasked,
    required this.performedBy,
    required this.createdAt,
  });
}

## Data Models

### Core Platform Schema

```sql
-- ============================================================
-- CORE PLATFORM TABLES
-- ============================================================

-- Tenants (communities)
CREATE TABLE tenants (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  community_type TEXT NOT NULL CHECK (community_type IN ('cluster', 'apartment', 'kampung')),
  invite_code TEXT UNIQUE NOT NULL,
  branding JSONB NOT NULL DEFAULT '{}',
  -- branding: { primary_color, logo_url, secondary_color }
  terminology JSONB NOT NULL DEFAULT '{}',
  -- terminology: { unit: "Blok", zone: "Cluster", ... }
  structural_hierarchy JSONB NOT NULL DEFAULT '[]',
  -- structural_hierarchy: ["blok", "nomor"] or ["tower", "lantai", "unit"]
  active_module_ids TEXT[] NOT NULL DEFAULT '{}',
  settings JSONB NOT NULL DEFAULT '{}',
  -- settings: { require_admin_approval: true, ... }
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Profiles (extends Supabase auth.users)
CREATE TABLE profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  display_name TEXT NOT NULL,
  phone TEXT NOT NULL,
  username TEXT, -- optional, for username/password login
  unit_label TEXT NOT NULL, -- resolved unit (e.g., "Blok A No. 12")
  unit_data JSONB NOT NULL DEFAULT '{}', -- structured: { blok: "A", nomor: "12" }
  avatar_url TEXT,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'active', 'suspended')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Unique username per tenant (only for users who choose username login)
CREATE UNIQUE INDEX idx_profiles_username ON profiles(tenant_id, username) WHERE username IS NOT NULL;

-- Role assignments
CREATE TABLE user_roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  role_name TEXT NOT NULL, -- 'super_admin', 'admin', 'resident', or custom
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(user_id, tenant_id, role_name)
);

-- Role definitions per tenant
CREATE TABLE role_definitions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  role_name TEXT NOT NULL,
  display_name TEXT NOT NULL, -- e.g., "Ketua RT"
  permissions TEXT[] NOT NULL DEFAULT '{}',
  is_system BOOLEAN NOT NULL DEFAULT false, -- system roles can't be deleted
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(tenant_id, role_name)
);

-- Module registry (platform-wide, not per-tenant)
CREATE TABLE module_catalog (
  module_id TEXT PRIMARY KEY,
  display_name TEXT NOT NULL,
  description TEXT,
  version TEXT NOT NULL,
  dependencies TEXT[] NOT NULL DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Device tokens for push notifications
CREATE TABLE device_tokens (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  token TEXT NOT NULL,
  platform TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(user_id, token)
);

-- Notification preferences per user per module
CREATE TABLE notification_preferences (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  module_id TEXT NOT NULL,
  enabled BOOLEAN NOT NULL DEFAULT true,
  UNIQUE(user_id, module_id)
);

-- Event log (for debugging and audit)
CREATE TABLE event_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  event_type TEXT NOT NULL,
  source_module TEXT NOT NULL,
  payload JSONB NOT NULL DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
```

### Feature Module: Papan Warga Schema

```sql
-- ============================================================
-- PAPAN WARGA MODULE TABLES
-- ============================================================

CREATE TABLE papan_warga_posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  author_id UUID NOT NULL REFERENCES profiles(id),
  content TEXT, -- nullable if images-only (but at least one of content/images required)
  images TEXT[] NOT NULL DEFAULT '{}', -- array of storage URLs, max 3
  tag TEXT NOT NULL CHECK (tag IN ('info', 'jual-beli', 'kehilangan', 'diskusi')),
  comment_count INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  -- Constraint: must have content or at least one image
  CONSTRAINT content_or_images CHECK (content IS NOT NULL OR array_length(images, 1) > 0)
);

CREATE TABLE papan_warga_comments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  post_id UUID NOT NULL REFERENCES papan_warga_posts(id) ON DELETE CASCADE,
  author_id UUID NOT NULL REFERENCES profiles(id),
  content TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Indexes for timeline and search
CREATE INDEX idx_posts_tenant_created ON papan_warga_posts(tenant_id, created_at DESC);
CREATE INDEX idx_posts_tenant_tag ON papan_warga_posts(tenant_id, tag);
CREATE INDEX idx_posts_content_search ON papan_warga_posts USING gin(to_tsvector('indonesian', coalesce(content, '')));
CREATE INDEX idx_comments_post ON papan_warga_comments(post_id, created_at);
```

### Feature Module: Pengumuman Schema

```sql
-- ============================================================
-- PENGUMUMAN MODULE TABLES
-- ============================================================

CREATE TABLE pengumuman_announcements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  author_id UUID NOT NULL REFERENCES profiles(id),
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  attachments JSONB NOT NULL DEFAULT '[]', -- [{url, filename, type}]
  priority TEXT NOT NULL DEFAULT 'normal' CHECK (priority IN ('normal', 'important', 'urgent')),
  is_pinned BOOLEAN NOT NULL DEFAULT false,
  read_count INTEGER NOT NULL DEFAULT 0,
  total_recipients INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE pengumuman_read_receipts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  announcement_id UUID NOT NULL REFERENCES pengumuman_announcements(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES profiles(id),
  read_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(announcement_id, user_id)
);

-- Indexes
CREATE INDEX idx_announcements_tenant_pinned ON pengumuman_announcements(tenant_id, is_pinned DESC, created_at DESC);
CREATE INDEX idx_read_receipts_announcement ON pengumuman_read_receipts(announcement_id);
```

### Feature Module: Iuran Schema

```sql
-- ============================================================
-- IURAN MODULE TABLES
-- ============================================================

CREATE TABLE iuran_categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  name TEXT NOT NULL,
  description TEXT,
  amount BIGINT NOT NULL, -- in smallest currency unit (Rupiah)
  frequency TEXT NOT NULL CHECK (frequency IN ('monthly', 'quarterly', 'annual', 'one-time')),
  unit_type_amounts JSONB, -- optional: {"corner": 150000, "standard": 100000}
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE iuran_payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  resident_id UUID NOT NULL REFERENCES profiles(id),
  category_id UUID NOT NULL REFERENCES iuran_categories(id),
  amount BIGINT NOT NULL,
  period_start DATE NOT NULL, -- start of the billing period
  period_end DATE NOT NULL, -- end of the billing period
  payment_date DATE NOT NULL,
  proof_image_url TEXT,
  recorded_by UUID NOT NULL REFERENCES profiles(id), -- admin who recorded
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  -- Prevent duplicate payments for same resident/category/period
  UNIQUE(tenant_id, resident_id, category_id, period_start)
);

CREATE TABLE iuran_billing_periods (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  category_id UUID NOT NULL REFERENCES iuran_categories(id),
  period_start DATE NOT NULL,
  period_end DATE NOT NULL,
  due_date DATE NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(tenant_id, category_id, period_start)
);

CREATE TABLE iuran_reminder_config (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  category_id UUID NOT NULL REFERENCES iuran_categories(id),
  auto_remind BOOLEAN NOT NULL DEFAULT false,
  remind_day_of_month INTEGER CHECK (remind_day_of_month BETWEEN 1 AND 28),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(tenant_id, category_id)
);

-- Indexes
CREATE INDEX idx_payments_tenant_resident ON iuran_payments(tenant_id, resident_id);
CREATE INDEX idx_payments_tenant_category_period ON iuran_payments(tenant_id, category_id, period_start);
CREATE INDEX idx_categories_tenant ON iuran_categories(tenant_id, is_active);
```

### Feature Module: Iuran — Expenditure Schema

```sql
-- ============================================================
-- IURAN MODULE — EXPENDITURE TABLES
-- ============================================================

-- Expenditure categories per tenant
CREATE TABLE iuran_expenditure_categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  name TEXT NOT NULL,
  description TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(tenant_id, name)
);

-- Expenditure records
CREATE TABLE iuran_expenditures (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  category_id UUID NOT NULL REFERENCES iuran_expenditure_categories(id),
  description TEXT NOT NULL,
  amount BIGINT NOT NULL, -- in smallest currency unit (Rupiah)
  expenditure_date DATE NOT NULL,
  proof_image_url TEXT,
  recorded_by UUID NOT NULL REFERENCES profiles(id), -- admin who logged it
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Indexes
CREATE INDEX idx_expenditures_tenant ON iuran_expenditures(tenant_id, expenditure_date DESC);
CREATE INDEX idx_expenditures_tenant_category ON iuran_expenditures(tenant_id, category_id);
CREATE INDEX idx_expenditure_categories_tenant ON iuran_expenditure_categories(tenant_id, is_active);
```

### Configurable Tags Schema

```sql
-- ============================================================
-- CONFIGURABLE TAGS (replaces hardcoded CHECK constraint)
-- ============================================================

-- Tag definitions per tenant
CREATE TABLE papan_warga_tags (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  name TEXT NOT NULL, -- e.g., 'info', 'jual-beli', 'keamanan'
  display_name TEXT NOT NULL, -- e.g., 'Info', 'Jual Beli', 'Keamanan'
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(tenant_id, name)
);

-- Indexes
CREATE INDEX idx_tags_tenant_active ON papan_warga_tags(tenant_id, is_active, sort_order);
```

**Note:** The `papan_warga_posts.tag` column CHECK constraint is removed. Tag validation is now performed at the application layer by checking against the `papan_warga_tags` table for the tenant. The column type remains `TEXT` with a foreign-key-like validation in the application.

### Account Transfer & Audit Schema

```sql
-- ============================================================
-- ACCOUNT TRANSFER AUDIT LOG
-- ============================================================

CREATE TABLE account_transfer_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  resident_id UUID NOT NULL REFERENCES profiles(id),
  old_phone_masked TEXT NOT NULL, -- e.g., '+62***1234'
  new_phone_masked TEXT NOT NULL,
  performed_by UUID NOT NULL REFERENCES profiles(id), -- admin who did it
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_transfer_log_tenant ON account_transfer_log(tenant_id, created_at DESC);
```

### Platform Super Admin Schema

```sql
-- ============================================================
-- PLATFORM-LEVEL SUPER ADMIN
-- ============================================================

-- Platform admins (not tenant-scoped)
CREATE TABLE platform_admins (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(user_id)
);

-- RLS bypass for platform admins on tenant management
CREATE OR REPLACE FUNCTION is_platform_admin()
RETURNS BOOLEAN AS $
  SELECT EXISTS (
    SELECT 1 FROM platform_admins
    WHERE user_id = auth.uid()
  );
$ LANGUAGE sql STABLE SECURITY DEFINER;
```

### Row-Level Security Policies

```sql
-- ============================================================
-- RLS POLICIES (applied to all tables)
-- ============================================================

-- Enable RLS on all tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE papan_warga_posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE papan_warga_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE pengumuman_announcements ENABLE ROW LEVEL SECURITY;
ALTER TABLE pengumuman_read_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE iuran_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE iuran_payments ENABLE ROW LEVEL SECURITY;

-- Helper function: get current user's tenant_id from JWT
CREATE OR REPLACE FUNCTION get_tenant_id()
RETURNS UUID AS $$
  SELECT (auth.jwt() -> 'app_metadata' ->> 'tenant_id')::UUID;
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- Helper function: check if current user has a role
CREATE OR REPLACE FUNCTION has_role(required_role TEXT)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM user_roles
    WHERE user_id = auth.uid()
      AND tenant_id = get_tenant_id()
      AND role_name = required_role
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- Profile policies
CREATE POLICY "Users can view profiles in their tenant"
  ON profiles FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Users can update their own profile"
  ON profiles FOR UPDATE
  USING (id = auth.uid())
  WITH CHECK (tenant_id = get_tenant_id());

-- Posts policies (tenant-scoped)
CREATE POLICY "Users can view posts in their tenant"
  ON papan_warga_posts FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Active users can create posts"
  ON papan_warga_posts FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND author_id = auth.uid()
  );

CREATE POLICY "Authors and admins can delete posts"
  ON papan_warga_posts FOR DELETE
  USING (
    tenant_id = get_tenant_id()
    AND (author_id = auth.uid() OR has_role('admin') OR has_role('super_admin'))
  );

-- Iuran payments: residents see only their own, admins see all in tenant
CREATE POLICY "Residents view own payments"
  ON iuran_payments FOR SELECT
  USING (
    tenant_id = get_tenant_id()
    AND (resident_id = auth.uid() OR has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "Admins can record payments"
  ON iuran_payments FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- Expenditure policies
ALTER TABLE iuran_expenditures ENABLE ROW LEVEL SECURITY;
ALTER TABLE iuran_expenditure_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE papan_warga_tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE account_transfer_log ENABLE ROW LEVEL SECURITY;

CREATE POLICY "All residents can view expenditures in their tenant"
  ON iuran_expenditures FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Admins can create expenditures"
  ON iuran_expenditures FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "All residents can view expenditure categories"
  ON iuran_expenditure_categories FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Admins can manage expenditure categories"
  ON iuran_expenditure_categories FOR ALL
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "All residents can view tags in their tenant"
  ON papan_warga_tags FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Admins can manage tags"
  ON papan_warga_tags FOR ALL
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "Super admins can view transfer log"
  ON account_transfer_log FOR SELECT
  USING (
    tenant_id = get_tenant_id()
    AND has_role('super_admin')
  );

CREATE POLICY "Admins can create transfer log entries"
  ON account_transfer_log FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- Platform admin policies (bypass tenant scoping for tenant management)
CREATE POLICY "Platform admins can view all tenants"
  ON tenants FOR SELECT
  USING (is_platform_admin());

CREATE POLICY "Platform admins can create tenants"
  ON tenants FOR INSERT
  WITH CHECK (is_platform_admin());

CREATE POLICY "Platform admins can update tenants"
  ON tenants FOR UPDATE
  USING (is_platform_admin());
```

## Admin Panel Architecture

### Tech Stack

| Component | Technology | Rationale |
|-----------|-----------|-----------|
| Framework | Next.js 14 (App Router) | React-based, SSR/SSG support, API routes for server-side logic |
| Language | TypeScript | Type safety, shared types with Supabase |
| Styling | Tailwind CSS | Utility-first, responsive design, fast iteration |
| Backend | Supabase JS Client | Same backend as mobile app, shared RLS policies |
| Deployment | Vercel | Zero-config Next.js deployment, edge functions |
| Auth | Supabase Auth (email/phone) | Same auth system as mobile, session sharing |

### Admin Panel Structure

```
admin-panel/
├── src/
│   ├── app/
│   │   ├── layout.tsx              # Root layout with auth guard
│   │   ├── page.tsx                # Dashboard
│   │   ├── login/
│   │   │   └── page.tsx            # Admin login
│   │   ├── residents/
│   │   │   ├── page.tsx            # Resident list
│   │   │   └── [id]/page.tsx       # Resident detail
│   │   ├── announcements/
│   │   │   ├── page.tsx            # Announcement list
│   │   │   └── new/page.tsx        # Create announcement
│   │   ├── iuran/
│   │   │   ├── page.tsx            # Payment overview
│   │   │   ├── categories/page.tsx # Category management
│   │   │   ├── payments/page.tsx   # Payment recording
│   │   │   └── expenditures/page.tsx # Expenditure management
│   │   ├── modules/
│   │   │   └── page.tsx            # Module management
│   │   ├── tags/
│   │   │   └── page.tsx            # Tag configuration
│   │   ├── settings/
│   │   │   └── page.tsx            # Tenant settings
│   │   └── platform/               # Platform super admin only
│   │       ├── tenants/page.tsx    # Tenant list
│   │       ├── tenants/new/page.tsx # Tenant creation wizard
│   │       └── transfers/page.tsx  # Transfer audit log
│   ├── components/
│   │   ├── ui/                     # Shared UI components
│   │   ├── forms/                  # Form components
│   │   └── layouts/                # Layout components
│   ├── lib/
│   │   ├── supabase/
│   │   │   ├── client.ts           # Supabase client setup
│   │   │   ├── server.ts           # Server-side Supabase client
│   │   │   └── middleware.ts       # Auth middleware
│   │   ├── hooks/                  # React hooks
│   │   └── utils/                  # Utility functions
│   └── types/
│       └── database.ts             # Generated Supabase types
├── tailwind.config.ts
├── next.config.js
└── package.json
```

### Admin Panel Data Flows

```mermaid
sequenceDiagram
    participant Admin as Admin (Browser)
    participant Panel as Next.js App
    participant Auth as Supabase Auth
    participant DB as PostgreSQL + RLS
    participant Storage as Supabase Storage

    Admin->>Panel: Login with phone/email
    Panel->>Auth: signInWithPassword
    Auth-->>Panel: Session + JWT
    Panel->>DB: Verify admin role (user_roles)
    DB-->>Panel: Role confirmed
    Panel->>Panel: Render admin dashboard
    
    Note over Admin,Storage: Example: Record bulk payment
    Admin->>Panel: Submit bulk payment form
    Panel->>Storage: Upload proof images
    Storage-->>Panel: Image URLs
    Panel->>DB: INSERT multiple iuran_payments
    DB-->>Panel: Success (RLS validates admin role)
    Panel->>Admin: Show success confirmation
```

### Tenant Creation Flow

```mermaid
sequenceDiagram
    participant SA as Platform Super Admin
    participant Panel as Admin Panel
    participant DB as PostgreSQL
    participant Auth as Supabase Auth

    SA->>Panel: Open tenant creation wizard
    Panel->>Panel: Step 1: Community name + type
    Panel->>Panel: Step 2: Initial admin phone + name
    Panel->>Panel: Step 3: Review & confirm
    SA->>Panel: Confirm creation
    
    Panel->>DB: INSERT tenant (name, type, defaults)
    DB-->>Panel: Tenant created (with generated invite_code)
    Panel->>DB: INSERT role_definitions (super_admin, admin, resident)
    Panel->>DB: INSERT papan_warga_tags (type-based defaults)
    Panel->>DB: INSERT iuran_expenditure_categories (defaults)
    Panel->>Auth: Create auth user for initial admin
    Auth-->>Panel: User created
    Panel->>DB: INSERT profile (initial admin)
    Panel->>DB: INSERT user_roles (super_admin for initial admin)
    Panel-->>SA: Tenant ready, invite code displayed
```

### Account Transfer Flow

```mermaid
sequenceDiagram
    participant Admin as Tenant Admin
    participant Panel as Admin Panel
    participant DB as PostgreSQL
    participant Auth as Supabase Auth

    Admin->>Panel: Select resident → Transfer Account
    Panel->>Panel: Enter new phone number
    Panel->>Panel: Confirmation dialog
    Admin->>Panel: Confirm transfer
    
    Panel->>Auth: Update user phone number
    Auth-->>Panel: Phone updated
    Panel->>Auth: Revoke all sessions for user
    Auth-->>Panel: Sessions revoked
    Panel->>DB: UPDATE profiles SET phone = new_phone
    Panel->>DB: INSERT account_transfer_log
    DB-->>Panel: Transfer complete
    Panel-->>Admin: Success — old sessions invalidated
```

### Data Flow: Authentication & Tenant Association

```mermaid
sequenceDiagram
    participant User as Resident
    participant App as Flutter App
    participant Auth as Supabase Auth
    participant DB as PostgreSQL
    participant Config as Tenant Config

    User->>App: Choose login method (Phone/Password or Username/Password)
    
    alt Phone + Password Login
        User->>App: Enter phone number and password
        App->>Auth: signInWithPassword(phone, password)
    else Username + Password Login
        User->>App: Enter username and password
        App->>Auth: signInWithPassword(username, password)
    end
    
    Auth-->>App: JWT (with user_id)
    App->>DB: Query profile (get tenant_id)
    DB-->>App: Profile + tenant_id
    App->>Auth: Update JWT claims (tenant_id, roles)
    App->>Config: Load TenantConfig
    Config-->>App: Branding, terminology, active modules
    App->>App: Initialize ModuleRegistry with active modules
    App->>App: Render UI Shell with tenant branding
```

### Data Flow: Post Creation (with offline support)

```mermaid
sequenceDiagram
    participant User as Resident
    participant UI as Papan Warga UI
    participant BLoC as PostBloc
    participant Queue as OfflineQueue
    participant DB as Supabase DB
    participant Bus as Event Bus
    participant Notif as Notification Engine

    User->>UI: Submit post (text + images)
    UI->>BLoC: CreatePostEvent
    BLoC->>BLoC: Validate (content or images required)
    
    alt Online
        BLoC->>DB: INSERT into papan_warga_posts
        DB-->>BLoC: Success + post record
        BLoC->>Bus: Publish(PostCreatedEvent)
        Bus->>Notif: (if subscribers exist)
    else Offline
        BLoC->>Queue: Enqueue(insert, papan_warga_posts, data)
        Queue-->>BLoC: Queued successfully
        BLoC->>BLoC: Add to local drift cache (optimistic)
    end
    
    BLoC->>UI: Emit PostCreatedState
    UI->>User: Show post in timeline
```

### Data Flow: Module Registration at Startup

```mermaid
sequenceDiagram
    participant App as Flutter App
    participant Registry as ModuleRegistry
    participant Config as TenantConfig
    participant Module as FeatureModule
    participant Shell as UI Shell

    App->>Registry: Register all compiled modules
    App->>Config: Load tenant's active_module_ids
    Config-->>App: ["papan_warga", "pengumuman", "iuran"]
    
    loop For each active module
        App->>Registry: activateModule(moduleId, coreServices)
        Registry->>Registry: Validate dependencies
        Registry->>Module: module.initialize(coreServices)
        Module-->>Registry: Initialized
    end
    
    App->>Shell: Build navigation from active modules
    Shell->>Registry: getActiveModules()
    Registry-->>Shell: [PapanWarga, Pengumuman, Iuran]
    Shell->>Shell: Render bottom nav with module icons/labels
```



## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Tenant Data Isolation

*For any* user session and *for any* database query executed within that session, all returned rows SHALL have a `tenant_id` matching the user's associated tenant. No row belonging to a different tenant shall ever be returned, regardless of the query structure or table queried.

**Validates: Requirements A1.1, A1.2, A1.3, A1.4, I4.2**

### Property 2: Tenant Config Completeness

*For any* valid community type (cluster, apartment, kampung), creating a new tenant with that type SHALL produce a TenantConfig containing all required fields: community name, community type, branding (with primary_color), active_module_ids, terminology mappings appropriate for the type, role definitions (with at least super_admin, admin, resident), and structural hierarchy matching the type.

**Validates: Requirements A2.1, A2.2, A3.2**

### Property 3: Terminology Resolution

*For any* generic term that has a mapping in the tenant's terminology configuration, resolving that term SHALL return the tenant-specific mapped value. For any generic term without a mapping, the generic term itself SHALL be returned unchanged.

**Validates: Requirements A2.4, A3.3, E1.3**

### Property 4: Module Dependency Validation

*For any* module with declared dependencies, activation SHALL succeed only if all dependencies are already active. *For any* module whose dependencies are not met, activation SHALL fail and the module SHALL remain inactive.

**Validates: Requirements B1.4**

### Property 5: Module Activation Reflects in Navigation

*For any* tenant with a set of active modules, the navigation items produced by the UI Shell SHALL contain exactly one entry per active module — no more, no less. When the number of active modules exceeds 5, exactly 5 SHALL appear in bottom navigation and the remainder in an overflow menu.

**Validates: Requirements E2.1, E2.2, E2.3**

### Property 6: Module Interface Compliance

*For any* registered FeatureModule, it SHALL provide non-null values for: moduleId, displayName, version, dependencies list, icon, routePath, permissions list, and notificationTypes list. Calling initialize() followed by dispose() SHALL not throw exceptions.

**Validates: Requirements B2.2, B1.1**

### Property 7: Auth Context Completeness

*For any* authenticated user with an active profile, the AuthContext SHALL contain: a non-empty userId, a valid tenantId matching their profile's tenant, a non-empty displayName, a unit string, at least one role, and a permissions map. The user SHALL belong to exactly one tenant.

**Validates: Requirements B3.2, C1.2, C1.3**

### Property 8: Role Permission Enforcement

*For any* user with a set of roles, and *for any* action requiring a specific permission, the authorization check SHALL return true if and only if at least one of the user's roles includes that permission in its permission set.

**Validates: Requirements C2.3**

### Property 9: Super Admin Invariant

*For any* tenant and *for any* sequence of role removal operations, the system SHALL maintain at least one user with the super_admin role. Any operation that would remove the last super_admin SHALL be rejected.

**Validates: Requirements C2.4**

### Property 10: Notification Recipient Resolution

*For any* notification request with a delivery scope (single user, role-based, or broadcast), the computed recipient list SHALL contain only users within the requesting tenant. Furthermore, *for any* recipient who has disabled notifications for the source module, the notification SHALL be suppressed — UNLESS the notification is categorized as emergency, in which case it SHALL be delivered regardless of preferences.

**Validates: Requirements D1.2, D1.3, D2.2, D2.3**

### Property 11: Invalid Token Resilience

*For any* notification batch containing one or more invalid device tokens, the batch SHALL complete delivery to all valid tokens. Invalid tokens SHALL be removed from the device_tokens table. The batch SHALL NOT fail entirely due to individual token failures.

**Validates: Requirements D1.4**

### Property 12: Post Validation and Round-Trip

*For any* post submission, if the post contains at least one of (non-empty text content, at least one image), it SHALL be accepted and stored. The stored post SHALL contain: author_id, tenant_id, content (if provided), images (if provided, max 3, each ≤ 5MB), a valid tag, and a timestamp. *For any* post with neither text nor images, it SHALL be rejected.

**Validates: Requirements F1.1, F1.2, F1.3, F1.4**

### Property 13: Timeline Ordering

*For any* set of posts within a tenant, querying the timeline SHALL return posts in strictly descending order of created_at timestamp. No post with an earlier timestamp SHALL appear before a post with a later timestamp.

**Validates: Requirements F2.1**

### Property 14: Search and Filter Correctness

*For any* search query string Q and *for any* tag filter T applied to a tenant's posts: all returned posts SHALL satisfy both conditions simultaneously — the post's text content or author name contains Q (case-insensitive), AND the post's tag equals T. No post satisfying both conditions SHALL be excluded from results.

**Validates: Requirements F3.1, F3.2, F3.3**

### Property 15: Comment Deletion Authorization

*For any* comment on a post, deletion SHALL succeed if and only if the requesting user is the post's author OR the requesting user has an admin/super_admin role. All other users SHALL be denied deletion.

**Validates: Requirements F4.3**

### Property 16: Announcement Ordering with Pinning

*For any* set of announcements within a tenant, the display order SHALL place all pinned announcements before all non-pinned announcements. Within each group (pinned and non-pinned), announcements SHALL be ordered by created_at descending.

**Validates: Requirements G2.1, G2.2**

### Property 17: Announcement Creation Authorization

*For any* user attempting to create an announcement, the operation SHALL succeed if and only if the user has the admin or super_admin role. Users with only the resident role SHALL be rejected.

**Validates: Requirements G1.2**

### Property 18: Read Tracking Correctness

*For any* announcement with N total recipients and R unique readers (where R ≤ N), the read_count SHALL equal R, the read percentage SHALL equal (R/N × 100), and the unread list SHALL contain exactly (N - R) residents — specifically those who have not opened the announcement.

**Validates: Requirements G3.1, G3.2, G3.3, G2.4**

### Property 19: Payment Uniqueness Constraint

*For any* payment recording attempt where a payment already exists for the same (tenant_id, resident_id, category_id, period_start) combination, the system SHALL reject the duplicate and the existing record SHALL remain unchanged.

**Validates: Requirements H2.2**

### Property 20: Payment Status Transition

*For any* successful payment recording for a resident, category, and period, the resident's payment status for that category and period SHALL transition from "unpaid" to "paid". The payment record SHALL contain all required fields: resident, unit, category, amount, period, payment_date, and recorded_by.

**Validates: Requirements H2.1, H2.3**

### Property 21: Historical Payment Immutability

*For any* modification to a dues category (amount change, name change), all existing payment records for previous periods SHALL retain their original values. Only future billing periods SHALL reflect the new configuration.

**Validates: Requirements H1.3**

### Property 22: Payment Visibility Isolation

*For any* resident querying their payment data, the results SHALL contain only payments where resident_id matches the requesting user. *For any* community summary view accessed by a non-admin user, no individual resident identifiers or per-resident payment details SHALL be exposed — only aggregate statistics (total collected, total expected, compliance percentage).

**Validates: Requirements H3.3, H4.1, H4.2, H4.3**

### Property 23: Payment Summary Computation

*For any* resident with a set of payment records across categories and periods, the outstanding balance SHALL equal the sum of all unpaid category amounts for current and past-due periods. The summary SHALL correctly reflect paid/unpaid status per category for the current period.

**Validates: Requirements H3.1**

### Property 24: Reminder Recipient Targeting

*For any* payment reminder triggered for a specific dues category and period, the notification SHALL be sent to exactly those residents whose payment status is "unpaid" for that category and period. Residents with "paid" status SHALL NOT receive the reminder. The notification text SHALL include the outstanding amount and category name.

**Validates: Requirements H5.1, H5.3**

### Property 25: Offline Queue Order Preservation

*For any* sequence of write operations queued during offline periods, when connectivity is restored and the queue is flushed, operations SHALL be processed in the exact order they were created (by createdAt timestamp). No operation SHALL be reordered or skipped during flush.

**Validates: Requirements I1.2**

### Property 26: Event Bus Delivery and Fault Tolerance

*For any* event published to the event bus, all active subscribers for that event type within the same tenant SHALL receive the event. The event envelope SHALL contain: event_type, source_module, tenant_id, timestamp, and payload. *If* a subscriber throws an exception during processing, delivery to remaining subscribers SHALL continue uninterrupted.

**Validates: Requirements J2.1, J2.2, J2.3, J2.4**

### Property 27: Input Sanitization

*For any* user-generated content submitted to the platform (post text, comments, announcement body, category names), the stored value SHALL have dangerous content neutralized — specifically HTML tags, script injections, and SQL injection patterns SHALL be escaped or removed before storage.

**Validates: Requirements I4.4**

### Property 28: Configurable Tag Validation

*For any* post submission with a tag value, the post SHALL be accepted if and only if the tag matches an active entry in the tenant's Tag_Config. *For any* tag not present in the tenant's active Tag_Config, the post SHALL be rejected. Deactivated tags SHALL NOT appear in the valid tag set.

**Validates: Requirements M1.1, M1.3, M3.1, M3.2**

### Property 29: Expenditure Balance Calculation

*For any* tenant with a set of payment records (total collected) and expenditure records (total spent), the displayed balance SHALL equal the sum of all payment amounts minus the sum of all expenditure amounts. This calculation SHALL be consistent regardless of the order in which payments and expenditures were recorded.

**Validates: Requirements N3.1, N3.2, N3.3**

### Property 30: Account Transfer Session Invalidation

*For any* account transfer operation, after completion the old phone number's sessions SHALL be invalidated (no active sessions remain for the old credentials). The resident's profile data (name, unit, payment history) SHALL remain intact and associated with the new phone number.

**Validates: Requirements O1.3, O1.4, O1.5**

### Property 31: Platform Admin Tenant Isolation Override

*For any* platform super admin performing tenant management operations, the query SHALL return data across all tenants (bypassing tenant-scoped RLS). *For any* non-platform-admin user, the same query SHALL return only data within their own tenant.

**Validates: Requirements L1.2, L1.4**

### Property 32: Default Tag Seeding by Community Type

*For any* newly created tenant with a given community type, the seeded Tag_Config SHALL contain exactly the default tags specified for that type. Cluster tenants SHALL receive cluster-specific defaults, apartment tenants SHALL receive apartment-specific defaults, and kampung tenants SHALL receive kampung-specific defaults.

**Validates: Requirements M2.1**

### Property 33: Expenditure Visibility

*For any* expenditure record in a tenant, all active residents of that tenant SHALL be able to view the expenditure details (description, amount, category, date). Only admins and super_admins SHALL be able to create or modify expenditure records.

**Validates: Requirements N4.1, N1.3**

## Error Handling

### Error Categories

| Category | HTTP Status | User Impact | Recovery Strategy |
|----------|-------------|-------------|-------------------|
| **Validation** | 400 | Inline field errors | Show specific field error, retain input |
| **Authentication** | 401 | Session expired | Redirect to login, preserve navigation state |
| **Authorization** | 403 | Action denied | Show permission error, suggest contacting admin |
| **Not Found** | 404 | Resource missing | Show empty state or "content removed" message |
| **Conflict** | 409 | Duplicate/stale data | Show conflict message, offer refresh |
| **Rate Limit** | 429 | Too many requests | Show retry timer, auto-retry with backoff |
| **Server Error** | 500 | Backend failure | Show generic error, offer retry, log to analytics |
| **Network Error** | — | No connectivity | Switch to offline mode, queue writes |

### Error Handling Strategy by Layer

**Data Layer (Supabase SDK):**
- Wrap all Supabase calls in try-catch
- Map PostgreSQL error codes to domain exceptions
- RLS violations → `TenantAccessDeniedException`
- Unique constraint violations → `DuplicateRecordException`
- Network timeouts → `NetworkException`

**BLoC Layer (Business Logic):**
- Each BLoC state includes an error variant
- Errors are domain-specific (e.g., `PostValidationError`, `PaymentDuplicateError`)
- BLoCs emit error states that the UI can render appropriately
- BLoCs handle retry logic for transient failures

**UI Layer (Presentation):**
- Global error boundary widget catches unhandled exceptions
- Snackbar for transient errors (network, rate limit)
- Dialog for blocking errors (auth expired, permission denied)
- Inline validation for form errors
- Empty states for "no data" scenarios

### Offline Error Handling

```dart
/// Error handling for offline queue operations
sealed class QueueResult {
  final String operationId;
  const QueueResult(this.operationId);
}

class QueueSuccess extends QueueResult {
  const QueueSuccess(super.operationId);
}

class QueueFailure extends QueueResult {
  final String errorMessage;
  final bool isRetryable;
  const QueueFailure(super.operationId, this.errorMessage, this.isRetryable);
}
```

**Queue Failure Strategy:**
1. On connectivity restore, flush queue in order
2. If an operation fails with a retryable error (timeout, 5xx), retry up to 3 times with exponential backoff
3. If an operation fails with a non-retryable error (409 conflict, 400 validation), mark as failed and notify user
4. Failed operations are retained in queue with error details for user review
5. User can manually retry or discard failed operations

### Notification Engine Error Handling

- Invalid FCM tokens: Remove token, skip delivery, continue batch
- FCM service unavailable: Retry with exponential backoff (max 3 attempts)
- Partial batch failure: Log failures, report success count to caller
- Rate limiting: Queue notifications and process with throttling

## Testing Strategy

### Testing Pyramid

```
         ┌─────────┐
         │   E2E   │  ← 5-10 critical user journeys
         ├─────────┤
         │  Integ  │  ← Supabase RLS, Auth, Storage
         ├─────────┤
         │  Props  │  ← Property-based tests (100+ iterations)
         ├─────────┤
         │  Unit   │  ← BLoC logic, validators, formatters
         └─────────┘
```

### Unit Tests

**Focus areas:**
- BLoC state transitions (given event → expect state)
- Validation logic (post validation, payment validation, input sanitization)
- Data transformations (terminology resolution, payment summary computation)
- Permission checks (role-based authorization logic)
- Offline queue ordering and management

**Framework:** `flutter_test` + `bloc_test`

### Property-Based Tests

**Library:** `glados` (Dart property-based testing library, with `fast_check` as fallback)

**Configuration:**
- Minimum 100 iterations per property test
- Each test tagged with: `Feature: tetangga-app, Property {N}: {title}`

**Properties to implement (from Correctness Properties section):**

| Property | What to Generate | What to Assert |
|----------|-----------------|----------------|
| 1: Tenant Isolation | Random tenant pairs + data rows | Query results scoped to session tenant |
| 3: Terminology Resolution | Random term mappings + lookup keys | Correct resolution or passthrough |
| 4: Module Dependencies | Random dependency graphs | Activation success/failure matches deps |
| 5: Navigation Composition | Random active module sets (1-15) | Correct bottom nav / overflow split |
| 8: Role Permission | Random role-permission matrices + actions | Correct allow/deny decisions |
| 9: Super Admin Invariant | Random role removal sequences | At least one super_admin remains |
| 10: Notification Recipients | Random user sets + preferences + scopes | Correct recipient filtering |
| 12: Post Validation | Random post content (text/images/empty) | Correct accept/reject |
| 13: Timeline Ordering | Random posts with timestamps | Strict descending order |
| 14: Search & Filter | Random posts + queries + tags | Results satisfy both criteria |
| 16: Announcement Ordering | Random announcements (pinned/unpinned) | Pinned first, then chronological |
| 19: Payment Uniqueness | Random payment + duplicate attempts | Duplicate rejected |
| 22: Payment Visibility | Random payments + user roles | Correct data scoping |
| 25: Queue Order | Random queued operations | FIFO processing order |
| 26: Event Bus Delivery | Random events + subscribers (some failing) | All non-failing subscribers receive |
| 27: Input Sanitization | Random strings with injection patterns | Dangerous content neutralized |
| 28: Tag Validation | Random tag configs + post submissions | Correct accept/reject based on active tags |
| 29: Expenditure Balance | Random payments + expenditures | Balance = collected - spent |
| 30: Account Transfer | Random transfer operations | Old sessions invalidated, profile preserved |
| 31: Platform Admin Isolation | Platform admin vs regular user queries | Correct scoping behavior |
| 32: Tag Seeding | Random community types | Correct default tags seeded |
| 33: Expenditure Visibility | Random expenditures + user roles | All residents view, only admins create |

### Integration Tests

**Focus areas:**
- Supabase RLS policy enforcement (actual DB queries across tenant contexts)
- Authentication flow (credentials → session → JWT claims)
- File upload/download via Supabase Storage
- Push notification dispatch via Edge Functions → FCM
- Realtime subscriptions for cross-device sync
- Offline → online sync cycle

**Framework:** `integration_test` (Flutter) + Supabase local dev environment

### End-to-End Tests

**Critical user journeys:**
1. New resident onboarding (register → verify → join tenant → see home)
2. Post creation and timeline browsing
3. Admin publishes urgent announcement → residents receive notification
4. Admin records payment → resident sees updated status
5. Offline post creation → connectivity restore → post appears in timeline

**Framework:** `patrol` or `integration_test` with device automation

### Test Organization

```
test/
├── unit/
│   ├── core/
│   │   ├── auth_context_test.dart
│   │   ├── terminology_resolver_test.dart
│   │   ├── module_registry_test.dart
│   │   ├── event_bus_test.dart
│   │   ├── offline_queue_test.dart
│   │   └── account_transfer_test.dart
│   ├── papan_warga/
│   │   ├── post_validation_test.dart
│   │   ├── post_bloc_test.dart
│   │   ├── search_filter_test.dart
│   │   └── tag_config_test.dart
│   ├── pengumuman/
│   │   ├── announcement_ordering_test.dart
│   │   ├── read_tracking_test.dart
│   │   └── announcement_bloc_test.dart
│   └── iuran/
│       ├── payment_validation_test.dart
│       ├── summary_computation_test.dart
│       ├── reminder_targeting_test.dart
│       ├── expenditure_test.dart
│       └── balance_calculation_test.dart
├── property/
│   ├── tenant_isolation_prop_test.dart
│   ├── terminology_resolution_prop_test.dart
│   ├── module_deps_prop_test.dart
│   ├── navigation_composition_prop_test.dart
│   ├── role_permission_prop_test.dart
│   ├── notification_recipients_prop_test.dart
│   ├── post_validation_prop_test.dart
│   ├── timeline_ordering_prop_test.dart
│   ├── search_filter_prop_test.dart
│   ├── announcement_ordering_prop_test.dart
│   ├── payment_uniqueness_prop_test.dart
│   ├── payment_visibility_prop_test.dart
│   ├── queue_order_prop_test.dart
│   ├── event_bus_delivery_prop_test.dart
│   ├── input_sanitization_prop_test.dart
│   ├── tag_validation_prop_test.dart
│   ├── expenditure_balance_prop_test.dart
│   ├── account_transfer_prop_test.dart
│   ├── platform_admin_isolation_prop_test.dart
│   ├── tag_seeding_prop_test.dart
│   └── expenditure_visibility_prop_test.dart
├── integration/
│   ├── rls_policy_test.dart
│   ├── auth_flow_test.dart
│   ├── notification_dispatch_test.dart
│   ├── offline_sync_test.dart
│   ├── account_transfer_test.dart
│   └── tenant_creation_test.dart
└── e2e/
    ├── onboarding_journey_test.dart
    ├── post_creation_journey_test.dart
    ├── announcement_journey_test.dart
    ├── payment_journey_test.dart
    └── offline_journey_test.dart

admin-panel/
├── __tests__/
│   ├── components/
│   │   ├── auth-guard.test.tsx
│   │   ├── resident-approval.test.tsx
│   │   └── payment-recording.test.tsx
│   ├── pages/
│   │   ├── dashboard.test.tsx
│   │   ├── residents.test.tsx
│   │   ├── announcements.test.tsx
│   │   ├── iuran.test.tsx
│   │   └── tenant-creation.test.tsx
│   └── integration/
│       ├── auth-flow.test.tsx
│       └── tenant-management.test.tsx
```
