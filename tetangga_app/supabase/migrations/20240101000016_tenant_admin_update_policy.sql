-- ============================================================
-- Allow tenant admins to update their own tenant
-- Migration: 20240101000016_tenant_admin_update_policy.sql
-- ============================================================

-- Tenant admins (admin/super_admin) should be able to update their own tenant's
-- name, branding, terminology, settings, and active_module_ids.
CREATE POLICY "Tenant admins can update their own tenant"
  ON tenants FOR UPDATE
  USING (
    id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );
