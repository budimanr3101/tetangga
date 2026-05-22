# Implementation Plan: Onboarding V2 — Admin-First Registration

## Overview

This plan covers the remaining implementation work for the Admin-First Registration feature. The backend (database migration, Edge Functions) and admin panel core functionality are already complete. The remaining work focuses on: (1) fixing the admin panel UI rendering issue, (2) implementing the mobile app login flow in Flutter, and (3) adding property-based tests for correctness validation.

## Tasks

- [x] 1. Backend Infrastructure (COMPLETED)
  - [x] 1.1 Database migration with `pre_registered_residents` table, RLS policies, and `has_claimed` column on profiles
    - _Requirements: 11.1, 11.2, 11.3_
  - [x] 1.2 Edge Function `create-user` for admin user provisioning with rollback
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5_
  - [x] 1.3 Edge Function `check-phone` for phone status lookup
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5_
  - [x] 1.4 Edge Function `claim-account` for first-time account activation with rollback
    - _Requirements: 5.2, 5.3, 5.4, 5.5, 5.6, 5.7_

- [x] 2. Admin Panel Core Functionality (COMPLETED)
  - [x] 2.1 TypeScript types for `PreRegisteredResident` and updated `Profile` with `has_claimed`
    - _Requirements: 10.1, 10.2_
  - [x] 2.2 Server actions: `addResident`, `bulkAddResidents`, `deletePreRegistered`, `updatePreRegisteredPhone`, `resetResidentPassword`
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 7.1, 7.3, 8.1, 8.2, 8.3, 9.1, 9.2, 9.3_
  - [x] 2.3 Residents page with "Belum Klaim" tab, search, and action buttons
    - _Requirements: 10.1, 10.2, 10.3, 10.4_
  - [x] 2.4 "Tambah Warga" form (manual + bulk CSV import)
    - _Requirements: 2.1, 3.1, 3.6_

- [x] 3. Fix Admin Panel UI Rendering
  - [x] 3.1 Debug and fix the Tailwind CSS/layout issue causing the sidebar to not render correctly
    - Inspect `admin-panel/src/components/sidebar.tsx` and `admin-panel/src/app/(dashboard)/layout.tsx`
    - Verify Tailwind config includes all custom color tokens used (sidebar, sidebar-border, sidebar-hover, sidebar-muted, etc.)
    - Check `tailwind.config.ts` for missing theme extensions (bg-sidebar, shadow-sidebar, etc.)
    - Ensure `postcss.config.mjs` and `globals.css` are correctly configured
    - Test that the sidebar renders on both mobile (hamburger menu) and desktop (fixed left panel)
    - _Requirements: 10.1, 10.2, 10.4_

- [x] 4. Checkpoint - Admin Panel verified
  - Ensure the admin panel builds without errors and the sidebar renders correctly. Ask the user if questions arise.

- [x] 5. Mobile App — Auth Service Extensions
  - [x] 5.1 Create `CheckPhoneService` class in `lib/core/auth/`
    - Implement `checkPhone(String phone, String tenantId)` method
    - Call the `check-phone` Edge Function via Supabase Functions invoke
    - Return a `CheckPhoneResult` model with status, displayName, unitLabel
    - Include phone normalization (Dart `normalizePhone` function matching TypeScript logic)
    - Add 15-second timeout and error handling
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 12.1, 12.2, 12.3_

  - [x] 5.2 Create `ClaimAccountService` class in `lib/core/auth/`
    - Implement `claimAccount(String phone, String password, String tenantId)` method
    - Call the `claim-account` Edge Function via Supabase Functions invoke
    - Return a `ClaimAccountResult` model with userId, email, displayName, unitLabel
    - Handle error responses with Indonesian messages
    - Add 15-second timeout
    - _Requirements: 5.2, 5.3, 5.7_

  - [x] 5.3 Create Dart models `CheckPhoneResult` and `ClaimAccountResult` in `lib/core/auth/`
    - `CheckPhoneResult`: status (unclaimed/needs_reset/active/not_found), displayName?, unitLabel?
    - `ClaimAccountResult`: userId, email, displayName, unitLabel
    - Include `fromJson` factory constructors
    - _Requirements: 4.2, 4.3, 4.4, 5.7_

