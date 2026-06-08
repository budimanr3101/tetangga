-- Migration: Add payment_method to iuran_payments
-- Distinguishes manual (admin-recorded) vs midtrans (gateway) payments

ALTER TABLE iuran_payments
  ADD COLUMN IF NOT EXISTS payment_method TEXT DEFAULT 'manual';

-- Index for filtering by payment method
CREATE INDEX IF NOT EXISTS idx_iuran_payments_method
  ON iuran_payments (tenant_id, payment_method);
