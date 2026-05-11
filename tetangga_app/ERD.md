# Entity Relationship Diagram — Tetangga App

Database: **Supabase PostgreSQL**  
Multi-tenant strategy: **Shared schema with `tenant_id` column + Row-Level Security (RLS)**  
Total tables: **21** (excluding `auth.users` managed by Supabase Auth)

---

## Legend

- **PK** = Primary Key
- **FK** = Foreign Key
- **UQ** = Unique Constraint
- `||--o{` = One-to-Many (1:N)
- `||--||` = One-to-One (1:1)
- `}o--o{` = Many-to-Many (M:N)

---

## Full ERD (Mermaid)

```mermaid
erDiagram
    %% ============================================================
    %% CORE PLATFORM
    %% ============================================================
    auth_users ||--|| profiles : "extends"
    auth_users ||--o{ platform_admins : "can be"
    
    tenants ||--o{ profiles : "has"
    tenants ||--o{ user_roles : "has"
    tenants ||--o{ role_definitions : "defines"
    tenants ||--o{ device_tokens : "has"
    tenants ||--o{ notification_preferences : "has"
    tenants ||--o{ event_log : "logs"
    
    profiles ||--o{ user_roles : "assigned"
    profiles ||--o{ device_tokens : "owns"
    profiles ||--o{ notification_preferences : "configures"
    
    %% ============================================================
    %% PAPAN WARGA
    %% ============================================================
    tenants ||--o{ papan_warga_posts : "contains"
    tenants ||--o{ papan_warga_tags : "configures"
    profiles ||--o{ papan_warga_posts : "authors"
    papan_warga_posts ||--o{ papan_warga_comments : "has"
    papan_warga_posts ||--o{ papan_warga_likes : "receives"
    profiles ||--o{ papan_warga_comments : "authors"
    profiles ||--o{ papan_warga_likes : "gives"
    
    %% ============================================================
    %% PENGUMUMAN
    %% ============================================================
    tenants ||--o{ pengumuman_announcements : "contains"
    profiles ||--o{ pengumuman_announcements : "authors"
    pengumuman_announcements ||--o{ pengumuman_read_receipts : "tracked by"
    profiles ||--o{ pengumuman_read_receipts : "reads"
    
    %% ============================================================
    %% IURAN (DUES)
    %% ============================================================
    tenants ||--o{ iuran_categories : "defines"
    tenants ||--o{ iuran_payments : "records"
    tenants ||--o{ iuran_billing_periods : "schedules"
    tenants ||--o{ iuran_reminder_config : "configures"
    tenants ||--o{ iuran_expenditure_categories : "defines"
    tenants ||--o{ iuran_expenditures : "logs"
    
    iuran_categories ||--o{ iuran_payments : "paid against"
    iuran_categories ||--o{ iuran_billing_periods : "generates"
    iuran_categories ||--o{ iuran_reminder_config : "reminds via"
    profiles ||--o{ iuran_payments : "pays"
    profiles ||--o{ iuran_payments : "recorded by"
    iuran_expenditure_categories ||--o{ iuran_expenditures : "categorizes"
    profiles ||--o{ iuran_expenditures : "recorded by"
    
    %% ============================================================
    %% LAPORAN DARURAT
    %% ============================================================
    tenants ||--o{ laporan_darurat : "contains"
    profiles ||--o{ laporan_darurat : "reports"
    profiles ||--o{ laporan_darurat : "resolves"
    
    %% ============================================================
    %% MARKETPLACE
    %% ============================================================
    tenants ||--o{ marketplace_items : "contains"
    profiles ||--o{ marketplace_items : "sells"
    
    %% ============================================================
    %% NOTIFICATIONS
    %% ============================================================
    tenants ||--o{ notifications : "belongs to"
    profiles ||--o{ notifications : "receives"
    
    %% ============================================================
    %% ACCOUNT TRANSFER
    %% ============================================================
    tenants ||--o{ account_transfer_log : "audits"
    profiles ||--o{ account_transfer_log : "transferred"
    profiles ||--o{ account_transfer_log : "performed by"

    %% ============================================================
    %% ENTITIES
    %% ============================================================
    auth_users {
        uuid id PK
        text email
        text phone
        jsonb app_metadata
        timestamptz created_at
    }
    
    tenants {
        uuid id PK
        text name
        text community_type "cluster|apartment|kampung"
        text invite_code UQ
        jsonb branding
        jsonb terminology
        jsonb structural_hierarchy
        text_array active_module_ids
        jsonb settings
        timestamptz created_at
    }
    
    profiles {
        uuid id PK_FK "auth.users.id"
        uuid tenant_id FK
        text display_name
        text phone
        text username "nullable, UQ per tenant"
        text unit_label
        jsonb unit_data
        text avatar_url
        text status "pending|active|suspended"
    }
    
    user_roles {
        uuid id PK
        uuid user_id FK
        uuid tenant_id FK
        text role_name UQ "super_admin|admin|resident|custom"
    }
    
    role_definitions {
        uuid id PK
        uuid tenant_id FK
        text role_name UQ
        text display_name
        text_array permissions
        boolean is_system
    }
    
    module_catalog {
        text module_id PK
        text display_name
        text description
        text version
        text_array dependencies
    }
    
    device_tokens {
        uuid id PK
        uuid user_id FK
        uuid tenant_id FK
        text token UQ
        text platform "ios|android"
    }
    
    notification_preferences {
        uuid id PK
        uuid user_id FK
        uuid tenant_id FK
        text module_id UQ
        boolean enabled
    }
    
    event_log {
        uuid id PK
        uuid tenant_id FK
        text event_type
        text source_module
        jsonb payload
    }
    
    platform_admins {
        uuid id PK
        uuid user_id FK_UQ
    }
    
    papan_warga_posts {
        uuid id PK
        uuid tenant_id FK
        uuid author_id FK
        text content "nullable"
        text_array images "max 3"
        text tag
        int comment_count
        int like_count
        timestamptz created_at
    }
    
    papan_warga_comments {
        uuid id PK
        uuid tenant_id FK
        uuid post_id FK
        uuid author_id FK
        text content
        timestamptz created_at
    }
    
    papan_warga_tags {
        uuid id PK
        uuid tenant_id FK
        text name UQ
        text display_name
        int sort_order
        boolean is_active
    }
    
    papan_warga_likes {
        uuid id PK
        uuid tenant_id FK
        uuid post_id FK
        uuid user_id FK
        timestamptz created_at
    }
    
    pengumuman_announcements {
        uuid id PK
        uuid tenant_id FK
        uuid author_id FK
        text title
        text body
        jsonb attachments
        text priority "normal|important|urgent"
        boolean is_pinned
        int read_count
        int total_recipients
        timestamptz created_at
    }
    
    pengumuman_read_receipts {
        uuid id PK
        uuid tenant_id FK
        uuid announcement_id FK
        uuid user_id FK "UQ with announcement_id"
        timestamptz read_at
    }
    
    iuran_categories {
        uuid id PK
        uuid tenant_id FK
        text name
        text description
        bigint amount
        text frequency "monthly|quarterly|annual|one-time"
        jsonb unit_type_amounts
        boolean is_active
    }
    
    iuran_payments {
        uuid id PK
        uuid tenant_id FK
        uuid resident_id FK
        uuid category_id FK "UQ with resident_id, period_start"
        bigint amount
        date period_start
        date period_end
        date payment_date
        text proof_image_url
        uuid recorded_by FK
    }
    
    iuran_billing_periods {
        uuid id PK
        uuid tenant_id FK
        uuid category_id FK "UQ with period_start"
        date period_start
        date period_end
        date due_date
    }
    
    iuran_reminder_config {
        uuid id PK
        uuid tenant_id FK
        uuid category_id FK_UQ
        boolean auto_remind
        int remind_day_of_month "1-28"
    }
    
    iuran_expenditure_categories {
        uuid id PK
        uuid tenant_id FK
        text name UQ
        text description
        boolean is_active
    }
    
    iuran_expenditures {
        uuid id PK
        uuid tenant_id FK
        uuid category_id FK
        text description
        bigint amount
        date expenditure_date
        text proof_image_url
        uuid recorded_by FK
    }
    
    laporan_darurat {
        uuid id PK
        uuid tenant_id FK
        uuid reporter_id FK
        text category "kebakaran|pencurian|banjir|kecelakaan|mencurigakan|lainnya"
        text description
        text_array images
        text location_text
        text status "dilaporkan|diproses|selesai"
        uuid resolved_by FK
        timestamptz resolved_at
    }
    
    marketplace_items {
        uuid id PK
        uuid tenant_id FK
        uuid seller_id FK
        text title
        text description
        bigint price
        text_array images
        text category "elektronik|furniture|pakaian|mainan|dapur|otomotif|lainnya"
        text condition "baru|seperti_baru|bekas_bagus|bekas"
        text status "tersedia|dipesan|terjual"
        text whatsapp_number
    }
    
    notifications {
        uuid id PK
        uuid tenant_id FK
        uuid recipient_id FK
        text type "comment|announcement|report|iuran_reminder|like"
        text title
        text body
        jsonb data
        boolean is_read
        timestamptz created_at
    }
    
    account_transfer_log {
        uuid id PK
        uuid tenant_id FK
        uuid resident_id FK
        text old_phone_masked
        text new_phone_masked
        uuid performed_by FK
        timestamptz created_at
    }
```

