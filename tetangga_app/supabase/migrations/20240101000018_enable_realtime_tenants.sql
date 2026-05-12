-- ============================================================
-- Enable Supabase Realtime on tenants table
-- Migration: 20240101000018_enable_realtime_tenants.sql
-- ============================================================

-- This allows the mobile app to receive real-time updates when
-- tenant config is changed from the admin panel.
ALTER PUBLICATION supabase_realtime ADD TABLE tenants;