- [x] 6. Mobile App — Auth BLoC Updates
  - [x] 6.1 Add new auth events for the onboarding v2 flow
    - `CheckPhoneEvent(phone, tenantId)` — triggers phone status check
    - `ClaimAccountEvent(phone, password, tenantId)` — triggers account claiming
    - Add to `lib/core/auth/bloc/auth_event.dart`
    - _Requirements: 4.1, 5.1_

  - [x] 6.2 Add new auth states for the onboarding v2 flow
    - `AuthPhoneChecked(CheckPhoneResult result)` — phone status determined
    - `AuthClaimSuccess(ClaimAccountResult result)` — claim succeeded, ready for auto-login
    - Add to `lib/core/auth/bloc/auth_state.dart`
    - _Requirements: 4.2, 4.3, 4.4, 4.5, 5.7_

  - [x] 6.3 Implement event handlers in `AuthBloc`
    - `_onCheckPhone`: call `CheckPhoneService`, emit `AuthPhoneChecked`
    - `_onClaimAccount`: call `ClaimAccountService`, then auto sign-in with returned email+password, emit `AuthAuthenticated`
    - Handle errors with Indonesian messages, emit `AuthError`
    - Register handlers in `AuthBloc` constructor
    - _Requirements: 4.1, 5.1, 5.7, 6.2_

- [x] 7. Mobile App — Login Flow UI
  - [x] 7.1 Rewrite `LoginPage` to implement phone-first flow
    - Step 1: Phone input screen with "Masukkan No HP Anda" prompt
    - Phone field with `TextInputType.phone`, prefix icon, validation
    - "Lanjut" button triggers `CheckPhoneEvent`
    - Show loading state during check
    - On "not_found": display "No HP belum terdaftar. Hubungi admin RT Anda untuk didaftarkan."
    - On "active": show password field for normal login
    - On "unclaimed"/"needs_reset": navigate to Set Password screen
    - Keep biometric login support for returning users
    - Follow Tetangga design system (Inter font, teal primary, 8px radius buttons)
    - _Requirements: 4.6, 6.1, 6.3_

  - [x] 7.2 Create `SetPasswordPage` widget in `lib/shell/auth/`
    - Display welcome message: "Selamat datang, {displayName}!" and "Unit: {unitLabel}"
    - Password field + Confirm Password field
    - Validate: min 6 chars, passwords match
    - "Aktifkan Akun" button triggers `ClaimAccountEvent`
    - Show loading state during claim
    - On success: auto sign-in (BLoC handles this via `_onClaimAccount`)
    - Error handling: display Edge Function error messages in Indonesian
    - Follow Tetangga design system (48px button height, 8px radius, teal primary)
    - _Requirements: 5.1, 5.5, 6.2, 6.3_

  - [x] 7.3 Wire up navigation between login states
    - `AuthInitial` → show phone input (LoginPage)
    - `AuthPhoneChecked(active)` → show password field on same page
    - `AuthPhoneChecked(unclaimed/needs_reset)` → navigate to SetPasswordPage
    - `AuthPhoneChecked(not_found)` → show error message inline
    - `AuthClaimSuccess` → auto sign-in → `AuthAuthenticated` → navigate to home
    - `AuthAuthenticated` → navigate to home
    - Update `app.dart` or router to handle new states
    - _Requirements: 4.6, 5.1, 6.1, 6.4_

- [x] 8. Mobile App — Error Handling & Indonesian Messages
  - [x] 8.1 Create error message mapping utility in `lib/core/auth/`
    - Map Supabase auth errors to Indonesian messages
    - Map Edge Function error responses to user-friendly messages
    - Handle network timeout: "Tidak ada koneksi internet"
    - Handle rate limiting: "Terlalu banyak percobaan. Tunggu 1 menit."
    - Handle invalid credentials: "Password salah"
    - Handle generic errors: "Terjadi kesalahan. Coba lagi."
    - _Requirements: 4.6, 5.5, 5.6, 6.3_