---

## Grouped by Module

### 1. Core Platform (9 tables)

| Table | Purpose |
|-------|---------|
| `auth.users` | Supabase-managed authentication (email, phone, password hash) |
| `tenants` | Komunitas (cluster/apartment/kampung) |
| `profiles` | User profile (extends auth.users, links to tenant) |
| `user_roles` | Role assignments (many-to-many profile↔role) |
| `role_definitions` | Per-tenant role with permission list |
| `module_catalog` | Daftar feature modules yang tersedia di platform |
| `device_tokens` | FCM tokens untuk push notifications |
| `notification_preferences` | Per-user per-module notification toggle |
| `event_log` | Audit trail events antar module |
| `platform_admins` | Super admin platform (bukan tenant-scoped) |

### 2. Papan Warga — Community Board (4 tables)

| Table | Purpose |
|-------|---------|
| `papan_warga_posts` | Post warga dengan content/images/tag |
| `papan_warga_comments` | Comment thread per post |
| `papan_warga_tags` | Configurable tag per tenant |
| `papan_warga_likes` | Like/upvote per post per user |

### 3. Pengumuman — Official Announcements (2 tables)

| Table | Purpose |
|-------|---------|
| `pengumuman_announcements` | Pengumuman dari admin dengan priority |
| `pengumuman_read_receipts` | Tracking siapa sudah baca pengumuman |

