-- ============================================================
-- ONBOARDING V2: Admin-First Registration
-- Migration: 20240101000022_onboarding_v2.sql
-- ============================================================

-- Add has_claimed field to profiles
-- false = admin sudah input, warga belum set password
-- true = warga sudah set password dan bisa login
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS has_claimed BOOLEAN NOT NULL DEFAULT true;

-- For existing profiles (already have auth users), set has_claimed = true
-- New profiles created by admin will have has_claimed = false

-- Add unique constraint on phone per tenant (for login by phone)
CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_phone_tenant 
  ON profiles(tenant_id, phone);

-- RLS policy: allow admin to insert profiles without auth user reference
-- (profiles.id will be a generated UUID, not linked to auth.users yet)
-- We need to allow profiles.id to NOT reference auth.users for pre-registered users
-- Solution: make the FK deferrable or use a separate pre_registered_profiles approach
-- Actually, since profiles.id REFERENCES auth.users(id), we can't insert without auth user.
-- Instead, we'll use a separate approach: store pre-registered data and create auth user on claim.

-- Create pre_registered_residents table for admin-first flow
CREATE TABLE IF NOT EXISTS pre_registered_residents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  display_name TEXT NOT NULL,
  phone TEXT NOT NULL,
  unit_label TEXT NOT NULL,
  unit_data JSONB NOT NULL DEFAULT '{}',
  role_name TEXT NOT NULL DEFAULT 'resident',
  has_claimed BOOLEAN NOT NULL DEFAULT false,
  claimed_by UUID REFERENCES auth.users(id), -- linked after claim
  created_by UUID NOT NULL, -- admin who registered this resident
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Unique phone per tenant in pre_registered_residents
CREATE UNIQUE INDEX IF NOT EXISTS idx_pre_registered_phone_tenant 
  ON pre_registered_residents(tenant_id, phone) WHERE has_claimed = false;

-- RLS policies for pre_registered_residents
ALTER TABLE pre_registered_residents ENABLE ROW LEVEL SECURITY;

-- Admins can manage pre-registered residents in their tenant
CREATE POLICY "Admins can view pre_registered_residents"
  ON pre_registered_residents FOR SELECT
  USING (
    tenant_id IN (
      SELECT tenant_id FROM user_roles 
      WHERE user_id = auth.uid() 
      AND role_name IN ('admin', 'super_admin')
    )
  );

CREATE POLICY "Admins can insert pre_registered_residents"
  ON pre_registered_residents FOR INSERT
  WITH CHECK (
    tenant_id IN (
      SELECT tenant_id FROM user_roles 
      WHERE user_id = auth.uid() 
      AND role_name IN ('admin', 'super_admin')
    )
  );

CREATE POLICY "Admins can update pre_registered_residents"
  ON pre_registered_residents FOR UPDATE
  USING (
    tenant_id IN (
      SELECT tenant_id FROM user_roles 
      WHERE user_id = auth.uid() 
      AND role_name IN ('admin', 'super_admin')
    )
  );

CREATE POLICY "Admins can delete pre_registered_residents"
  ON pre_registered_residents FOR DELETE
  USING (
    tenant_id IN (
      SELECT tenant_id FROM user_roles 
      WHERE user_id = auth.uid() 
      AND role_name IN ('admin', 'super_admin')
    )
  );

-- Service role / edge functions can also access (for claim flow)
CREATE POLICY "Service role full access pre_registered_residents"
  ON pre_registered_residents FOR ALL
  USING (auth.role() = 'service_role');
