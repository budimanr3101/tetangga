# Design Document: Onboarding V2 — Admin-First Registration

## Overview

This design describes the technical architecture for the Admin-First Registration system in the Tetangga community management app. The system replaces self-registration with a social trust model: community admins (Admin RT) pre-register residents, and residents activate their accounts on first mobile login by setting a password.

The design spans three platforms:
- **Supabase Backend**: PostgreSQL database, Edge Functions (Deno/TypeScript), Auth, RLS
- **Admin Panel**: Next.js 14 (App Router, Server Actions)
- **Mobile App**: Flutter (Dart) with BLoC state management

Key design decisions:
1. **Deferred auth user creation** — Auth users are only created when a resident claims their account, saving resources and simplifying admin workflows.
2. **Phone-as-email mapping** — Phone numbers are mapped to `{normalized_phone}@tetangga.app` for Supabase Auth compatibility, avoiding the need for real email addresses.
3. **Separate pre-registration table** — A `pre_registered_residents` table holds admin-entered data until claim, avoiding FK constraint issues with `profiles.id → auth.users(id)`.
4. **Transactional rollback in Edge Functions** — Each multi-step operation (create user, create profile, assign role) implements manual rollback on failure.

## Architecture

### High-Level System Diagram

```mermaid
graph TB
    subgraph "Mobile App (Flutter)"
        MA_Login[Login Screen]
        MA_SetPwd[Set Password Screen]
        MA_Home[Home Screen]
    end

    subgraph "Admin Panel (Next.js 14)"
        AP_Residents[Residents Page]
        AP_AddForm[Add Resident Form]
        AP_BulkCSV[Bulk CSV Import]
        AP_Actions[Server Actions]
    end

    subgraph "Supabase Backend"
        EF_CheckPhone[check-phone Edge Function]
        EF_ClaimAccount[claim-account Edge Function]
        EF_CreateUser[create-user Edge Function]
        EF_RevokeSessions[revoke-sessions Edge Function]
        
        DB[(PostgreSQL)]
        Auth[Supabase Auth]
    end

    MA_Login -->|POST /check-phone| EF_CheckPhone
    MA_SetPwd -->|POST /claim-account| EF_ClaimAccount
    MA_Login -->|signInWithPassword| Auth
    
    AP_Actions -->|INSERT pre_registered_residents| DB
    AP_Actions -->|POST /create-user| EF_CreateUser
    AP_Actions -->|POST /revoke-sessions| EF_RevokeSessions
    
    EF_CheckPhone -->|SELECT| DB
    EF_ClaimAccount -->|admin.createUser| Auth
    EF_ClaimAccount -->|INSERT profiles, user_roles| DB
    EF_ClaimAccount -->|UPDATE pre_registered_residents| DB
    EF_CreateUser -->|admin.createUser| Auth
    EF_CreateUser -->|INSERT profiles, user_roles| DB
    EF_RevokeSessions -->|admin.signOut| Auth
```

### Onboarding Flow State Machine

```mermaid
stateDiagram-v2
    [*] --> PreRegistered: Admin adds resident
    PreRegistered --> Unclaimed: check-phone returns "unclaimed"
    Unclaimed --> SetPassword: Mobile shows Set Password screen
    SetPassword --> Active: claim-account succeeds
    Active --> Login: Subsequent visits
    Active --> NeedsReset: Admin resets password
    NeedsReset --> SetPassword: check-phone returns "needs_reset"
    
    PreRegistered --> Deleted: Admin deletes record
    Deleted --> [*]
    
    state PreRegistered {
        [*] --> InPreRegTable
        note right of InPreRegTable: No auth user exists yet
    }
    
    state Active {
        [*] --> HasAuthUser
        note right of HasAuthUser: Auth user + profile + role all exist
    }
```

### Request Flow: Account Claiming

