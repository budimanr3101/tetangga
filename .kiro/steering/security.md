---
inclusion: always
---

# Tetangga App — Security Standards

> Source: spec I4 (Security non-functional requirements) + remediation items from
> `docs/code-review-response.md`. Companion to `architecture.md` and
> `engineering-practices.md`.

Multi-tenant community platforms handle PII (phone numbers, addresses, payment
records) for thousands of households. Security failures break trust permanently.
Treat this document as binding.

---

## 1. Key Hierarchy (Supabase)

| Key | Where | Purpose | Sensitivity |
|---|---|---|---|
| **Anon key** | Mobile app, admin panel client | Unauthenticated client requests; gated by RLS | **Public — by design** |
| **Authenticated user JWT** | Per-user, issued by Supabase Auth | Authorises user requests; carries `tenant_id`, roles | Per-session |
| **Service role key** | **Edge Functions only** | Bypasses RLS for privileged ops (create user, delete tenant) | **Critical secret** |

### 1.1 Rules

- ✅ The **anon key** is the only key that goes into client code. Putting it in
  source is acceptable because RLS does the actual protection.
- ✅ The **service role key** lives ONLY in Supabase Edge Function environment
  variables. It MUST NOT appear in:
  - `lib/**` of the mobile app
  - `admin-panel/src/**` of the web app (Server Components included — they ship to
    the browser via streaming when not careful)
  - Any committed `.env` (commit `.env.example` only)
  - Logs, error messages, comments, or telemetry
- ✅ JWTs are stored via `flutter_secure_storage` (Keychain / Keystore). Not in
  shared preferences or files.

### 1.2 Verification

CI runs a secret scanner on every PR. Pattern matchers for service role JWTs
(`role":"service_role"` in payload), Stripe keys, AWS keys, and the like.

To audit manually:

```bash
grep -rE 'role":"service_role"' --include='*.{dart,ts,tsx,js,json}' .
grep -rE 'SUPABASE_SERVICE_ROLE_KEY' --include='*.{dart,ts,tsx,js}' \
  lib/ admin-panel/src/
```

Both must return zero matches in client code.

### 1.3 Key Rotation

If a service role key is suspected leaked:

1. Rotate immediately via Supabase dashboard
2. Update Edge Function env vars
3. Audit access logs for the period of exposure
4. Force-logout all users (rotate JWT secret)

The anon key can also be rotated, but doing so requires app re-release. Plan
once per year or upon RLS policy reorganisation.

---

## 2. Row-Level Security (RLS)

### 2.1 Defaults

Every table has RLS **enabled** with **no implicit-allow policy**. New tables added
by migrations must include explicit policies in the same migration.

### 2.2 Helper Functions

Defined in core platform migration:

```sql
CREATE FUNCTION get_tenant_id() RETURNS UUID AS $$
  SELECT COALESCE(
    (auth.jwt()->'app_metadata'->>'tenant_id')::UUID,
    (SELECT tenant_id FROM profiles WHERE id = auth.uid())
  )
$$ LANGUAGE SQL STABLE;

CREATE FUNCTION has_role(required_role TEXT) RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM user_roles
    WHERE user_id = auth.uid()
      AND tenant_id = get_tenant_id()
      AND role_name = required_role
  )
$$ LANGUAGE SQL STABLE;

CREATE FUNCTION is_platform_admin() RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM platform_admins WHERE user_id = auth.uid()
  )
$$ LANGUAGE SQL STABLE;
```

### 2.3 Standard Policy Set

For tenant-scoped tables, the typical set is:

```sql
-- Tenant-scoped read
CREATE POLICY "tenant_select" ON <table>
  FOR SELECT USING (tenant_id = get_tenant_id() OR is_platform_admin());

-- Owner-only write (varies)
CREATE POLICY "owner_insert" ON <table>
  FOR INSERT WITH CHECK (tenant_id = get_tenant_id() AND author_id = auth.uid());

-- Admin-only delete
CREATE POLICY "admin_delete" ON <table>
  FOR DELETE USING (
    tenant_id = get_tenant_id() AND (has_role('admin') OR has_role('super_admin'))
  );
```

### 2.4 Anti-Patterns

- ❌ `USING (true)` — defeats the entire purpose
- ❌ Filtering by `tenant_id` in client code only — RLS must enforce, client filter
  is a UX nicety
- ❌ Disabling RLS to "make it work" — fix the policy
- ❌ Service role calls for tenant-scoped reads — use anon + RLS
- ❌ Trusting `tenant_id` from client request body — read from JWT

