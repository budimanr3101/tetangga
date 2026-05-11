-- ============================================================
-- LAPORAN DARURAT (Emergency Reports)
-- Migration: 20240101000012_laporan_darurat.sql
-- ============================================================

CREATE TABLE laporan_darurat (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  reporter_id UUID NOT NULL REFERENCES profiles(id),
  category TEXT NOT NULL CHECK (category IN ('kebakaran', 'pencurian', 'banjir', 'kecelakaan', 'mencurigakan', 'lainnya')),
  description TEXT NOT NULL,
  images TEXT[] NOT NULL DEFAULT '{}',
  location_text TEXT, -- e.g., "Depan rumah Blok A No. 5"
  status TEXT NOT NULL DEFAULT 'dilaporkan' CHECK (status IN ('dilaporkan', 'diproses', 'selesai')),
  resolved_by UUID REFERENCES profiles(id),
  resolved_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_laporan_tenant_status ON laporan_darurat(tenant_id, status, created_at DESC);

ALTER TABLE laporan_darurat ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view reports in their tenant"
  ON laporan_darurat FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Users can create reports"
  ON laporan_darurat FOR INSERT
  WITH CHECK (tenant_id = get_tenant_id() AND reporter_id = auth.uid());

CREATE POLICY "Admins can update reports"
  ON laporan_darurat FOR UPDATE
  USING (tenant_id = get_tenant_id() AND (has_role('admin') OR has_role('super_admin')));

-- Add to realtime
ALTER PUBLICATION supabase_realtime ADD TABLE laporan_darurat;
