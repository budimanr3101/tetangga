-- ============================================================
-- FIX: Platform admins cannot read role_definitions of observed tenants
-- Migration: 20240604000001_fix_role_definitions_platform_admin_rls.sql
--
-- Root cause: same class as the billing_periods RLS bug. When a platform
-- admin switches to observe another tenant (via localStorage), their JWT
-- tenant_id stays at their HOME tenant. The role_definitions SELECT policy
-- only allows:
--   - tenant_id = get_tenant_id()                (JWT home tenant)
--   - tenant_id IN (profiles of auth.uid())      (home tenant again)
-- Neither matches the observed tenant, so the admin panel's "Ubah Role"
-- dialog sees zero role definitions and shows "Belum ada definisi role".
--
-- Note: `user_roles` already has a platform-admin bypass (migration
-- 20240601000001) which is why the role badge loads but the role list does
-- not. This migration brings role_definitions in line.
--
-- Fix: add a SELECT policy that lets platform admins read role definitions
-- across all tenants.
-- ============================================================

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'role_definitions'
      AND policyname = 'Platform admins can view all role definitions'
  ) THEN
    CREATE POLICY "Platform admins can view all role definitions"
      ON role_definitions FOR SELECT
      USING (is_platform_admin());
  END IF;
END $$;