### 4. Iuran — Dues Dashboard (6 tables)

| Table | Purpose |
|-------|---------|
| `iuran_categories` | Kategori iuran (keamanan, kebersihan, dll) |
| `iuran_payments` | Record pembayaran iuran per warga per periode |
| `iuran_billing_periods` | Periode tagihan dengan due date |
| `iuran_reminder_config` | Config auto-reminder per kategori |
| `iuran_expenditure_categories` | Kategori pengeluaran |
| `iuran_expenditures` | Record pengeluaran kas komunitas |

### 5. Additional Modules (3 tables)

| Table | Purpose |
|-------|---------|
| `laporan_darurat` | Emergency reports dari warga |
| `marketplace_items` | Marketplace komunitas (jual-beli) |
| `notifications` | In-app notification center |

### 6. Audit (1 table)

| Table | Purpose |
|-------|---------|
| `account_transfer_log` | Audit trail untuk account transfer (ganti nomor HP) |

---

## Multi-Tenancy Strategy

Setiap tabel (kecuali `module_catalog` dan `platform_admins`) memiliki kolom **`tenant_id`** sebagai foreign key ke `tenants.id`.

Row-Level Security (RLS) diaktifkan di semua tabel dengan helper function:

```sql
-- Extract tenant_id from JWT claims
CREATE OR REPLACE FUNCTION get_tenant_id() 
RETURNS UUID AS $$
  SELECT (auth.jwt() ->> 'tenant_id')::UUID;
$$ LANGUAGE sql STABLE;

-- Check if user has specific role
CREATE OR REPLACE FUNCTION has_role(required_role TEXT) 
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM user_roles
    WHERE user_id = auth.uid() 
      AND tenant_id = get_tenant_id()
      AND role_name = required_role
  );
$$ LANGUAGE sql STABLE;

-- Check if user is platform admin (bypass tenant scoping)
CREATE OR REPLACE FUNCTION is_platform_admin() 
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM platform_admins WHERE user_id = auth.uid()
  );
$$ LANGUAGE sql STABLE;
```

Tipikal RLS policy pattern:

```sql
CREATE POLICY "Users can view own tenant data"
  ON papan_warga_posts FOR SELECT
  USING (tenant_id = get_tenant_id());
```

---

## Key Design Decisions

1. **Shared schema multi-tenancy** — 1 database untuk semua tenant, isolation via `tenant_id` + RLS. Simpler operasional daripada schema-per-tenant.

2. **`profiles` extends `auth.users`** — 1:1 relationship, PK = FK ke `auth.users.id`. User bisa punya credentials tapi belum punya profile (onboarding state).

3. **Configurable everything** — roles, tags, terminology, branding semua per-tenant (stored in JSONB or dedicated tables).

4. **JSONB untuk flexibility** — digunakan untuk branding, terminology, structural_hierarchy, settings, attachments, unit_data, unit_type_amounts. Cocok untuk data yang struktur-nya bisa bervariasi per tenant.

5. **Soft deletes tidak digunakan** — instead, pakai `is_active` boolean flag untuk tags/categories yang perlu preserved history (e.g., tags yang dipakai post lama tidak boleh hilang).

6. **Denormalized counters** — `comment_count`, `like_count`, `read_count`, `total_recipients` disimpan di parent row untuk fast reads, di-update via application logic (atau trigger).

7. **Historical immutability** — `iuran_payments` tidak reference amount dari category current, tapi snapshot amount saat pembayaran. Perubahan kategori tidak affect historical records.

---

## Table Count Summary

| Module | Tables |
|--------|:-:|
| Core Platform | 10 (termasuk `auth.users`) |
| Papan Warga | 4 |
| Pengumuman | 2 |
| Iuran | 6 |
| Additional (Laporan, Marketplace, Notifications) | 3 |
| Audit | 1 |
| **Total** | **26** |

---

## File Location

ERD ini dihasilkan dari 9 migration files di `supabase/migrations/`:
- `20240101000001_core_platform.sql`
- `20240101000002_papan_warga.sql`
- `20240101000003_pengumuman.sql`
- `20240101000004_iuran.sql`
- `20240101000006_account_transfer.sql`
- `20240101000008_post_likes.sql`
- `20240101000012_laporan_darurat.sql`
- `20240101000013_marketplace.sql`
- `20240101000014_notifications.sql`
