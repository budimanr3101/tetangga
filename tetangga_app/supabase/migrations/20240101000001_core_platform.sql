-- ============================================================
-- CORE PLATFORM TABLES
-- Migration: 20240101000001_core_platform.sql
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

-- Platform admins (not tenant-scoped)
CREATE TABLE platform_admins (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(user_id)
);
