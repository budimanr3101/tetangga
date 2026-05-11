-- ============================================================
-- SEED SAMPLE DATA for Cluster Harmoni
-- Migration: 20240101000010_seed_sample_data.sql
--
-- Creates sample posts and announcements so the timeline
-- has content to display immediately after login.
--
-- NOTE: These use a placeholder author_id that references
-- the first profile in the tenant. The trigger below
-- auto-creates a profile for new auth users.
-- ============================================================

-- Helper function: auto-create profile when a new user signs up
-- This ensures every auth user gets a profile in the default tenant.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
  v_tenant_id UUID := 'a0000000-0000-0000-0000-000000000001';
  v_display_name TEXT;
  v_phone TEXT;
BEGIN
  -- Extract metadata
  v_display_name := COALESCE(
    NEW.raw_user_meta_data->>'username',
    NEW.raw_user_meta_data->>'full_name',
    split_part(NEW.email, '@', 1)
  );
  v_phone := COALESCE(NEW.raw_user_meta_data->>'phone', '');

  -- Create profile in default tenant
  INSERT INTO public.profiles (id, tenant_id, display_name, phone, unit_label, unit_data, status)
  VALUES (
    NEW.id,
    v_tenant_id,
    v_display_name,
    v_phone,
    'Blok A No. 1',
    '{"blok": "A", "nomor": "1"}',
    'active'
  )
  ON CONFLICT (id) DO NOTHING;

  -- Assign resident role
  INSERT INTO public.user_roles (user_id, tenant_id, role_name)
  VALUES (NEW.id, v_tenant_id, 'resident')
  ON CONFLICT (user_id, tenant_id, role_name) DO NOTHING;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger on auth.users insert
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Also create profiles for any existing auth users that don't have one
INSERT INTO public.profiles (id, tenant_id, display_name, phone, unit_label, unit_data, status)
SELECT
  u.id,
  'a0000000-0000-0000-0000-000000000001',
  COALESCE(u.raw_user_meta_data->>'username', split_part(u.email, '@', 1)),
  COALESCE(u.raw_user_meta_data->>'phone', ''),
  'Blok A No. 1',
  '{"blok": "A", "nomor": "1"}',
  'active'
FROM auth.users u
WHERE NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = u.id);

-- Assign resident role to existing users without roles
INSERT INTO public.user_roles (user_id, tenant_id, role_name)
SELECT
  p.id,
  p.tenant_id,
  'resident'
FROM public.profiles p
WHERE NOT EXISTS (
  SELECT 1 FROM public.user_roles ur
  WHERE ur.user_id = p.id AND ur.tenant_id = p.tenant_id
);