- [x] 9. Checkpoint - Mobile app login flow functional
  - Ensure the Flutter app compiles without errors, the phone-first login flow is wired up, and all new services/BLoC states are integrated. Ask the user if questions arise.

- [ ] 10. Property-Based Tests — Phone Normalization & Validation
  - [ ]* 10.1 Write property test for phone normalization idempotence and correctness
    - **Property 1: Phone Normalization Idempotence and Correctness**
    - **Validates: Requirements 12.1, 12.2, 12.3, 12.4**
    - Use fast-check in `admin-panel/src/test/phone-normalization.test.ts`
    - Generate arbitrary phone strings with +62/62/08 prefixes, whitespace, hyphens, parentheses
    - Assert: normalized output matches `^08\d{8,12}$` for valid inputs
    - Assert: normalizing an already-normalized phone returns the same value (idempotence)
    - Minimum 100 iterations

  - [ ]* 10.2 Write property test for input validation rejection
    - **Property 8: Input Validation Rejects Invalid Data**
    - **Validates: Requirements 2.4, 2.6**
    - Use fast-check in `admin-panel/src/test/phone-normalization.test.ts`
    - Generate phone strings that DON'T match valid format after normalization
    - Assert: `isValidPhone` returns false for all invalid inputs
    - Generate empty/whitespace-only strings for display_name, phone, unit_label
    - Assert: validation rejects all empty/whitespace submissions

- [ ] 11. Property-Based Tests — Check-Phone Logic & Bulk Import
  - [ ]* 11.1 Write property test for check-phone status determination
    - **Property 3: Check-Phone Status Determination**
    - **Validates: Requirements 4.1, 4.2, 4.3, 4.4, 4.5**
    - Use fast-check in `admin-panel/src/test/check-phone-logic.test.ts`
    - Model the state space: phone exists in pre_registered (unclaimed), profiles (has_claimed=false), profiles (has_claimed=true), or neither
    - Assert: exactly one status is returned for each state combination
    - Assert: status mapping is deterministic and complete

  - [ ]* 11.2 Write property test for bulk import validation
    - **Property 6: Bulk Import Validation**
    - **Validates: Requirements 3.3, 3.4, 3.5**
    - Use fast-check in `admin-panel/src/test/bulk-import.test.ts`
    - Generate arrays of CSV rows with mix of valid/invalid data
    - Assert: valid rows are inserted, invalid rows appear in error summary
    - Assert: duplicate phones within file are detected
    - Assert: error summary includes row number, phone, and reason for each failure

  - [ ]* 11.3 Write property test for phone-to-email mapping consistency
    - **Property 9: Phone-to-Email Mapping Consistency**
    - **Validates: Requirements 6.2, 12.4**
    - Use fast-check in `admin-panel/src/test/phone-normalization.test.ts`
    - Generate valid phone numbers
    - Assert: mapping always produces `"{normalizePhone(phone)}@tetangga.app"`
    - Assert: mapping is deterministic (same input → same output)

- [~] 12. Final Checkpoint
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- Tasks 1 and 2 are already completed — marked as done for traceability
- The mobile app uses Flutter with BLoC state management (flutter_bloc package)
- The admin panel uses Next.js 14 with Server Actions and Vitest for testing
- Property tests use fast-check library (already available via vitest in admin-panel)
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation
- The admin panel UI fix (task 3) should be done first as it's a quick win
- The mobile app flow (tasks 5-8) is the main remaining work

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["3.1"] },
    { "id": 1, "tasks": ["5.1", "5.2", "5.3"] },
    { "id": 2, "tasks": ["6.1", "6.2"] },
    { "id": 3, "tasks": ["6.3", "8.1"] },
    { "id": 4, "tasks": ["7.1", "7.2"] },
    { "id": 5, "tasks": ["7.3"] },
    { "id": 6, "tasks": ["10.1", "10.2", "11.1", "11.2", "11.3"] }
  ]
}
```
