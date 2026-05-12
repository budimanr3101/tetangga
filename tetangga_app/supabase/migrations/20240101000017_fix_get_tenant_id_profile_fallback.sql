-- ============================================================
-- Fix get_tenant_id() to fallback to profile lookup
-- Migration: 20240101000017_fix_get_tenant_id_profile_fallback.sql
-- ============================================================

-- The original get_tenant_id() only reads from JWT app_metadata.
-- If the JWT doesn't have tenant_id set (e.g., before set-claims runs),
-- this causes all RLS policies to fail silently.
--
-- This version falls back to looking up the user's profile.

CREATE OR REPLACE FUNCTION get_tenant_id()
RETURNS UUID AS $$
DECLARE
  jwt_tenant_id UUID;
  profile_tenant_id UUID;
BEGIN
  -- Try JWT first (fast path)
  jwt_tenant_id := (auth.jwt() -> 'app_metadata' ->> 'tenant_id')::UUID;
  IF jwt_tenant_id IS NOT NULL THEN
    RETURN jwt_tenant_id;
  END IF;

  -- Fallback: lookup from profiles table
  SELECT tenant_id INTO profile_tenant_id
  FROM profiles
  WHERE id = auth.uid()
  LIMIT 1;

  RETURN profile_tenant_id;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;