```mermaid
sequenceDiagram
    participant App as Mobile App
    participant CF as check-phone
    participant CA as claim-account
    participant Auth as Supabase Auth
    participant DB as PostgreSQL

    App->>CF: POST {phone, tenant_id}
    CF->>DB: SELECT pre_registered_residents WHERE phone=X
    DB-->>CF: {display_name, unit_label}
    CF-->>App: {status: "unclaimed", display_name, unit_label}
    
    Note over App: Show Set Password screen
    
    App->>CA: POST {phone, password, tenant_id}
    CA->>DB: SELECT pre_registered_residents WHERE phone=X, has_claimed=false
    DB-->>CA: pre_reg record
    CA->>Auth: admin.createUser({email: "08xx@tetangga.app", password})
    Auth-->>CA: {user.id}
    CA->>DB: INSERT profiles (id=user.id, tenant_id, ...)
    CA->>DB: INSERT user_roles (user_id, tenant_id, role_name)
    CA->>DB: UPDATE pre_registered_residents SET has_claimed=true, claimed_by=user.id
    CA-->>App: {success, user_id, email, display_name}
    
    Note over App: Auto sign-in with returned email + password
    App->>Auth: signInWithPassword({email, password})
    Auth-->>App: session tokens
```

## Components and Interfaces

### Edge Functions

#### 1. `check-phone` — Phone Status Lookup

**Purpose**: Determines the login flow for a given phone number within a tenant.

**Endpoint**: `POST /functions/v1/check-phone`

**Request**:
```typescript
interface CheckPhoneRequest {
  phone: string;     // Any format: 08xx, +628xx, 628xx
  tenant_id: string; // UUID
}
```

**Response** (200 OK):
```typescript
type CheckPhoneResponse =
  | { status: "unclaimed"; display_name: string; unit_label: string }
  | { status: "needs_reset"; display_name: string; unit_label: string }
  | { status: "active"; display_name: string; unit_label: string }
  | { status: "not_found" };
```

**Logic**:
1. Normalize phone to 08xx format
2. Query `profiles` table by (tenant_id, phone)
   - Found with `has_claimed = false` → return `"needs_reset"`
   - Found with `has_claimed = true` → return `"active"`
3. Query `pre_registered_residents` by (tenant_id, phone, has_claimed = false)
   - Found → return `"unclaimed"`
4. Otherwise → return `"not_found"`

**Auth**: No authentication required (public endpoint for login flow)

---

#### 2. `claim-account` — First-Time Account Activation

**Purpose**: Creates an auth user and profile when a pre-registered resident sets their password.

**Endpoint**: `POST /functions/v1/claim-account`

**Request**:
```typescript
interface ClaimAccountRequest {
  phone: string;     // Normalized to 08xx internally
  password: string;  // Min 6 characters
  tenant_id: string; // UUID
}
```

**Response** (200 OK):
```typescript
interface ClaimAccountResponse {
  success: true;
  user_id: string;
  email: string;        // "{phone}@tetangga.app"
  display_name: string;
  unit_label: string;
}
```

**Error Responses**:
| Status | Condition | Error Message |
|--------|-----------|---------------|
| 400 | Password < 6 chars | "Password minimal 6 karakter" |
| 400 | Profile creation fails | "Failed to create profile" |
| 404 | Phone not in pre_registered | "No HP belum terdaftar. Hubungi admin RT Anda." |
| 409 | Auth email already exists | "Akun sudah pernah dibuat. Coba login dengan password Anda." |

**Rollback Strategy**:
- If profile INSERT fails → delete the auth user
- If role INSERT fails → log error, continue (non-critical)

**Auth**: No authentication required (public endpoint for claiming)

---

#### 3. `create-user` — Admin User Creation

**Purpose**: Creates a fully-provisioned user (auth + profile + role) without affecting the caller's session.

**Endpoint**: `POST /functions/v1/create-user`

**Request**:
```typescript
interface CreateUserRequest {
  email: string;
  password: string;
  tenant_id: string;
  display_name: string;
  phone: string;
  unit_label: string;
  unit_data?: Record<string, string>;
  role: string; // 'super_admin' | 'admin' | 'resident'
}
```

