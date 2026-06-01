-- ============================================================
-- FIX: Platform admins cannot seed role_definitions / tags for new tenants
-- Migration: 20240604000003_fix_tenant_seed_platform_admin_write.sql
--
-- Symptom: New tenants created via the admin panel ended up with 0
-- role_definitions and 0 papan_warga_tags. The tenant row itself was
-- created (covered by "Platform admins can create tenants"), but the
-- follow-up seed inserts into role_definitions and papan_warga_tags were
-- silently rejected by RLS.
--
-- Root cause (same family as issue #31): seeding runs from the client with
-- the platform admin's session. The existing write policies require
-- `tenant_id = get_tenant_id() AND has_role('super_admin')`, but the
-- platform admin's JWT tenant_id is their HOME tenant, not the just-created
-- one — so the insert fails. The client also didn't check the insert error,
-- so it failed silently.
--
-- Fix: add platform-admin INSERT bypass for role_definitions and
-- papan_warga_tags. Part of the escape-hatch set tracked in issue #31;
-- to be cleaned up once switch-tenant re-issues the JWT (Option A).
-- ============================================================

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'role_definitions'
      AND policyname = 'Platform admins can insert role definitions'
  ) THEN
    CREATE POLICY "Platform admins can insert role definitions"
      ON role_definitions FOR INSERT
      WITH CHECK (is_platform_admin());
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'papan_warga_tags'
      AND policyname = 'Platform admins can insert tags'
  ) THEN
    CREATE POLICY "Platform admins can insert tags"
      ON papan_warga_tags FOR INSERT
      WITH CHECK (is_platform_admin());
  END IF;
END $$;