### 2.5 Testing RLS

Every new policy is covered by an integration test in `tetangga_app/integration_test/rls/`:

1. Create two tenants, two users (one per tenant)
2. Login as user A
3. Attempt to query / modify user B's data
4. Assert: empty result for SELECT, error for INSERT/UPDATE/DELETE

Failing this test is a release blocker.

---

## 3. Authentication

### 3.1 Methods

- **Phone + password** (primary, mobile app onboarding v2 flow)
- **Email + password** (admin panel)
- **Username + password** (legacy, residents who chose this in v1)

OTP / magic link not used in MVP — adds operational complexity without sufficient
value for the user base (users with shared phones / SIMless tablets).

### 3.2 Password Policy

- Minimum 6 characters (Supabase default; no special-character requirement to
  reduce friction for non-tech users)
- Stored hashed by Supabase Auth (bcrypt)
- Never logged, never echoed back to client

### 3.3 Session

- JWT lifetime: 1 hour (Supabase default)
- Refresh token lifetime: 30 days
- Refresh tokens rotated on every refresh
- On logout: client clears local storage + calls `auth.signOut()` (server
  invalidates refresh token)

### 3.4 Account Transfer

When admin transfers a household account to a new phone (spec O1):

- Old phone's session is invalidated immediately (revoke refresh tokens)
- New phone gets a forced password reset via the claim-account flow
- Audit log row created with masked phones (`08***14`)

### 3.5 Biometric

Biometric login is **opt-in only**, never default-on (regression fixed in
`biometric_service.dart`). Stored credentials require:

- Device biometric hardware available
- User explicit toggle on in Settings → Login Biometrik
- Fresh authentication via `local_auth` to enable

Storage: `flutter_secure_storage` only. Never in shared prefs or plain files.

---

## 4. Input Validation & Sanitisation

### 4.1 Layers

```
[Client validator] → [BLoC] → [Repository] → [DB CHECK constraint] → [RLS]
```

Client validation gives instant UX feedback. Server-side constraints (DB CHECK,
RLS, Edge Function checks) are the actual security boundary. Never trust the
client.

### 4.2 User-Generated Content

All text content (posts, comments, announcements, expenditure descriptions)
passes through `InputSanitizer` before storage:

- Strip `<script>` tags and event handlers
- Escape HTML special chars when rendered as HTML (web admin panel)
- Reject SQL meta-characters in identifiers (table names, role names)
- Trim leading/trailing whitespace
- Reject zero-width characters except where deliberately needed

### 4.3 Image Uploads

- Validate MIME type client AND server
- Max 5 MB per image
- Max 3 images per post / announcement
- Storage path includes tenant ID to prevent path traversal
- Stripped of EXIF location metadata before storage (TODO — add to
  `StorageService.upload`)

### 4.4 Phone Number Normalisation

`normalizePhone()` (Dart and TypeScript implementations) accepts:

- `+62 812-3456-7890`
- `62 812 345 67890`
- `0812 3456 7890`
- `(0812) 3456-7890`

Returns `08123456789...` canonical form, validated against
`/^08\d{8,12}$/`. Property test in spec task 10.1 (sub-task `*`) verifies
idempotence and correctness.

---

## 5. Data Privacy & PII

### 5.1 Definition

Treated as PII in this codebase:

- Full name + unit (linkable to address)
- Phone number
- Email address
- Avatar / profile photo
- Payment records
- Location reports (laporan_darurat)

### 5.2 Logging

- ❌ Never log full phones / emails — use `maskPhone()` / `maskEmail()` from
  `lib/core/logging/mask.dart`
- ❌ Never include PII in error messages shown to other users
- ❌ Never include PII in URL paths or query params (use POST bodies)

### 5.3 User Visibility

- Residents see their own payment history but not other residents' details
  (spec H3.3, H4.2)
- Aggregate stats (compliance %, balance) visible to all
- Per-unit payment matrix visible to admins only

### 5.4 Retention & Deletion

- Account deletion = soft-delete profile, anonymise PII (replace name with
  "Warga", phone with `null`), preserve referential integrity
- Audit logs retained indefinitely (spec O2.3)
- Stored images deleted on associated record deletion

---

## 6. Network Security

### 6.1 TLS

- All Supabase traffic HTTPS only (TLS 1.2+) — Supabase enforces
- Mobile app: `NSAppTransportSecurity` enforces TLS on iOS, Android network
  security config disallows cleartext

### 6.2 Certificate Pinning