**Response** (200 OK):
```typescript
interface CreateUserResponse {
  success: true;
  user_id: string;
  email: string;
  display_name: string;
  role: string;
}
```

**Auth**: Requires Bearer token from an admin or platform_admin user.

**Rollback Strategy**:
- If profile INSERT fails → delete auth user
- If role INSERT fails → delete profile + delete auth user

---

#### 4. `revoke-sessions` — Session Invalidation

**Purpose**: Revokes all sessions for a user (used during password reset and phone number change).

**Endpoint**: `POST /functions/v1/revoke-sessions`

**Request**:
```typescript
interface RevokeSessionsRequest {
  user_id: string;
  new_email?: string; // If provided, updates auth email (for phone change)
}
```

**Auth**: Requires Bearer token from an admin user.

---

### Admin Panel Server Actions

#### `addResident(input: AddResidentInput)`
- Normalizes phone, validates format, checks uniqueness
- Inserts into `pre_registered_residents` with `has_claimed = false`

#### `bulkAddResidents(tenantId: string, rows: CsvRow[])`
- Validates all rows (format, uniqueness within file and tenant)
- Batch inserts valid rows, returns error summary for invalid rows

#### `deletePreRegistered(id: string)`
- Deletes from `pre_registered_residents` WHERE `has_claimed = false`

#### `updatePreRegisteredPhone(id: string, newPhone: string, tenantId: string)`
- Validates new phone format and uniqueness, updates record

#### `resetResidentPassword(userId: string)`
- Calls `revoke-sessions` Edge Function to sign out user
- Sets `profiles.has_claimed = false`

---

### Mobile App Components

#### Login Flow (Flutter BLoC)

```mermaid
stateDiagram-v2
    [*] --> PhoneInput: App opens
    PhoneInput --> Checking: User submits phone
    Checking --> SetPasswordScreen: status = "unclaimed" or "needs_reset"
    Checking --> LoginScreen: status = "active"
    Checking --> NotFoundScreen: status = "not_found"
    
    SetPasswordScreen --> Claiming: User submits password
    Claiming --> AutoSignIn: claim succeeds
    AutoSignIn --> Home: session obtained
    
    LoginScreen --> Authenticating: User submits password
    Authenticating --> Home: signIn succeeds
    Authenticating --> LoginScreen: invalid credentials
```

**Key Classes**:
- `AuthBloc` — Manages auth state transitions
- `AuthService.signInWithPhone(phone, password)` — Maps phone to email, calls `signInWithPassword`
- `CheckPhoneService` — Calls `check-phone` Edge Function
- `ClaimAccountService` — Calls `claim-account` Edge Function

#### Phone Number Normalization (Shared)

```typescript
// Used identically in: Edge Functions, Admin Panel Server Actions, Mobile App
function normalizePhone(phone: string): string {
  let cleaned = phone.replace(/[\s\-\(\)]/g, '');
  if (cleaned.startsWith('+62')) {
    cleaned = '0' + cleaned.slice(3);
  } else if (cleaned.startsWith('62')) {
    cleaned = '0' + cleaned.slice(2);
  }
  return cleaned;
}
```

```dart
// Dart equivalent for Flutter
String normalizePhone(String phone) {
  var cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
  if (cleaned.startsWith('+62')) {
    cleaned = '0${cleaned.substring(3)}';
  } else if (cleaned.startsWith('62')) {
    cleaned = '0${cleaned.substring(2)}';
  }
  return cleaned;
}
```

**Validation regex**: `^08\d{8,12}$` (10-14 digits total, starting with 08)

## Data Models

### Database Schema

#### `pre_registered_residents` Table

