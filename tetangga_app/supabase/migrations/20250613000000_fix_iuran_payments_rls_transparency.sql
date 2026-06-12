-- ============================================================
-- FIX: Allow all residents to view all payments in their tenant
-- This enables financial transparency so residents can see total
-- income/expense of the community, not just their own payments.
-- ============================================================

DO $$
BEGIN
  -- Drop the old restrictive policy if it exists
  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'iuran_payments'
      AND policyname = 'Residents view own payments'
  ) THEN
    DROP POLICY "Residents view own payments" ON iuran_payments;
  END IF;
END $$;

-- Create a new policy that allows all residents in a tenant to view payments
CREATE POLICY "All residents can view payments in their tenant"
  ON iuran_payments FOR SELECT
  USING (tenant_id = get_tenant_id());
