-- Migration: Create payment-proofs storage bucket + RLS policies
-- Purpose: Fix "Bucket not found" error when residents submit manual payments
--          via ManualPaymentPage in the Flutter app.
--
-- The Flutter code in lib/features/iuran/ui/manual_payment_page.dart uploads
-- proof images to StorageBuckets.paymentProofs ('payment-proofs'). The bucket
-- and its policies did not exist, causing every manual payment submission to
-- fail with StorageException(statusCode: 404, error: 'Bucket not found').
--
-- Bucket config:
--   public       = true   (admin panel reads proof URLs directly, no signed URL needed)
--   file_size_limit = 5 MB (matches maxFileSizeBytes in storage_service.dart)
--   allowed_mime_types: image/jpeg, image/png, image/webp
--
-- Upload path convention: {userId}/{timestamp}.{ext}
--   (set in manual_payment_page.dart line ~113)
--
-- Policies:
--   INSERT — only authenticated user, only into folder matching their UID
--   SELECT — public (anyone with the URL can read; path contains UID so not enumerable)
--   UPDATE — only authenticated user, only their own files
--   DELETE — only authenticated user, only their own files

-- 1. Create the bucket (idempotent)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'payment-proofs',
    'payment-proofs',
    true,
    5242880, -- 5 MB
    ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO NOTHING;

-- 2. INSERT policy: users can only upload to their own UID folder
CREATE POLICY "Users upload to own folder"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'payment-proofs'
    AND (storage.foldername(name))[1] = auth.uid()::text
);

-- 3. SELECT policy: public read for preview in admin panel
CREATE POLICY "Public read payment proofs"
ON storage.objects
FOR SELECT
TO public
USING (bucket_id = 'payment-proofs');

-- 4. UPDATE policy: users can only update their own files
CREATE POLICY "Users update own files"
ON storage.objects
FOR UPDATE
TO authenticated
USING (
    bucket_id = 'payment-proofs'
    AND (storage.foldername(name))[1] = auth.uid()::text
);

-- 5. DELETE policy: users can only delete their own files
CREATE POLICY "Users delete own files"
ON storage.objects
FOR DELETE
TO authenticated
USING (
    bucket_id = 'payment-proofs'
    AND (storage.foldername(name))[1] = auth.uid()::text
);
