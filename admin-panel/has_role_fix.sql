-- Fix: Allow platform admins to bypass RLS for any tenant they switch to.
-- Run this in Supabase Dashboard → SQL Editor.

-- Update has_role() to also return TRUE for platform admins.
CREATE OR REPLACE FUNCTION has_role(required_role TEXT)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    -- Direct role assignment via user_roles
    SELECT 1 FROM user_roles
    WHERE user_id = auth.uid()
      AND tenant_id = get_tenant_id()
      AND role_name = required_role
  ) OR EXISTS (
    -- Platform admins implicitly have ALL roles in any tenant
    SELECT 1 FROM platform_admins WHERE user_id = auth.uid()
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER;
