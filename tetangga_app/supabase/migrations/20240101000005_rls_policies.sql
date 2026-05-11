-- ============================================================
-- RLS POLICIES AND HELPER FUNCTIONS
-- Migration: 20240101000005_rls_policies.sql
-- ============================================================

-- ============================================================
-- HELPER FUNCTIONS
-- ============================================================

-- Helper function: get current user's tenant_id from JWT
CREATE OR REPLACE FUNCTION get_tenant_id()
RETURNS UUID AS $$
  SELECT (auth.jwt() -> 'app_metadata' ->> 'tenant_id')::UUID;
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- Helper function: check if current user has a role
CREATE OR REPLACE FUNCTION has_role(required_role TEXT)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM user_roles
    WHERE user_id = auth.uid()
      AND tenant_id = get_tenant_id()
      AND role_name = required_role
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- Helper function: check if current user is a platform admin
CREATE OR REPLACE FUNCTION is_platform_admin()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM platform_admins
    WHERE user_id = auth.uid()
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- ============================================================
-- ENABLE RLS ON ALL TABLES
-- ============================================================

ALTER TABLE tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE role_definitions ENABLE ROW LEVEL SECURITY;
ALTER TABLE device_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE event_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE platform_admins ENABLE ROW LEVEL SECURITY;
ALTER TABLE papan_warga_posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE papan_warga_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE papan_warga_tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE pengumuman_announcements ENABLE ROW LEVEL SECURITY;
ALTER TABLE pengumuman_read_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE iuran_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE iuran_payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE iuran_billing_periods ENABLE ROW LEVEL SECURITY;
ALTER TABLE iuran_reminder_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE iuran_expenditure_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE iuran_expenditures ENABLE ROW LEVEL SECURITY;
-- ============================================================
-- TENANT POLICIES (platform admin access)
-- ============================================================

CREATE POLICY "Platform admins can view all tenants"
  ON tenants FOR SELECT
  USING (is_platform_admin());

CREATE POLICY "Platform admins can create tenants"
  ON tenants FOR INSERT
  WITH CHECK (is_platform_admin());

CREATE POLICY "Platform admins can update tenants"
  ON tenants FOR UPDATE
  USING (is_platform_admin());

CREATE POLICY "Users can view their own tenant"
  ON tenants FOR SELECT
  USING (id = get_tenant_id());

-- ============================================================
-- PROFILE POLICIES
-- ============================================================

CREATE POLICY "Users can view profiles in their tenant"
  ON profiles FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Users can update their own profile"
  ON profiles FOR UPDATE
  USING (id = auth.uid())
  WITH CHECK (tenant_id = get_tenant_id());

CREATE POLICY "Users can insert their own profile"
  ON profiles FOR INSERT
  WITH CHECK (id = auth.uid() AND tenant_id = get_tenant_id());

-- ============================================================
-- USER ROLES POLICIES
-- ============================================================

CREATE POLICY "Users can view roles in their tenant"
  ON user_roles FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Admins can manage roles"
  ON user_roles FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "Admins can delete roles"
  ON user_roles FOR DELETE
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- ============================================================
-- ROLE DEFINITIONS POLICIES
-- ============================================================

CREATE POLICY "Users can view role definitions in their tenant"
  ON role_definitions FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Super admins can manage role definitions"
  ON role_definitions FOR ALL
  USING (
    tenant_id = get_tenant_id()
    AND has_role('super_admin')
  );

-- ============================================================
-- DEVICE TOKENS POLICIES
-- ============================================================

CREATE POLICY "Users can manage their own device tokens"
  ON device_tokens FOR ALL
  USING (user_id = auth.uid() AND tenant_id = get_tenant_id());

-- ============================================================
-- NOTIFICATION PREFERENCES POLICIES
-- ============================================================

CREATE POLICY "Users can manage their own notification preferences"
  ON notification_preferences FOR ALL
  USING (user_id = auth.uid() AND tenant_id = get_tenant_id());

-- ============================================================
-- EVENT LOG POLICIES
-- ============================================================

CREATE POLICY "Admins can view event log in their tenant"
  ON event_log FOR SELECT
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "System can insert event log entries"
  ON event_log FOR INSERT
  WITH CHECK (tenant_id = get_tenant_id());

-- ============================================================
-- PLATFORM ADMINS POLICIES
-- ============================================================

