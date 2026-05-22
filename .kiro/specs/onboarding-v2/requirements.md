# Requirements Document

## Introduction

This document specifies the requirements for the "Onboarding Flow V2 — Admin-First Registration" feature for the Tetangga community management app. The feature implements an admin-first registration model where community leaders (Admin RT) pre-register residents, and residents activate their accounts on first login via the mobile app. This replaces the self-registration flow with a social trust model where no email verification is needed because the admin personally knows their residents.

The system spans three platforms: Supabase Edge Functions (backend), Next.js 14 Admin Panel (web), and Flutter Mobile App. It operates within a multi-tenant architecture where each community (RT/RW) is a separate tenant.

## Glossary

- **Platform_Admin**: A developer or system operator who creates tenants and the first admin user via the Admin Panel
- **Admin_RT**: A community leader (Ketua RT/Pengurus) who manages resident data through the Admin Panel or Mobile App
- **Warga**: A resident who uses the Flutter mobile app to access community features
- **Tenant**: A community instance (RT/RW) with isolated data scoped by tenant_id
- **Pre_Registered_Resident**: A resident record created by Admin_RT before the resident has activated their account
- **Admin_Panel**: The Next.js 14 web application used by Platform_Admin and Admin_RT
- **Mobile_App**: The Flutter application used by Warga
- **Create_User_Function**: The Supabase Edge Function that creates auth users with service_role privileges
- **Check_Phone_Function**: The Supabase Edge Function that checks phone number status during login
- **Claim_Account_Function**: The Supabase Edge Function that creates an auth user when a pre-registered resident sets their password
- **Phone_Number**: The primary identifier for Warga login, in format 08xx (10-14 digits)
- **Claimed_Status**: A boolean flag indicating whether a pre-registered resident has activated their account (set password)
- **CSV_Import**: Bulk upload of resident data via comma-separated values file

## Requirements

### Requirement 1: Tenant and First Admin Creation

**User Story:** As a Platform_Admin, I want to create a new tenant with its first admin user via the Create_User_Function, so that the community can begin onboarding residents.

#### Acceptance Criteria

1. WHEN the Platform_Admin submits tenant creation data (name, community_type, address) and first admin data (email, password, display_name, phone, unit_label), THE Create_User_Function SHALL create a tenant record, an auth user with email_confirm set to true, a profile with status "active" and has_claimed set to true, and a user_roles record with role "super_admin"
2. IF the Create_User_Function fails to create the profile after creating the auth user, THEN THE Create_User_Function SHALL delete the auth user and return an error response with HTTP status 400
3. IF the Create_User_Function fails to assign the role after creating the profile, THEN THE Create_User_Function SHALL delete the profile and auth user and return an error response with HTTP status 400
4. THE Create_User_Function SHALL verify that the caller has admin or platform_admin privileges before executing the creation
5. IF the caller does not have admin or platform_admin privileges, THEN THE Create_User_Function SHALL return an HTTP 403 response with message "Insufficient permissions"

### Requirement 2: Manual Resident Pre-Registration

**User Story:** As an Admin_RT, I want to manually add a resident's data (name, phone, unit, role), so that the resident can later activate their account on the Mobile_App.

#### Acceptance Criteria

1. WHEN the Admin_RT submits a resident form with display_name, phone, unit_label, and role_name, THE Admin_Panel SHALL create a record in the pre_registered_residents table with has_claimed set to false and created_by set to the Admin_RT user ID
2. THE Admin_Panel SHALL normalize the Phone_Number to 08xx format before storing (converting +62 or 62 prefixes to 0)
3. WHEN the Admin_RT submits a phone number that already exists in profiles or pre_registered_residents for the same tenant, THE Admin_Panel SHALL reject the submission and display an error message indicating the phone is already registered
4. THE Admin_Panel SHALL validate that the Phone_Number matches the pattern 08 followed by 8 to 12 digits
5. IF the Phone_Number format is invalid, THEN THE Admin_Panel SHALL display the error "Format No HP tidak valid. Gunakan format 08xx (10-14 digit)"
6. THE Admin_Panel SHALL require display_name, phone, and unit_label fields to be non-empty

### Requirement 3: Bulk CSV Import of Residents

**User Story:** As an Admin_RT, I want to upload a CSV file containing multiple residents' data, so that I can register many residents at once without manual entry.

#### Acceptance Criteria

