-- ============================================================
-- FIX: Platform admins cannot write user_roles of observed tenants
-- Migration: 20240604000002_fix_user_roles_platform_admin_write.sql
--
-- The admin panel "Ubah Role" feature calls assignRole/removeRole, which
-- run as the logged-in user (anon key + cookie, NOT service role). The
-- existing INSERT/DELETE policies on user_roles require:
--   tenant_id = get_tenant_id() AND (has_role('admin') OR has_role('super_admin'))
-- When a platform admin observes another tenant via switch-tenant, their
-- JWT tenant_id is still their HOME tenant, so these writes are rejected.
--
-- Fix: add INSERT and DELETE policies that allow platform admins to manage
-- roles in any tenant. Reads already work via the existing platform-admin
-- SELECT policy (migration 20240601000001).
--
-- KNOWN DEBT: this is the Nth table needing an `is_platform_admin()`
-- escape hatch because switch-tenant doesn't re-issue the JWT. The proper
-- fix (re-issue JWT with observed tenant_id on switch) is tracked for
-- Phase 3 in docs/code-review-response.md. Until then, each privileged
-- table needs this bypass.
-- ============================================================

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'user_roles'
      AND policyname = 'Platform admins can insert roles'
  ) THEN
    CREATE POLICY "Platform admins can insert roles"
      ON user_roles FOR INSERT
      WITH CHECK (is_platform_admin());
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'user_roles'
      AND policyname = 'Platform admins can delete roles'
  ) THEN
    CREATE POLICY "Platform admins can delete roles"
      ON user_roles FOR DELETE
      USING (is_platform_admin());
  END IF;
END $$;
