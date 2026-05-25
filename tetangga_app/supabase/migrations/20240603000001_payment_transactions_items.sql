-- ============================================================
-- ADD: Multi-bill support to payment_transactions
-- Migration: 20240603000001_payment_transactions_items.sql
--
-- A single Midtrans transaction can now bundle multiple bills (e.g.,
-- a resident pays IPL + Listrik + Air PAM together). The parent row's
-- existing `category_id`, `period_start`, `period_end`, and `amount`
-- columns continue to hold the FIRST item for backward compatibility
-- with legacy queries. The full bill list lives in the new `items`
-- JSONB column with shape:
--
--   [
--     { "category_id": "...", "period_start": "...", "period_end": "...", "amount": ... },
--     ...
--   ]
--
-- The webhook loops over items[] on settlement and upserts one
-- `iuran_payments` row per item. Single-bill payments (legacy and
-- new) work unchanged because items[] either has length 1 or empty.
-- ============================================================

ALTER TABLE payment_transactions
  ADD COLUMN IF NOT EXISTS items JSONB NOT NULL DEFAULT '[]'::jsonb;

-- Index for occasional queries that look at items contents
CREATE INDEX IF NOT EXISTS idx_payment_tx_items_gin
  ON payment_transactions USING gin (items);

COMMENT ON COLUMN payment_transactions.items IS
  'JSONB array of bills bundled in this transaction. Each item: { category_id, period_start, period_end, amount }. Empty array means legacy single-bill row (read parent columns).';