```sql
CREATE TABLE pre_registered_residents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  display_name TEXT NOT NULL,
  phone TEXT NOT NULL,              -- Normalized 08xx format
  unit_label TEXT NOT NULL,
  unit_data JSONB NOT NULL DEFAULT '{}',
  role_name TEXT NOT NULL DEFAULT 'resident',
  has_claimed BOOLEAN NOT NULL DEFAULT false,
  claimed_by UUID REFERENCES auth.users(id),
  created_by UUID NOT NULL,         -- Admin who registered
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Partial unique index: only unclaimed records must be unique per tenant+phone
CREATE UNIQUE INDEX idx_pre_registered_phone_tenant 
  ON pre_registered_residents(tenant_id, phone) WHERE has_claimed = false;
```

#### `profiles` Table (Extended)

```sql
-- Existing table with added column:
ALTER TABLE profiles ADD COLUMN has_claimed BOOLEAN NOT NULL DEFAULT true;

-- Unique phone per tenant
CREATE UNIQUE INDEX idx_profiles_phone_tenant ON profiles(tenant_id, phone);
```

#### Row Level Security

```sql
-- pre_registered_residents: Admin-only access within tenant
CREATE POLICY "Admins can view" ON pre_registered_residents FOR SELECT
  USING (tenant_id IN (
    SELECT tenant_id FROM user_roles 
    WHERE user_id = auth.uid() AND role_name IN ('admin', 'super_admin')
  ));

CREATE POLICY "Admins can insert" ON pre_registered_residents FOR INSERT
  WITH CHECK (tenant_id IN (
    SELECT tenant_id FROM user_roles 
    WHERE user_id = auth.uid() AND role_name IN ('admin', 'super_admin')
  ));

CREATE POLICY "Admins can update" ON pre_registered_residents FOR UPDATE
  USING (tenant_id IN (
    SELECT tenant_id FROM user_roles 
    WHERE user_id = auth.uid() AND role_name IN ('admin', 'super_admin')
  ));

CREATE POLICY "Admins can delete" ON pre_registered_residents FOR DELETE
  USING (tenant_id IN (
    SELECT tenant_id FROM user_roles 
    WHERE user_id = auth.uid() AND role_name IN ('admin', 'super_admin')
  ));

-- Service role bypass for Edge Functions
CREATE POLICY "Service role full access" ON pre_registered_residents FOR ALL
  USING (auth.role() = 'service_role');
```

### TypeScript Interfaces

```typescript
// Admin Panel types (src/types/index.ts)
interface PreRegisteredResident {
  id: string;
  tenant_id: string;
  display_name: string;
  phone: string;
  unit_label: string;
  unit_data: Record<string, string>;
  role_name: string;
  has_claimed: boolean;
  claimed_by: string | null;
  created_by: string;
  created_at: string;
  updated_at: string;
}

interface Profile {
  id: string;
  tenant_id: string;
  display_name: string;
  phone: string;
  username: string | null;
  unit_label: string;
  unit_data: Record<string, string>;
  avatar_url: string | null;
  status: 'pending' | 'active' | 'suspended';
  has_claimed: boolean;
  created_at: string;
}
```

### Dart Models (Flutter)

```dart
class CheckPhoneResult {
  final String status; // "unclaimed" | "needs_reset" | "active" | "not_found"
  final String? displayName;
  final String? unitLabel;
}

class ClaimAccountResult {
  final String userId;
  final String email;
  final String displayName;
  final String unitLabel;
}
```



## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Phone Normalization Idempotence and Correctness

*For any* phone number string containing digits with optional prefixes (+62, 62) and optional whitespace/hyphens/parentheses, normalizing the phone number SHALL always produce a string matching the pattern `^08\d{8,12}$` (if the underlying digits are valid), and normalizing an already-normalized phone SHALL return the same value (idempotence).

**Validates: Requirements 12.1, 12.2, 12.3, 12.4, 2.2**

### Property 2: Phone Uniqueness Per Tenant

*For any* tenant, attempting to insert two records with the same normalized phone number (either both in `pre_registered_residents` with `has_claimed = false`, or both in `profiles`, or one in each) SHALL result in the second insert being rejected.