1. WHEN the Admin_RT uploads a valid CSV file with columns (nama, no_rumah, no_hp, role), THE Admin_Panel SHALL parse the file and display a preview showing the number of residents to be added
2. WHEN the Admin_RT confirms the import, THE Admin_Panel SHALL insert all valid rows into the pre_registered_residents table with has_claimed set to false
3. THE Admin_Panel SHALL validate each row for: non-empty display_name, valid phone format (08xx, 10-14 digits), non-empty unit_label, and phone uniqueness within the tenant
4. WHEN a row fails validation, THE Admin_Panel SHALL skip that row, continue processing remaining rows, and include the failed row in an error summary with row number, phone, and error reason
5. THE Admin_Panel SHALL detect duplicate phone numbers within the same CSV file and report them as errors
6. THE Admin_Panel SHALL provide a downloadable CSV template with example data in the format: nama, no_rumah, no_hp, role
7. WHEN all rows are successfully imported, THE Admin_Panel SHALL display a success count and redirect to the residents page after 2 seconds

### Requirement 4: Phone Number Status Check (Mobile Login)

**User Story:** As a Warga, I want the Mobile_App to check my phone number status when I attempt to log in, so that I am directed to the correct flow (set password, login, or contact admin).

#### Acceptance Criteria

1. WHEN the Warga submits a Phone_Number, THE Check_Phone_Function SHALL normalize the number to 08xx format and look up the phone in both the profiles table and the pre_registered_residents table for the given tenant
2. WHEN the Phone_Number exists in pre_registered_residents with has_claimed set to false, THE Check_Phone_Function SHALL return status "unclaimed" with the resident's display_name and unit_label
3. WHEN the Phone_Number exists in profiles with has_claimed set to false, THE Check_Phone_Function SHALL return status "needs_reset" with the resident's display_name and unit_label
4. WHEN the Phone_Number exists in profiles with has_claimed set to true, THE Check_Phone_Function SHALL return status "active" with the resident's display_name and unit_label
5. WHEN the Phone_Number does not exist in either table for the given tenant, THE Check_Phone_Function SHALL return status "not_found"
6. WHEN the Mobile_App receives status "not_found", THE Mobile_App SHALL display the message "No HP belum terdaftar. Hubungi admin RT Anda untuk didaftarkan."

### Requirement 5: Account Claiming (First Login)

**User Story:** As a Warga whose data has been pre-registered by Admin_RT, I want to set my password on first login, so that I can activate my account and access the app.

#### Acceptance Criteria

1. WHEN the Mobile_App receives status "unclaimed" from the Check_Phone_Function, THE Mobile_App SHALL display a "Set Password" screen showing the resident's display_name and unit_label with password and confirm password fields
2. WHEN the Warga submits a valid password (minimum 6 characters), THE Claim_Account_Function SHALL create an auth user with email set to "{normalized_phone}@tetangga.app" and email_confirm set to true
3. WHEN the auth user is created successfully, THE Claim_Account_Function SHALL create a profile record with the pre-registered data, assign the role from the pre_registered record, and mark the pre_registered_residents record as claimed
4. IF the Claim_Account_Function fails to create the profile after creating the auth user, THEN THE Claim_Account_Function SHALL delete the auth user and return an error with HTTP status 400
5. WHEN the password is shorter than 6 characters, THE Claim_Account_Function SHALL return the error "Password minimal 6 karakter" with HTTP status 400
6. IF the auth user email already exists (account previously created), THEN THE Claim_Account_Function SHALL return the error "Akun sudah pernah dibuat. Coba login dengan password Anda." with HTTP status 409
7. WHEN account claiming succeeds, THE Claim_Account_Function SHALL return the user_id, email, display_name, and unit_label for the Mobile_App to proceed with sign-in

### Requirement 6: Normal Login (Returning Resident)

**User Story:** As a Warga who has already set my password, I want to log in with my phone number and password, so that I can access the app on subsequent visits.

#### Acceptance Criteria

1. WHEN the Mobile_App receives status "active" from the Check_Phone_Function, THE Mobile_App SHALL display the standard login form with Phone_Number pre-filled and a password field
2. WHEN the Warga submits phone and password, THE Mobile_App SHALL call Supabase signInWithPassword using the email format "{normalized_phone}@tetangga.app"
3. IF the sign-in fails due to invalid credentials, THEN THE Mobile_App SHALL display an error message indicating incorrect password
4. WHEN sign-in succeeds, THE Mobile_App SHALL store the session and navigate to the home screen

### Requirement 7: Admin Password Reset

