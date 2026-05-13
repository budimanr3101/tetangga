-- ============================================================
-- Fix notifications INSERT policy
-- Migration: 20240101000019_fix_notifications_insert_policy.sql
-- ============================================================

-- The old policy was too restrictive — it only allowed insert if
-- tenant_id matched get_tenant_id(), but get_tenant_id() could return
-- NULL if JWT claims weren't set yet.
--
-- New policy: any authenticated user can insert notifications for
-- users in their own tenant.

DROP POLICY IF EXISTS "System can insert notifications" ON notifications;

CREATE POLICY "Authenticated users can insert notifications in their tenant"
  ON notifications FOR INSERT
  WITH CHECK (
    auth.uid() IS NOT NULL
    AND tenant_id = get_tenant_id()
  );
