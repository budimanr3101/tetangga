-- ============================================================
-- ACCOUNT TRANSFER AUDIT LOG
-- Migration: 20240101000006_account_transfer.sql
-- ============================================================

CREATE TABLE account_transfer_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  resident_id UUID NOT NULL REFERENCES profiles(id),
  old_phone_masked TEXT NOT NULL, -- e.g., '+62***1234'
  new_phone_masked TEXT NOT NULL,
  performed_by UUID NOT NULL REFERENCES profiles(id), -- admin who did it
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Index for querying transfer history by tenant
CREATE INDEX idx_transfer_log_tenant ON account_transfer_log(tenant_id, created_at DESC);

-- Enable RLS
ALTER TABLE account_transfer_log ENABLE ROW LEVEL SECURITY;

-- RLS Policies
CREATE POLICY "Super admins can view transfer log"
  ON account_transfer_log FOR SELECT
  USING (
    tenant_id = get_tenant_id()
    AND has_role('super_admin')
  );

CREATE POLICY "Admins can create transfer log entries"
  ON account_transfer_log FOR INSERT
  WITH CHECK (
    tenant_id = get_tenant_id()
    AND (has_role('admin') OR has_role('super_admin'))
  );
