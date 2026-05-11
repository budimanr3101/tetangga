-- ============================================================
-- FIX: get_tenant_id() fallback to profile lookup
-- Migration: 20240101000011_fix_get_tenant_id_fallback.sql
--
-- The original get_tenant_id() only reads from JWT app_metadata.
-- Users who haven't had their JWT claims updated (e.g., registered
-- before the set-claims edge function was deployed) would get NULL,
-- causing all RLS policies to block access.
--
-- This version falls back to looking up tenant_id from the profiles
-- table when JWT claims are not set.
-- ============================================================

CREATE OR REPLACE FUNCTION get_tenant_id() RETURNS UUID AS $$
DECLARE
  v_tenant_id UUID;
BEGIN
  -- Try JWT claims first (fast path)
  v_tenant_id := (auth.jwt() -> 'app_metadata' ->> 'tenant_id')::UUID;
  
  -- Fallback: look up from profiles table
  IF v_tenant_id IS NULL THEN
    SELECT tenant_id INTO v_tenant_id
    FROM profiles
    WHERE id = auth.uid()
    LIMIT 1;
  END IF;
  
  RETURN v_tenant_id;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- Also add self-access policies for bootstrap (before JWT claims are set)
-- These allow the auth flow to work even without tenant_id in JWT.

-- Users can always read their own profile
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'profiles' AND policyname = 'Users can view own profile'
  ) THEN
    CREATE POLICY "Users can view own profile" ON profiles FOR SELECT USING (id = auth.uid());
  END IF;
END $$;

-- Users can always read their own roles
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'user_roles' AND policyname = 'Users can view own roles'
  ) THEN
    CREATE POLICY "Users can view own roles" ON user_roles FOR SELECT USING (user_id = auth.uid());
  END IF;
END $$;

-- Users can view role definitions for their tenant (via profile lookup)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'role_definitions' AND policyname = 'Users can view role definitions for own tenant'
  ) THEN
    CREATE POLICY "Users can view role definitions for own tenant" ON role_definitions 
    FOR SELECT USING (tenant_id IN (SELECT tenant_id FROM profiles WHERE id = auth.uid()));
  END IF;
END $$;

-- Users can view their tenant (via profile lookup)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'tenants' AND policyname = 'Users can view tenant via profile'
  ) THEN
    CREATE POLICY "Users can view tenant via profile" ON tenants 
    FOR SELECT USING (id IN (SELECT tenant_id FROM profiles WHERE id = auth.uid()));
  END IF;
END $$;
