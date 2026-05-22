-- ============================================================
-- FIX: Platform admin RLS bypass for multi-tenant access
-- Migration: 20240601000001_fix_platform_admin_rls.sql
--
-- Problem: Platform admins who switch tenants via admin panel
-- can't see data because RLS get_tenant_id() returns their
-- profile's tenant, not the switched tenant.
--
-- Solution: Add RLS policies that allow platform_admins 
-- (users in platform_admins table) to access ALL tenants.
-- Also allow super_admins with roles in multiple tenants
-- to access those tenants.
-- ============================================================

-- 1. Add platform admin bypass policies for profiles
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'profiles' AND policyname = 'Platform admins can view all profiles'
  ) THEN
    CREATE POLICY "Platform admins can view all profiles" ON profiles 
    FOR SELECT USING (is_platform_admin());
  END IF;
END $$;

-- 2. Add platform admin bypass for user_roles
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'user_roles' AND policyname = 'Platform admins can view all roles'
  ) THEN
    CREATE POLICY "Platform admins can view all roles" ON user_roles 
    FOR SELECT USING (is_platform_admin());
  END IF;
END $$;

-- 3. Add platform admin bypass for papan_warga_posts
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'papan_warga_posts' AND policyname = 'Platform admins can view all posts'
  ) THEN
    CREATE POLICY "Platform admins can view all posts" ON papan_warga_posts 
    FOR SELECT USING (is_platform_admin());
  END IF;
END $$;

-- 4. Add platform admin bypass for papan_warga_comments
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'papan_warga_comments' AND policyname = 'Platform admins can view all comments'
  ) THEN
    CREATE POLICY "Platform admins can view all comments" ON papan_warga_comments 
    FOR SELECT USING (is_platform_admin());
  END IF;
END $$;

-- 5. Add platform admin bypass for pre_registered_residents
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'pre_registered_residents' AND policyname = 'Platform admins can view all pre_registered'
  ) THEN
    CREATE POLICY "Platform admins can view all pre_registered" ON pre_registered_residents 
    FOR SELECT USING (is_platform_admin());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'pre_registered_residents' AND policyname = 'Platform admins can manage all pre_registered'
  ) THEN
    CREATE POLICY "Platform admins can manage all pre_registered" ON pre_registered_residents 
    FOR ALL USING (is_platform_admin());
  END IF;
END $$;

-- 6. Add platform admin bypass for pengumuman
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'pengumuman_announcements' AND policyname = 'Platform admins can view all announcements'
  ) THEN
    CREATE POLICY "Platform admins can view all announcements" ON pengumuman_announcements 
    FOR SELECT USING (is_platform_admin());
  END IF;
END $$;

-- 7. Add platform admin bypass for iuran
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'iuran_payments' AND policyname = 'Platform admins can view all payments'
  ) THEN
    CREATE POLICY "Platform admins can view all payments" ON iuran_payments 
    FOR SELECT USING (is_platform_admin());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'iuran_categories' AND policyname = 'Platform admins can view all iuran categories'
  ) THEN
    CREATE POLICY "Platform admins can view all iuran categories" ON iuran_categories 
    FOR SELECT USING (is_platform_admin());
  END IF;
END $$;

-- 8. Also allow super_admins to see profiles in tenants where they have a role
-- This handles the case where an admin has roles in multiple tenants
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'profiles' AND policyname = 'Admins can view profiles in assigned tenants'
  ) THEN
    CREATE POLICY "Admins can view profiles in assigned tenants" ON profiles 
    FOR SELECT USING (
      tenant_id IN (
        SELECT ur.tenant_id FROM user_roles ur 
        WHERE ur.user_id = auth.uid() 
        AND ur.role_name IN ('admin', 'super_admin')
      )
    );
  END IF;
END $$;

-- Same for user_roles
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'user_roles' AND policyname = 'Admins can view roles in assigned tenants'
  ) THEN
    CREATE POLICY "Admins can view roles in assigned tenants" ON user_roles 
    FOR SELECT USING (
      tenant_id IN (
        SELECT ur.tenant_id FROM user_roles ur 
        WHERE ur.user_id = auth.uid() 
        AND ur.role_name IN ('admin', 'super_admin')
      )
    );
  END IF;
END $$;

-- Same for posts
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'papan_warga_posts' AND policyname = 'Admins can view posts in assigned tenants'
  ) THEN
    CREATE POLICY "Admins can view posts in assigned tenants" ON papan_warga_posts 
    FOR SELECT USING (
      tenant_id IN (
        SELECT ur.tenant_id FROM user_roles ur 
        WHERE ur.user_id = auth.uid() 
        AND ur.role_name IN ('admin', 'super_admin')
      )
    );
  END IF;
END $$;

-- Same for pre_registered_residents
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'pre_registered_residents' AND policyname = 'Admins can view pre_registered in assigned tenants'
  ) THEN
    CREATE POLICY "Admins can view pre_registered in assigned tenants" ON pre_registered_residents 
    FOR SELECT USING (
      tenant_id IN (
        SELECT ur.tenant_id FROM user_roles ur 
        WHERE ur.user_id = auth.uid() 
        AND ur.role_name IN ('admin', 'super_admin')
      )
    );
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE tablename = 'pre_registered_residents' AND policyname = 'Admins can manage pre_registered in assigned tenants'
  ) THEN
    CREATE POLICY "Admins can manage pre_registered in assigned tenants" ON pre_registered_residents 
    FOR ALL USING (
      tenant_id IN (
        SELECT ur.tenant_id FROM user_roles ur 
        WHERE ur.user_id = auth.uid() 
        AND ur.role_name IN ('admin', 'super_admin')
      )
    );
  END IF;
END $$;