**User Story:** As an Admin_RT, I want to reset a resident's password, so that a resident who forgot their password can set a new one on next login.

#### Acceptance Criteria

1. WHEN the Admin_RT triggers password reset for an active resident, THE Admin_Panel SHALL revoke the resident's active sessions and set the profile's has_claimed field to false
2. WHEN the resident's has_claimed is set to false, THE Check_Phone_Function SHALL return status "needs_reset" for that Phone_Number, directing the Mobile_App to show the "Set Password" screen
3. THE Admin_Panel SHALL display a confirmation dialog before executing the password reset, showing the resident's name and explaining the consequence

### Requirement 8: Admin Phone Number Change

**User Story:** As an Admin_RT, I want to change a pre-registered resident's phone number, so that I can correct data entry errors before the resident claims their account.

#### Acceptance Criteria

1. WHEN the Admin_RT submits a new Phone_Number for a pre-registered resident, THE Admin_Panel SHALL validate the new number format and check uniqueness within the tenant
2. IF the new Phone_Number is already used by another resident in the same tenant, THEN THE Admin_Panel SHALL display the error "No HP sudah digunakan warga lain"
3. WHEN validation passes, THE Admin_Panel SHALL update the phone field in the pre_registered_residents record

### Requirement 9: Delete Pre-Registered Resident

**User Story:** As an Admin_RT, I want to delete a pre-registered resident who has not yet claimed their account, so that I can remove incorrect entries.

#### Acceptance Criteria

1. WHEN the Admin_RT triggers deletion of a pre-registered resident with has_claimed set to false, THE Admin_Panel SHALL remove the record from the pre_registered_residents table
2. THE Admin_Panel SHALL display a confirmation dialog before executing the deletion, showing the resident's name and stating the record has not been claimed
3. THE Admin_Panel SHALL only allow deletion of records where has_claimed is false

### Requirement 10: Pre-Registered Residents Visibility

**User Story:** As an Admin_RT, I want to see a "Belum Klaim" tab showing all pre-registered residents who have not yet activated their accounts, so that I can track onboarding progress.

#### Acceptance Criteria

1. THE Admin_Panel SHALL display a "Belum Klaim" tab on the residents page showing the count of unclaimed pre-registered residents
2. WHEN the Admin_RT selects the "Belum Klaim" tab, THE Admin_Panel SHALL display a table with columns: Nama, Unit, No HP, Role, Didaftarkan (date), and Aksi
3. THE Admin_Panel SHALL support searching pre-registered residents by name, unit, or phone number
4. THE Admin_Panel SHALL display action buttons for each pre-registered resident: "Ubah No HP" and "Hapus"

### Requirement 11: Multi-Tenant Data Isolation

**User Story:** As a Platform_Admin, I want all resident data to be scoped by tenant_id, so that communities cannot access each other's data.

#### Acceptance Criteria

1. THE pre_registered_residents table SHALL enforce a unique constraint on (tenant_id, phone) where has_claimed is false
2. THE profiles table SHALL enforce a unique constraint on (tenant_id, phone)
3. THE pre_registered_residents table SHALL have Row Level Security policies that restrict access to admins within the same tenant
4. WHEN the Check_Phone_Function or Claim_Account_Function receives a request, THE function SHALL scope all database queries by the provided tenant_id

### Requirement 12: Phone Number Normalization

**User Story:** As a system operator, I want all phone numbers to be stored in a consistent 08xx format, so that duplicate detection and login matching work reliably.

#### Acceptance Criteria

1. WHEN a Phone_Number starting with "+62" is received, THE system SHALL convert it to "0" followed by the remaining digits after "+62"
2. WHEN a Phone_Number starting with "62" (without plus) is received, THE system SHALL convert it to "0" followed by the remaining digits after "62"
3. THE system SHALL remove all whitespace, hyphens, and parentheses from the Phone_Number before normalization
4. THE system SHALL apply normalization consistently across the Admin_Panel, Check_Phone_Function, and Claim_Account_Function

### Requirement 13: Session Management

**User Story:** As a Warga, I want my login session to persist for at least 30 days, so that I do not need to re-enter my password frequently.

#### Acceptance Criteria

1. THE Mobile_App SHALL configure Supabase auth with a refresh token lifetime of at least 30 days
2. WHEN the session token expires, THE Mobile_App SHALL use the refresh token to obtain a new session without requiring the Warga to re-enter credentials
3. IF the refresh token is invalid or expired, THEN THE Mobile_App SHALL redirect the Warga to the login screen
