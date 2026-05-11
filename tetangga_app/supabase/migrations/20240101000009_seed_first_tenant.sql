-- ============================================================
-- SEED FIRST TENANT: Cluster Harmoni
-- Migration: 20240101000009_seed_first_tenant.sql
--
-- Creates the first community tenant with:
-- - Tenant record with invite code HARMONI1
-- - Default role definitions (super_admin, admin, resident)
-- - Default tags for papan_warga
-- - Default expenditure categories
-- ============================================================

-- 1. Insert tenant
INSERT INTO tenants (id, name, community_type, invite_code, branding, terminology, structural_hierarchy, active_module_ids, settings)
VALUES (
  'a0000000-0000-0000-0000-000000000001',
  'Cluster Harmoni',
  'cluster',
  'HARMONI1',
  '{"primary_color": "#0D9488", "secondary_color": "#F59E0B"}',
  '{"unit": "Rumah", "block": "Blok", "zone": "Cluster"}',
  '["blok", "nomor"]',
  ARRAY['papan_warga', 'pengumuman', 'iuran'],
  '{"require_admin_approval": false}'
);

-- 2. Seed role definitions
INSERT INTO role_definitions (tenant_id, role_name, display_name, permissions, is_system) VALUES
  ('a0000000-0000-0000-0000-000000000001', 'super_admin', 'Super Admin',
   ARRAY['manage_tenant', 'manage_roles', 'manage_residents', 'manage_modules', 'create_announcement', 'manage_announcement', 'manage_iuran', 'manage_expenditure', 'moderate_posts', 'view_reports'],
   true),
  ('a0000000-0000-0000-0000-000000000001', 'admin', 'Admin',
   ARRAY['manage_residents', 'create_announcement', 'manage_announcement', 'manage_iuran', 'manage_expenditure', 'moderate_posts', 'view_reports'],
   true),
  ('a0000000-0000-0000-0000-000000000001', 'resident', 'Warga',
   ARRAY['create_post', 'create_comment', 'view_announcements', 'view_iuran'],
   true);

-- 3. Seed default tags for papan_warga
INSERT INTO papan_warga_tags (tenant_id, name, display_name, sort_order, is_active) VALUES
  ('a0000000-0000-0000-0000-000000000001', 'info', 'Info', 0, true),
  ('a0000000-0000-0000-0000-000000000001', 'jual-beli', 'Jual Beli', 1, true),
  ('a0000000-0000-0000-0000-000000000001', 'kehilangan', 'Kehilangan', 2, true),
  ('a0000000-0000-0000-0000-000000000001', 'diskusi', 'Diskusi', 3, true),
  ('a0000000-0000-0000-0000-000000000001', 'keamanan', 'Keamanan', 4, true);

-- 4. Seed default expenditure categories
INSERT INTO iuran_expenditure_categories (tenant_id, name, description, is_active) VALUES
  ('a0000000-0000-0000-0000-000000000001', 'Keamanan', 'Biaya satpam dan keamanan', true),
  ('a0000000-0000-0000-0000-000000000001', 'Kebersihan', 'Biaya petugas kebersihan', true),
  ('a0000000-0000-0000-0000-000000000001', 'Perbaikan', 'Biaya perbaikan fasilitas', true),
  ('a0000000-0000-0000-0000-000000000001', 'Lain-lain', 'Pengeluaran lainnya', true);
