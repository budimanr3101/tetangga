# Step 2 — Bucket Deployment Investigation (BLOCKED)

## Summary
Bucket creation via Supabase Storage HTTP API failed because the service_role JWT provided by the user was issued by a DIFFERENT Supabase project than the one the Flutter app uses.

## Root Cause
The JWT payload contains a `ref` claim identifying the issuing Supabase project.

| Source | ref | Match |
|---|---|---|
| Project URL in use (`lib/core/config/env_config.dart`) | `yttyoqmgxsjnhkdiyixb` | (canonical) |
| Anon JWT (decoded) | `yttyoqmgxsjnhkdiyixb` | ✓ matches URL |
| **Service_role JWT (decoded)** | **`yttloqmgxsjnhkdiyixb`** | ✗ **different project** |

Character-level diff at position 3: URL/anon has `y`, service_role has `l`.

When the service_role JWT is presented to project `yttyoqmgxsjnhkdiyixb`, GoTrue cannot verify the signature because the JWT secret for that project differs from the one that signed the token.

## Evidence
- `curl https://yttyoqmgxsjnhkdiyixb.supabase.co/storage/v1/bucket -H "Authorization: Bearer <service_role>"` returns:
  - HTTP 400 with body `{"statusCode":"403","error":"Unauthorized","message":"signature verification failed"}`
- `curl https://yttyoqmgxsjnhkdiyixb.supabase.co/rest/v1/` with anon key returns HTTP 401 "Only the `service_role` API key can be used for this endpoint" — confirming the project IS reachable and expects service_role auth.
- JWT decoding verified via python3 base64.urlsafe_b64decode — see investigation script.

## Decision
BLOCKED on user input. Cannot deploy bucket or query pg_policies without a valid service_role JWT for project `yttyoqmgxsjnhkdiyixb`.

## Resolution Options
1. **User provides correct service_role JWT** for project `yttyoqmgxsjnhkdiyixb` (from Supabase Dashboard → Settings → API → service_role secret).
2. **User creates bucket + RLS policies manually via Dashboard SQL Editor** — paste the contents of `tetangga_app/supabase/migrations/20250615000000_create_payment_proofs_bucket.sql` (already written, verified, with 4 CREATE POLICY + 1 INSERT) into the SQL Editor and click Run. This is the most reliable path.
3. **User provides Supabase Personal Access Token** (different from service_role JWT) — would enable full Management API automation via `https://api.supabase.com/v1/projects/yttyoqmgxsjnhkdiyixb/database/query`.

## Security Note
The service_role JWT for project `yttloqmgxsjnhkdiyixb` (different project) was shared in chat. That token is for a project the user does NOT appear to be working on — recommend rotating it as a precaution since it was exposed in conversation history.
