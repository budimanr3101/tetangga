-- Migration: Fix payment-proofs bucket RLS policies to use tenant_id instead of user_id
-- Purpose: Fix 403 "new row violates row-level security policy" when residents submit
--          manual payments via ManualPaymentPage in the Flutter app.
--
-- Background:
--   The previous bucket migration (20250615000000_create_payment_proofs_bucket.sql)
--   created policies that check (storage.foldername(name))[1] = auth.uid()::text,
--   assuming the upload path convention is {userId}/{fileName}.
--
--   Actual upload path (lib/features/iuran/ui/manual_payment_page.dart):
--     '$tenantId/payment_proofs/proof_${userId}_${millis}_$rand.$ext'
--
--   So the first folder segment is the TENANT UUID, not the USER UUID.
--   The old policies therefore blocked every upload from a resident (and
--   also blocked admin uploads on behalf of residents via record_payment_bloc
--   and expenditure_bloc, which use the same {tenantId}/... convention).
--
-- Fix:
--   Replace the 3 affected policies (INSERT/UPDATE/DELETE) with versions that
--   check (storage.foldername(name))[1] = get_tenant_id()::text. The
--   get_tenant_id() function is SECURITY DEFINER (migration
--   20240101000011_fix_get_tenant_id_fallback.sql) and returns the calling
--   user's tenant UUID by checking the JWT claim first, then falling back to
--   a profiles.id = auth.uid() lookup. This keeps the policy robust regardless
--   of profiles RLS state.
--
-- Upload path convention (corrected): {tenantId}/payment_proofs/{fileName}
--   - Residents:  {tenantId}/payment_proofs/proof_<userId>_<millis>_<rand>.<ext>
--   - Admins (record_payment_bloc):     {tenantId}/{residentId}/<category>_<period>.jpg
--   - Admins (expenditure_bloc):        {tenantId}/expenditures/<category>_<date>.jpg
--
-- The PUBLIC SELECT policy from the previous migration is unchanged (bucket is
-- public so admin panel can read proof images via plain <img src>).

-- 1. Drop the 3 buggy policies from the previous bucket migration.
--    IF EXISTS makes this idempotent (safe to re-run).
DROP POLICY IF EXISTS "Users upload to own folder" ON storage.objects;
DROP POLICY IF EXISTS "Users update own files"    ON storage.objects;
DROP POLICY IF EXISTS "Users delete own files"    ON storage.objects;

-- 2. Recreate INSERT policy with tenant_id check.
CREATE POLICY "Users upload proof to own tenant folder"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'payment-proofs'
    AND (storage.foldername(name))[1] = get_tenant_id()::text
);

-- 3. Recreate UPDATE policy with tenant_id check.
CREATE POLICY "Users update own tenant files"
ON storage.objects
FOR UPDATE
TO authenticated
USING (
    bucket_id = 'payment-proofs'
    AND (storage.foldername(name))[1] = get_tenant_id()::text
);

-- 4. Recreate DELETE policy with tenant_id check.
CREATE POLICY "Users delete own tenant files"
ON storage.objects
FOR DELETE
TO authenticated
USING (
    bucket_id = 'payment-proofs'
    AND (storage.foldername(name))[1] = get_tenant_id()::text
);

-- The PUBLIC SELECT policy ("Public read payment proofs") from
-- 20250615000000_create_payment_proofs_bucket.sql is intentionally left
-- unchanged — the bucket remains PUBLIC so admin panel can render proof
-- images without signed URLs.