**Validates: Requirements 11.1, 11.2, 2.3, 8.1**

### Property 3: Check-Phone Status Determination

*For any* normalized phone number and tenant_id, the `check-phone` function SHALL return exactly one of: "unclaimed" (if phone exists in `pre_registered_residents` with `has_claimed = false`), "needs_reset" (if phone exists in `profiles` with `has_claimed = false`), "active" (if phone exists in `profiles` with `has_claimed = true`), or "not_found" (if phone exists in neither table for that tenant).

**Validates: Requirements 4.1, 4.2, 4.3, 4.4, 4.5**

### Property 4: Pre-Registration Creates Unclaimed Records

*For any* valid resident data (non-empty display_name, valid phone format, non-empty unit_label), inserting into `pre_registered_residents` SHALL create a record with `has_claimed = false` and `created_by` set to the admin's user ID, whether inserted individually or via bulk import.

**Validates: Requirements 2.1, 3.2**

### Property 5: Account Claim Produces Correct Records

*For any* pre-registered resident with a valid password (≥ 6 characters), the `claim-account` function SHALL create an auth user with email `"{normalized_phone}@tetangga.app"`, a profile with the pre-registered display_name/unit_label/tenant_id, a user_role matching the pre-registered role_name, and SHALL mark the pre_registered_residents record as `has_claimed = true`.

**Validates: Requirements 5.2, 5.3, 5.7**

### Property 6: Bulk Import Validation

*For any* set of CSV rows, the bulk import SHALL insert only rows where display_name is non-empty, phone format is valid (08xx, 10-14 digits), unit_label is non-empty, phone is unique within the tenant, and phone is unique within the CSV file. All invalid rows SHALL appear in the error summary with their row number, phone, and specific error reason.

**Validates: Requirements 3.3, 3.4, 3.5**

### Property 7: Password Reset Transitions State

*For any* active resident (profile with `has_claimed = true`), executing a password reset SHALL set `has_claimed = false` on their profile, and subsequently calling `check-phone` with their phone number SHALL return status "needs_reset".

**Validates: Requirements 7.1, 7.2**

### Property 8: Input Validation Rejects Invalid Data

*For any* phone number string that does not match the pattern `^08\d{8,12}$` after normalization, the system SHALL reject the input. *For any* submission where display_name, phone, or unit_label is empty or whitespace-only, the system SHALL reject the submission.

**Validates: Requirements 2.4, 2.6**

### Property 9: Phone-to-Email Mapping Consistency

*For any* phone number, the mapping to email format SHALL always produce `"{normalizePhone(phone)}@tetangga.app"`, and this mapping SHALL be identical whether computed in TypeScript (Edge Functions, Admin Panel) or Dart (Mobile App).

**Validates: Requirements 6.2, 12.4**

### Property 10: Deletion Only Removes Unclaimed Records

*For any* pre-registered resident record, deletion SHALL succeed only when `has_claimed = false`. *For any* record where `has_claimed = true`, the deletion operation SHALL have no effect (record remains).

**Validates: Requirements 9.1, 9.3**

### Property 11: Multi-Tenant Data Isolation

*For any* two distinct tenants A and B, a user with admin role in tenant A SHALL NOT be able to read, insert, update, or delete `pre_registered_residents` records belonging to tenant B. Edge Functions SHALL only return data scoped to the provided `tenant_id`.

**Validates: Requirements 11.3, 11.4**

### Property 12: Search Filters Pre-Registered Residents Correctly

*For any* search query string, the filtered results SHALL only include pre-registered residents whose display_name, unit_label, or phone contains the query as a case-insensitive substring.

**Validates: Requirements 10.3**

## Error Handling

### Edge Function Error Strategy

All Edge Functions follow a consistent error handling pattern:

| Layer | Strategy | Example |
|-------|----------|---------|
| Input validation | Return 400 with specific message | Missing fields, invalid phone format, short password |
| Authorization | Return 401/403 | Missing token, insufficient role |
| Business logic conflict | Return 409 | Email already exists |
| Database errors | Return 500 with generic message | Connection failures, constraint violations |
| Rollback failures | Log error, return 500 | Failed to delete auth user during rollback |

