-- ============================================================
-- IURAN MODULE TABLES
-- Migration: 20240101000004_iuran.sql
-- ============================================================

CREATE TABLE iuran_categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  name TEXT NOT NULL,
  description TEXT,
  amount BIGINT NOT NULL, -- in smallest currency unit (Rupiah)
  frequency TEXT NOT NULL CHECK (frequency IN ('monthly', 'quarterly', 'annual', 'one-time')),
  unit_type_amounts JSONB, -- optional: {"corner": 150000, "standard": 100000}
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE iuran_payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  resident_id UUID NOT NULL REFERENCES profiles(id),
  category_id UUID NOT NULL REFERENCES iuran_categories(id),
  amount BIGINT NOT NULL,
  period_start DATE NOT NULL, -- start of the billing period
  period_end DATE NOT NULL, -- end of the billing period
  payment_date DATE NOT NULL,
  proof_image_url TEXT,
  recorded_by UUID NOT NULL REFERENCES profiles(id), -- admin who recorded
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  -- Prevent duplicate payments for same resident/category/period
  UNIQUE(tenant_id, resident_id, category_id, period_start)
);

CREATE TABLE iuran_billing_periods (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  category_id UUID NOT NULL REFERENCES iuran_categories(id),
  period_start DATE NOT NULL,
  period_end DATE NOT NULL,
  due_date DATE NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(tenant_id, category_id, period_start)
);

CREATE TABLE iuran_reminder_config (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  category_id UUID NOT NULL REFERENCES iuran_categories(id),
  auto_remind BOOLEAN NOT NULL DEFAULT false,
  remind_day_of_month INTEGER CHECK (remind_day_of_month BETWEEN 1 AND 28),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(tenant_id, category_id)
);

-- Expenditure categories per tenant
CREATE TABLE iuran_expenditure_categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  name TEXT NOT NULL,
  description TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(tenant_id, name)
);

-- Expenditure records
CREATE TABLE iuran_expenditures (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  category_id UUID NOT NULL REFERENCES iuran_expenditure_categories(id),
  description TEXT NOT NULL,
  amount BIGINT NOT NULL, -- in smallest currency unit (Rupiah)
  expenditure_date DATE NOT NULL,
  proof_image_url TEXT,
  recorded_by UUID NOT NULL REFERENCES profiles(id), -- admin who logged it
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Indexes
CREATE INDEX idx_payments_tenant_resident ON iuran_payments(tenant_id, resident_id);
CREATE INDEX idx_payments_tenant_category_period ON iuran_payments(tenant_id, category_id, period_start);
CREATE INDEX idx_categories_tenant ON iuran_categories(tenant_id, is_active);
CREATE INDEX idx_expenditures_tenant ON iuran_expenditures(tenant_id, expenditure_date DESC);
CREATE INDEX idx_expenditures_tenant_category ON iuran_expenditures(tenant_id, category_id);
CREATE INDEX idx_expenditure_categories_tenant ON iuran_expenditure_categories(tenant_id, is_active);
