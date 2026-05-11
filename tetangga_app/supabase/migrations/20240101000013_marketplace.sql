-- ============================================================
-- MARKETPLACE TETANGGA (Community Marketplace)
-- Migration: 20240101000013_marketplace.sql
-- ============================================================

CREATE TABLE marketplace_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  seller_id UUID NOT NULL REFERENCES profiles(id),
  title TEXT NOT NULL,
  description TEXT,
  price BIGINT NOT NULL, -- in Rupiah
  images TEXT[] NOT NULL DEFAULT '{}',
  category TEXT NOT NULL CHECK (category IN ('elektronik', 'furniture', 'pakaian', 'mainan', 'dapur', 'otomotif', 'lainnya')),
  condition TEXT NOT NULL CHECK (condition IN ('baru', 'seperti_baru', 'bekas_bagus', 'bekas')),
  status TEXT NOT NULL DEFAULT 'tersedia' CHECK (status IN ('tersedia', 'dipesan', 'terjual')),
  whatsapp_number TEXT, -- seller's WA for direct contact
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_marketplace_tenant_status ON marketplace_items(tenant_id, status, created_at DESC);
CREATE INDEX idx_marketplace_tenant_category ON marketplace_items(tenant_id, category);

ALTER TABLE marketplace_items ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view items in their tenant"
  ON marketplace_items FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Users can create items"
  ON marketplace_items FOR INSERT
  WITH CHECK (tenant_id = get_tenant_id() AND seller_id = auth.uid());

CREATE POLICY "Sellers can update their items"
  ON marketplace_items FOR UPDATE
  USING (tenant_id = get_tenant_id() AND seller_id = auth.uid());

CREATE POLICY "Sellers can delete their items"
  ON marketplace_items FOR DELETE
  USING (tenant_id = get_tenant_id() AND seller_id = auth.uid());