Not implemented in MVP. Considered low value vs. operational cost (cert
rotation breaks app). Revisit if attack surface increases.

### 6.3 Webhook Verification

Midtrans webhook → Edge Function `midtrans-webhook` verifies HMAC signature
against the Midtrans server key (env var) before trusting any payload. Raw
request body used for verification, not JSON-parsed body.

---

## 7. Edge Function Hardening

### 7.1 Required Checks (every function)

```typescript
// 1. Verify caller is authenticated
const { data: { user } } = await supabase.auth.getUser(token);
if (!user) return unauthorized();

// 2. Verify caller's tenant matches the request
const { data: profile } = await admin
  .from('profiles')
  .select('tenant_id')
  .eq('id', user.id)
  .single();
if (profile.tenant_id !== payload.tenant_id) return forbidden();

// 3. Verify caller has the required role for this op
const isAdmin = await admin
  .from('user_roles')
  .select('role_name')
  .eq('user_id', user.id)
  .eq('tenant_id', payload.tenant_id)
  .in('role_name', ['admin', 'super_admin']);
if (isAdmin.data.length === 0) return forbidden();
```

### 7.2 Forbidden in Edge Functions

- ❌ Trust any field from request body without re-checking against DB
- ❌ Use service role for ops that RLS could handle (over-privileged)
- ❌ Return raw DB errors to client (information disclosure)
- ❌ Log full request bodies (PII)

### 7.3 Rollback on Multi-Step Operations

Any function that touches multiple tables (e.g., `create-user` creates auth user
+ profile + roles) must roll back atomically on failure:

```typescript
try {
  const { data: authUser } = await admin.auth.admin.createUser({...});
  try {
    await admin.from('profiles').insert({...});
    await admin.from('user_roles').insert({...});
  } catch (e) {
    await admin.auth.admin.deleteUser(authUser.id); // rollback
    throw e;
  }
} catch (e) {
  return errorResponse(e);
}
```

---

## 8. Mobile App Hardening

### 8.1 Build Configuration

- `proguard-rules.pro` enabled for Android release builds
- `--obfuscate` flag for `flutter build` in release
- Debug build artifacts (debuggable APK) never published to stores

### 8.2 Root / Jailbreak Detection

Not implemented. Assumption: rooted devices are user's choice and can read app
storage anyway. RLS on the server is the real perimeter.

### 8.3 Screenshot Prevention

Not blocked. Considered for sensitive screens (payment proof) — defer until
specific user request.

---

## 9. Web Admin Panel Hardening

### 9.1 Headers

`next.config.mjs` sets:

- `Content-Security-Policy` allowing only Supabase + self
- `X-Frame-Options: DENY` (no embedding)
- `Strict-Transport-Security` with 1-year `max-age`
- `Referrer-Policy: strict-origin-when-cross-origin`

### 9.2 Server Components

- Server-only env vars never imported in client components
- `'use client'` files cannot read `process.env.SUPABASE_SERVICE_ROLE_KEY`
- Server actions use anon client + user JWT, not service role

### 9.3 CSRF

- Server actions inherit Next.js CSRF protection
- POST endpoints require same-origin

---

## 10. Incident Response

### 10.1 Triage

| Severity | Definition | Response time |
|---|---|---|
| **P0 — Critical** | PII leak, RLS bypass, service role exposed | < 1 hour, 24/7 |
| **P1 — High** | Account takeover possible, payment integrity compromised | < 4 hours, business hours OK off-peak |
| **P2 — Medium** | DoS, feature broken, UX issue | Next business day |
| **P3 — Low** | Cosmetic, low-impact bugs | Backlog |

### 10.2 Communication

- Internal: dedicated incident channel
- External: status page + email notification for P0/P1
- Affected users: in-app banner if data integrity affected

### 10.3 Post-Mortem

Every P0/P1 incident gets a written post-mortem within 1 week. Format:

- Timeline
- Root cause (technical and process)
- Detection gap (could we have caught this sooner?)
- Mitigation (immediate)
- Remediation (long-term — added as steering or test)

---

## 11. References

- `.kiro/specs/tetangga-app/requirements.md` — section I4 (Security)
- `.kiro/specs/tetangga-app/design.md` — RLS implementation
- `.kiro/specs/onboarding-v2/design.md` — auth flow security
- `.kiro/steering/architecture.md` — Edge Function vs Client SDK
- `.kiro/steering/engineering-practices.md` — error handling, logging
- `docs/code-review-response.md` — security claims & corrections
- Supabase docs: <https://supabase.com/docs/guides/auth/row-level-security>