CREATE POLICY "Platform admins can view platform admin list"
  ON platform_admins FOR SELECT
  USING (is_platform_admin());

-- ============================================================
-- PAPAN WARGA POSTS POLICIES
-- ============================================================

CREATE POLICY "Users can view posts in their tenant"
  ON papan_warga_posts FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Active users can create posts"
  ON papan_warga_posts FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND author_id = auth.uid()
  );

CREATE POLICY "Authors can update their own posts"
  ON papan_warga_posts FOR UPDATE
  USING (
    tenant_id = get_tenant_id()
    AND author_id = auth.uid()
  );

CREATE POLICY "Authors and admins can delete posts"
  ON papan_warga_posts FOR DELETE
  USING (
    tenant_id = get_tenant_id()
    AND (author_id = auth.uid() OR has_role('admin') OR has_role('super_admin'))
  );

-- ============================================================
-- PAPAN WARGA COMMENTS POLICIES
-- ============================================================

CREATE POLICY "Users can view comments in their tenant"
  ON papan_warga_comments FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Active users can create comments"
  ON papan_warga_comments FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND author_id = auth.uid()
  );

CREATE POLICY "Authors and admins can delete comments"
  ON papan_warga_comments FOR DELETE
  USING (
    tenant_id = get_tenant_id()
    AND (author_id = auth.uid() OR has_role('admin') OR has_role('super_admin'))
  );

-- ============================================================
-- PAPAN WARGA TAGS POLICIES
-- ============================================================

CREATE POLICY "All residents can view tags in their tenant"
  ON papan_warga_tags FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Admins can manage tags"
  ON papan_warga_tags FOR ALL
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- ============================================================
-- PENGUMUMAN ANNOUNCEMENTS POLICIES
-- ============================================================

CREATE POLICY "Users can view announcements in their tenant"
  ON pengumuman_announcements FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Admins can create announcements"
  ON pengumuman_announcements FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "Admins can update announcements"
  ON pengumuman_announcements FOR UPDATE
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "Admins can delete announcements"
  ON pengumuman_announcements FOR DELETE
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- ============================================================
-- PENGUMUMAN READ RECEIPTS POLICIES
-- ============================================================

CREATE POLICY "Users can view read receipts in their tenant"
  ON pengumuman_read_receipts FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Users can mark announcements as read"
  ON pengumuman_read_receipts FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND user_id = auth.uid()
  );

-- ============================================================
-- IURAN CATEGORIES POLICIES
-- ============================================================

CREATE POLICY "Users can view iuran categories in their tenant"
  ON iuran_categories FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Admins can manage iuran categories"
  ON iuran_categories FOR ALL
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- ============================================================
-- IURAN PAYMENTS POLICIES
-- ============================================================

CREATE POLICY "Residents view own payments"
  ON iuran_payments FOR SELECT
  USING (
    tenant_id = get_tenant_id()
    AND (resident_id = auth.uid() OR has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "Admins can record payments"
  ON iuran_payments FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "Admins can update payments"
  ON iuran_payments FOR UPDATE
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- ============================================================
-- IURAN BILLING PERIODS POLICIES
-- ============================================================

CREATE POLICY "Users can view billing periods in their tenant"
  ON iuran_billing_periods FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Admins can manage billing periods"
  ON iuran_billing_periods FOR ALL
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- ============================================================
-- IURAN REMINDER CONFIG POLICIES
-- ============================================================

CREATE POLICY "Admins can view reminder config"
  ON iuran_reminder_config FOR SELECT
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

CREATE POLICY "Admins can manage reminder config"
  ON iuran_reminder_config FOR ALL
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- ============================================================
-- IURAN EXPENDITURE CATEGORIES POLICIES
-- ============================================================

CREATE POLICY "All residents can view expenditure categories"
  ON iuran_expenditure_categories FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Admins can manage expenditure categories"
  ON iuran_expenditure_categories FOR ALL
  USING (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- ============================================================
-- IURAN EXPENDITURES POLICIES
-- ============================================================

CREATE POLICY "All residents can view expenditures in their tenant"
  ON iuran_expenditures FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Admins can create expenditures"
  ON iuran_expenditures FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );

-- Note: account_transfer_log RLS policies are in 20240101000006_account_transfer.sql
