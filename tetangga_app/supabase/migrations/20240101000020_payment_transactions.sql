-- ============================================================
-- PAYMENT TRANSACTIONS (Online Payment via Midtrans)
-- Migration: 20240101000020_payment_transactions.sql
-- ============================================================

-- Tracks online payment attempts and their status
CREATE TABLE payment_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  resident_id UUID NOT NULL REFERENCES profiles(id),
  category_id UUID NOT NULL REFERENCES iuran_categories(id),
  
  -- Billing info
  amount BIGINT NOT NULL,
  period_start DATE NOT NULL,
  period_end DATE NOT NULL,
  
  -- Midtrans fields
  order_id TEXT NOT NULL UNIQUE, -- our generated order ID sent to Midtrans
  snap_token TEXT, -- Midtrans Snap token for payment page
  payment_type TEXT, -- 'bank_transfer', 'gopay', 'qris', etc.
  va_number TEXT, -- Virtual Account number (if bank transfer)
  
  -- Status tracking
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'settlement', 'expire', 'cancel', 'deny', 'refund')),
  midtrans_transaction_id TEXT, -- Midtrans transaction ID from callback
  paid_at TIMESTAMPTZ, -- When payment was confirmed
  expires_at TIMESTAMPTZ, -- When the payment link expires
  
  -- Metadata
  raw_notification JSONB, -- Full Midtrans notification payload for audit
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_payment_tx_tenant_resident ON payment_transactions(tenant_id, resident_id, status);
CREATE INDEX idx_payment_tx_order_id ON payment_transactions(order_id);
CREATE INDEX idx_payment_tx_status ON payment_transactions(status, expires_at);

ALTER TABLE payment_transactions ENABLE ROW LEVEL SECURITY;

-- Residents can view their own transactions
CREATE POLICY "Users can view own transactions"
  ON payment_transactions FOR SELECT
  USING (tenant_id = get_tenant_id() AND resident_id = auth.uid());

-- Only server (service_role) can insert/update via Edge Functions
CREATE POLICY "Service role can manage transactions"
  ON payment_transactions FOR ALL
  USING (true)
  WITH CHECK (true);

-- Allow admins to view all transactions in their tenant
CREATE POLICY "Admins can view tenant transactions"
  ON payment_transactions FOR SELECT
  USING (tenant_id = get_tenant_id() AND (has_role('admin') OR has_role('super_admin')));
