-- ============================================================
-- FIX: Allow platform admins (any tenant) and tenant admins
--      to manage billing periods
-- Migration: 20240602000001_fix_billing_periods_rls.sql
--
-- Root cause: When a platform admin switches tenants via the admin panel,
-- the active tenant is stored in localStorage only — the JWT's
-- app_metadata.tenant_id stays at their ORIGINAL profile tenant.
-- `get_tenant_id()` reads the JWT, so it returns the original tenant,
-- which mismatches the payload `tenant_id` for the observed tenant.
--
-- The original policy:
--   USING (tenant_id = get_tenant_id() AND (has_role(...)))
-- always fails for platform admins observing another tenant because
-- `tenant_id = get_tenant_id()` is FALSE.
--
-- Fix: split into two alternatives via top-level OR — platform admin
-- bypasses the tenant scope check entirely (they're allowed to manage
-- any tenant), while tenant admins still need the scoped check.
-- ============================================================

DROP POLICY IF EXISTS "Admins can manage billing periods" ON iuran_billing_periods;

CREATE POLICY "Admins can manage billing periods"
  ON iuran_billing_periods FOR ALL
  USING (
    is_platform_admin()
    OR (
      tenant_id = get_tenant_id()
      AND (has_role('admin') OR has_role('super_admin'))
    )
  )
  WITH CHECK (
    is_platform_admin()
    OR (
      tenant_id = get_tenant_id()
      AND (has_role('admin') OR has_role('super_admin'))
    )
  );