### Rollback Patterns

```
create-user:
  1. Create auth user → fail? return 400
  2. Create profile → fail? delete auth user, return 400
  3. Assign role → fail? delete profile + auth user, return 400

claim-account:
  1. Lookup pre-registered → not found? return 404
  2. Create auth user → already exists? return 409
  3. Create profile → fail? delete auth user, return 400
  4. Assign role → fail? log warning, continue (non-critical)
  5. Mark as claimed → fail? log warning, continue (auth user works)
```

### Admin Panel Error Handling

- Server Actions throw errors that are caught by the client component
- Errors are displayed in-context (inline error messages, not toast/snackbar for important errors)
- Network failures show a generic "Gagal menyimpan. Coba lagi." message
- Validation errors are shown per-field using react-hook-form + zod

### Mobile App Error Handling

- Network errors: Show "Tidak ada koneksi internet" with retry button
- Auth errors: Translate Supabase error messages to Indonesian
- Edge Function errors: Display the `error` field from JSON response
- Timeout: 15-second timeout on Edge Function calls, show retry option

### Error Message Mapping

| Scenario | Indonesian Message |
|----------|-------------------|
| Invalid phone format | "Format No HP tidak valid. Gunakan format 08xx (10-14 digit)" |
| Phone already registered | "No HP sudah terdaftar" |
| Phone used by another | "No HP sudah digunakan warga lain" |
| Password too short | "Password minimal 6 karakter" |
| Account already claimed | "Akun sudah pernah dibuat. Coba login dengan password Anda." |
| Phone not found | "No HP belum terdaftar. Hubungi admin RT Anda untuk didaftarkan." |
| Invalid credentials | "Password salah" |
| Rate limited | "Terlalu banyak percobaan. Tunggu 1 menit." |
| Generic server error | "Terjadi kesalahan. Coba lagi." |

## Testing Strategy

### Property-Based Testing

**Library**: [fast-check](https://github.com/dubzzz/fast-check) for TypeScript (Admin Panel + Edge Functions)

Property-based tests are appropriate for this feature because:
- Phone normalization is a pure function with a large input space
- Validation logic has clear universal properties
- The check-phone status determination is a pure mapping from state to output
- Multi-tenant isolation is a universal invariant

**Configuration**:
- Minimum 100 iterations per property test
- Each test tagged with: `Feature: onboarding-v2, Property {N}: {description}`

**Properties to implement**:
1. Phone normalization (idempotence, format correctness)
2. Phone uniqueness enforcement
3. Check-phone status determination logic
4. Bulk import validation (valid/invalid row classification)
5. Input validation (phone format, required fields)
6. Phone-to-email mapping consistency
7. Deletion guard (only unclaimed)
8. Search filtering correctness

### Unit Tests (Example-Based)

Focus on specific scenarios not covered by properties:
- Rollback behavior on failure (mock-based)
- Authorization checks (admin vs non-admin)
- Specific error messages and HTTP status codes
- UI component rendering (confirmation dialogs, form states)
- CSV template content

### Integration Tests

- End-to-end claim flow: pre-register → check-phone → claim → sign-in
- Password reset flow: reset → check-phone returns needs_reset → re-claim
- Bulk import with mixed valid/invalid rows
- Cross-tenant isolation verification with real RLS policies

### Test File Structure

```
admin-panel/src/test/
├── actions.test.ts              # Server action unit tests
├── phone-normalization.test.ts  # Property tests for normalization
├── bulk-import.test.ts          # Property tests for CSV validation
└── check-phone-logic.test.ts   # Property tests for status determination

tetangga_app/supabase/functions/
├── check-phone/index.test.ts    # Edge function tests
├── claim-account/index.test.ts  # Edge function tests
└── create-user/index.test.ts    # Edge function tests
```
