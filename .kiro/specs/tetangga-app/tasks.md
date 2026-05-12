# Implementation Plan: Tetangga App

## Overview

This plan implements the Tetangga App — a modular, multi-tenant community management platform built with Flutter and Supabase. Tasks are organized in build order: infrastructure first, then core platform services, then feature modules, and finally testing. Each task builds on previous steps to ensure no orphaned code.

## Tasks

- [x] 1. Project Setup & Infrastructure
  - [x] 1.1 Initialize Flutter project and configure dependencies
    - Create Flutter project with `flutter create tetangga_app`
    - Add dependencies to `pubspec.yaml`: `supabase_flutter`, `flutter_bloc`, `drift`, `sqlite3_flutter_libs`, `firebase_messaging`, `go_router`, `equatable`, `uuid`, `connectivity_plus`
    - Add dev dependencies: `bloc_test`, `mocktail`, `glados`, `build_runner`, `drift_dev`
    - Configure minimum SDK versions (iOS 13+, Android API 24+)
    - Set up directory structure: `lib/core/`, `lib/features/`, `lib/shell/`, `test/unit/`, `test/property/`, `test/integration/`
    - _Requirements: B2.1, J1.1_

  - [x] 1.2 Configure Supabase project and local development environment
    - Initialize Supabase project with `supabase init`
    - Configure `supabase/config.toml` for local development
    - Set up environment configuration (`.env` for Supabase URL, anon key)
    - Create `lib/core/config/env_config.dart` for environment variable access
    - _Requirements: I4.1_

  - [x] 1.3 Configure Firebase Cloud Messaging
    - Add `firebase_core` and `firebase_messaging` to the project
    - Create `lib/core/notifications/fcm_config.dart` for FCM initialization
    - Set up platform-specific configuration (iOS entitlements, Android manifest)
    - _Requirements: D1.1_

- [-] 2. Core Platform — Database Schema & RLS
  - [x] 2.1 Create core platform database tables
    - Write Supabase migration for `tenants`, `profiles`, `user_roles`, `role_definitions`, `module_catalog`, `device_tokens`, `notification_preferences`, `event_log`, `platform_admins` tables
    - Include all constraints, indexes, and default values as specified in the design
    - _Requirements: A1.1, A2.1, C2.1, L1.1, L1.2_

  - [x] 2.2 Create Papan Warga module tables
    - Write migration for `papan_warga_posts`, `papan_warga_comments`, and `papan_warga_tags` tables
    - Remove hardcoded tag CHECK constraint from `papan_warga_posts` — tag validation is application-level against `papan_warga_tags`
    - Include `content_or_images` CHECK constraint
    - Create indexes: `idx_posts_tenant_created`, `idx_posts_tenant_tag`, `idx_posts_content_search` (GIN with Indonesian text search), `idx_comments_post`, `idx_tags_tenant_active`
    - _Requirements: F1.1, F1.2, F3.1, M1.4, M3.1_

  - [x] 2.3 Create Pengumuman module tables
    - Write migration for `pengumuman_announcements` and `pengumuman_read_receipts` tables
    - Include priority CHECK constraint and unique constraint on read receipts
    - Create indexes: `idx_announcements_tenant_pinned`, `idx_read_receipts_announcement`
    - _Requirements: G1.1, G3.1_

  - [x] 2.4 Create Iuran module tables
    - Write migration for `iuran_categories`, `iuran_payments`, `iuran_billing_periods`, `iuran_reminder_config`, `iuran_expenditure_categories`, `iuran_expenditures` tables
    - Include unique constraints for payment deduplication and billing period uniqueness
    - Create indexes: `idx_payments_tenant_resident`, `idx_payments_tenant_category_period`, `idx_categories_tenant`, `idx_expenditures_tenant`, `idx_expenditures_tenant_category`, `idx_expenditure_categories_tenant`
    - _Requirements: H1.1, H2.2, N1.1, N2.1_

  - [x] 2.5 Implement RLS policies and helper functions
    - Create `get_tenant_id()` helper function extracting tenant_id from JWT claims
    - Create `has_role(required_role TEXT)` helper function
    - Create `is_platform_admin()` helper function
    - Enable RLS on all tables (including new tables: `papan_warga_tags`, `iuran_expenditures`, `iuran_expenditure_categories`, `account_transfer_log`)
    - Implement SELECT/INSERT/UPDATE/DELETE policies for profiles, user_roles, posts, comments, announcements, read_receipts, iuran_categories, iuran_payments, expenditures, tags, transfer_log
    - Implement platform admin policies for tenant management (bypass tenant scoping)
    - _Requirements: A1.1, A1.2, A1.3, A1.4, I4.2, L1.4, N1.3, O2.1_

  - [x] 2.6 Create account transfer audit log table
    - Write migration for `account_transfer_log` table
    - Create index: `idx_transfer_log_tenant`
    - _Requirements: O2.1, O2.3_

  - [ ] 2.7 Write property test for tenant data isolation (Property 1)
    - **Property 1: Tenant Data Isolation**
    - Generate random tenant pairs and data rows, assert query results are scoped to session tenant
    - **Validates: Requirements A1.1, A1.2, A1.3, A1.4, I4.2**

- [-] 3. Core Platform — Authentication & Tenant Association
  - [x] 3.1 Implement AuthService with credential-based login
    - Create `lib/core/auth/auth_service.dart` with dual auth methods: phone+password sign-in AND username+password sign-in using Supabase Auth (no OTP)
    - Create `lib/core/auth/auth_context.dart` implementing the `AuthContext` class from design (userId, tenantId, displayName, unit, roles, permissions)
    - Implement JWT custom claims update after login (tenant_id, roles)
    - Create Supabase Edge Function `set-claims` to update JWT app_metadata with tenant_id and roles
    - _Requirements: C1.1, C1.2, C1.3_

  - [x] 3.2 Implement AuthBloc for state management
    - Create `lib/core/auth/auth_bloc.dart` with states: `AuthInitial`, `AuthLoading`, `AuthAuthenticated`, `AuthPending`, `AuthError`
    - Handle events: `LoginWithPhoneEvent`, `LoginWithUsernameEvent`, `RegisterEvent`, `LogoutEvent`, `CheckSessionEvent`
    - Integrate with AuthService for Supabase Auth operations
    - _Requirements: C1.1, C1.2_

  - [x] 3.3 Implement onboarding flow
    - Create `lib/core/auth/onboarding/` with screens: registration (choose phone+password or username+password, set credentials), tenant selection (invite code), profile setup (name, unit)
    - Implement tenant join logic: validate invite code, create profile with `status: 'pending'`, assign default resident role
    - Handle admin approval flow: show pending screen if `require_admin_approval` is true in tenant settings
    - Limit onboarding to 4 screens maximum
    - _Requirements: C3.1, C3.2, C3.3, C3.4_

  - [ ] 3.4 Write property test for auth context completeness (Property 7)
    - **Property 7: Auth Context Completeness**
    - Generate random authenticated users with profiles, assert AuthContext contains all required fields
    - **Validates: Requirements B3.2, C1.2, C1.3**

- [ ] 4. Checkpoint — Core infrastructure verified
  - Ensure all migrations run successfully against local Supabase
  - Ensure auth flow compiles and basic BLoC tests pass
  - Ask the user if questions arise

- [-] 5. Core Platform — Services
  - [x] 5.1 Implement TenantConfig and terminology resolver
    - Create `lib/core/tenant/tenant_config.dart` with TenantConfig model (branding, terminology, active_module_ids, structural_hierarchy, roles)
    - Create `lib/core/tenant/terminology_resolver.dart` that maps generic terms to tenant-specific terms, returning the generic term unchanged if no mapping exists
    - Implement TenantConfig loading from Supabase and caching in drift local database
    - _Requirements: A2.1, A2.2, A2.3, A2.4, A3.1, A3.2, A3.3_

  - [ ] 5.2 Write property tests for tenant config and terminology (Properties 2, 3)
    - **Property 2: Tenant Config Completeness** — Generate random community types, assert all required fields present
    - **Property 3: Terminology Resolution** — Generate random term mappings and lookups, assert correct resolution or passthrough
    - **Validates: Requirements A2.1, A2.2, A2.4, A3.2, A3.3, E1.3**

  - [x] 5.3 Implement EventBus
    - Create `lib/core/events/event_bus.dart` implementing the `EventBus` interface from design
    - Implement in-process Dart Stream-based publish/subscribe
    - Implement fault tolerance: subscriber exceptions are caught, logged, and do not block other subscribers
    - Create `lib/core/events/app_event.dart` with base `AppEvent` class and concrete event types (PostCreatedEvent, AnnouncementPublishedEvent, PaymentRecordedEvent)
    - _Requirements: B2.4, J2.1, J2.2, J2.3, J2.4_

  - [ ] 5.4 Write property test for event bus delivery (Property 26)
    - **Property 26: Event Bus Delivery and Fault Tolerance**
    - Generate random events and subscriber sets (some throwing), assert all non-failing subscribers receive events
    - **Validates: Requirements J2.1, J2.2, J2.3, J2.4**

  - [x] 5.5 Implement NotificationService
    - Create `lib/core/notifications/notification_service.dart` implementing the `NotificationService` interface
    - Implement `sendToUser`, `sendToRole`, `broadcast` methods
    - Create Supabase Edge Function `send-notification` that dispatches via FCM
    - Implement recipient resolution: filter by tenant, respect notification preferences, bypass for emergency
    - Implement invalid token handling: remove expired tokens, continue batch on individual failures
    - _Requirements: D1.1, D1.2, D1.3, D1.4, D2.1, D2.2, D2.3_

  - [ ] 5.6 Write property tests for notification engine (Properties 10, 11)
    - **Property 10: Notification Recipient Resolution** — Generate random user sets with preferences and scopes, assert correct filtering
    - **Property 11: Invalid Token Resilience** — Generate batches with invalid tokens, assert batch completes and invalid tokens removed
    - **Validates: Requirements D1.2, D1.3, D1.4, D2.2, D2.3**

  - [x] 5.7 Implement StorageService
    - Create `lib/core/storage/storage_service.dart` implementing the `StorageService` interface
    - Implement `upload`, `getSignedUrl`, `delete` methods wrapping Supabase Storage
    - Configure storage buckets for post images, announcement attachments, payment proofs, avatars
    - Implement file size validation (max 5MB for images)
    - _Requirements: B3.1, F1.2_

  - [x] 5.8 Implement OfflineQueue
    - Create `lib/core/offline/offline_queue.dart` implementing the `OfflineQueue` interface
    - Create `lib/core/offline/queued_operation.dart` with drift table schema for persisting operations
    - Implement `enqueue`, `getPending` (ordered by createdAt), `flush` (process in FIFO order), `remove`
    - Implement retry logic: 3 retries with exponential backoff for retryable errors, mark as failed for non-retryable
    - Integrate with `connectivity_plus` to trigger flush on connectivity restore
    - _Requirements: I1.1, I1.2, I1.3_

  - [ ] 5.9 Write property test for offline queue ordering (Property 25)
    - **Property 25: Offline Queue Order Preservation**
    - Generate random sequences of queued operations, assert FIFO processing order on flush
    - **Validates: Requirements I1.2**

  - [x] 5.10 Implement InputSanitizer
    - Create `lib/core/security/input_sanitizer.dart`
    - Implement sanitization: strip HTML tags, escape script injections, neutralize SQL injection patterns
    - Apply sanitizer to all user-generated content before storage (posts, comments, announcements, category names)
    - _Requirements: I4.4_

  - [ ] 5.11 Write property test for input sanitization (Property 27)
    - **Property 27: Input Sanitization**
    - Generate random strings with injection patterns (HTML, script, SQL), assert dangerous content neutralized
    - **Validates: Requirements I4.4**

- [-] 6. Core Platform — Module System
  - [x] 6.1 Implement FeatureModule interface and ModuleRegistry
    - Create `lib/core/modules/feature_module.dart` with the abstract `FeatureModule` class from design
    - Create `lib/core/modules/module_permission.dart` and `lib/core/modules/notification_type.dart`
    - Create `lib/core/modules/module_registry.dart` implementing compile-time registration, runtime activation with dependency validation
    - Create `lib/core/modules/core_services.dart` implementing the `CoreServices` interface that bundles all services
    - _Requirements: B1.1, B1.2, B1.3, B1.4, B2.2, J1.1, J1.2_

  - [ ] 6.2 Write property tests for module system (Properties 4, 6)
    - **Property 4: Module Dependency Validation** — Generate random dependency graphs, assert activation success/failure matches deps
    - **Property 6: Module Interface Compliance** — Verify all registered modules provide non-null required fields, initialize/dispose don't throw
    - **Validates: Requirements B1.4, B2.2, B1.1**

  - [x] 6.3 Implement role-based access control
    - Create `lib/core/auth/rbac_service.dart` with permission checking logic
    - Implement `hasPermission(permissionId)` and `hasRole(role)` methods
    - Implement super_admin invariant: reject removal of last super_admin
    - Integrate with AuthContext for runtime permission checks
    - _Requirements: C2.1, C2.2, C2.3, C2.4_

  - [ ] 6.4 Write property tests for RBAC (Properties 8, 9)
    - **Property 8: Role Permission Enforcement** — Generate random role-permission matrices and actions, assert correct allow/deny
    - **Property 9: Super Admin Invariant** — Generate random role removal sequences, assert at least one super_admin remains
    - **Validates: Requirements C2.3, C2.4**

- [-] 7. Core Platform — UI Shell
  - [x] 7.1 Implement theming and branding
    - Create `lib/shell/theme/app_theme.dart` that generates ThemeData from TenantConfig branding (primary color, secondary color)
    - Create `lib/shell/branding/branding_widget.dart` displaying tenant logo and community name
    - Implement dynamic theme switching when tenant config loads
    - _Requirements: E1.1, E1.2_

  - [x] 7.2 Implement dynamic navigation shell
    - Create `lib/shell/navigation/app_shell.dart` with Scaffold, bottom navigation bar, and overflow menu
    - Query ModuleRegistry for active modules and build navigation items dynamically
    - Implement max 5 items in bottom nav with overflow menu for additional modules
    - Use `go_router` for module routing with each module's `routePath`
    - Apply tenant terminology to navigation labels
    - _Requirements: E2.1, E2.2, E2.3, E1.3_

  - [ ] 7.3 Write property test for navigation composition (Property 5)
    - **Property 5: Module Activation Reflects in Navigation**
    - Generate random active module sets (1-15), assert correct bottom nav / overflow split
    - **Validates: Requirements E2.1, E2.2, E2.3**

- [ ] 8. Checkpoint — Core platform complete
  - Ensure ModuleRegistry activates/deactivates modules correctly
  - Ensure UI Shell renders with dynamic navigation
  - Ensure all core services are wired through CoreServices
  - Ask the user if questions arise

- [-] 9. Feature Module: Papan Warga (Community Board)
  - [x] 9.1 Implement PapanWargaModule class
    - Create `lib/features/papan_warga/papan_warga_module.dart` implementing `FeatureModule`
    - Define moduleId: `'papan_warga'`, permissions (create_post, delete_post, delete_comment), notification types (new_comment)
    - Implement `initialize()` to register BLoCs and `dispose()` to clean up
    - _Requirements: B2.2, J1.2_

  - [x] 9.2 Implement post creation with validation
    - Create `lib/features/papan_warga/data/post_repository.dart` for Supabase CRUD operations
    - Create `lib/features/papan_warga/domain/post_validator.dart` enforcing: content or images required, max 3 images, max 5MB each, valid tag (validated against tenant's Tag_Config)
    - Create `lib/features/papan_warga/bloc/create_post_bloc.dart` handling online insert and offline queue fallback
    - Apply input sanitization to post content before storage
    - Publish `PostCreatedEvent` on successful creation
    - _Requirements: F1.1, F1.2, F1.3, F1.4, I1.2, M3.1, M3.2_

  - [ ] 9.3 Write property test for post validation (Property 12)
    - **Property 12: Post Validation and Round-Trip**
    - Generate random post content (text/images/empty combinations), assert correct accept/reject
    - **Validates: Requirements F1.1, F1.2, F1.3, F1.4**

  - [x] 9.4 Implement timeline display with pagination
    - Create `lib/features/papan_warga/bloc/timeline_bloc.dart` with infinite scroll pagination (20 posts per page)
    - Create `lib/features/papan_warga/ui/timeline_page.dart` displaying posts in reverse chronological order
    - Display each post with: author name, unit, relative timestamp, content, images, tag, comment count
    - Implement pull-to-refresh and load-more triggers
    - _Requirements: F2.1, F2.2, F2.3_

  - [ ] 9.5 Write property test for timeline ordering (Property 13)
    - **Property 13: Timeline Ordering**
    - Generate random posts with timestamps, assert strictly descending order
    - **Validates: Requirements F2.1**

  - [x] 9.6 Implement search and tag filtering
    - Create `lib/features/papan_warga/bloc/search_bloc.dart` with combined text search and tag filter
    - Implement full-text search using PostgreSQL `to_tsvector('indonesian', ...)` via Supabase RPC
    - Support simultaneous search query + tag filter
    - _Requirements: F3.1, F3.2, F3.3_

  - [ ] 9.7 Write property test for search and filter (Property 14)
    - **Property 14: Search and Filter Correctness**
    - Generate random posts, queries, and tags, assert results satisfy both criteria simultaneously
    - **Validates: Requirements F3.1, F3.2, F3.3**

  - [x] 9.8 Implement comments and post interaction
    - Create `lib/features/papan_warga/data/comment_repository.dart` for comment CRUD
    - Create `lib/features/papan_warga/bloc/comment_bloc.dart` for adding/deleting comments
    - Implement comment deletion authorization: post author OR admin/super_admin only
    - Trigger notification to post author on new comment via NotificationService
    - Update `comment_count` on the post record
    - _Requirements: F4.1, F4.2, F4.3_

  - [ ] 9.9 Write property test for comment deletion authorization (Property 15)
    - **Property 15: Comment Deletion Authorization**
    - Generate random users with roles attempting deletion, assert correct allow/deny
    - **Validates: Requirements F4.3**

- [-] 10. Feature Module: Pengumuman Resmi (Official Announcements)
  - [x] 10.1 Implement PengumumanModule class
    - Create `lib/features/pengumuman/pengumuman_module.dart` implementing `FeatureModule`
    - Define moduleId: `'pengumuman'`, permissions (create_announcement, pin_announcement, delete_announcement), notification types (new_announcement, urgent_announcement)
    - _Requirements: B2.2, J1.2_

  - [x] 10.2 Implement announcement creation with authorization
    - Create `lib/features/pengumuman/data/announcement_repository.dart` for Supabase CRUD
    - Create `lib/features/pengumuman/bloc/create_announcement_bloc.dart`
    - Enforce admin/super_admin role check before creation
    - Support title, body, attachments (PDF, images), priority (normal, important, urgent)
    - Trigger push notification for important/urgent announcements to all tenant residents
    - Publish `AnnouncementPublishedEvent`
    - _Requirements: G1.1, G1.2, G1.3_

  - [ ] 10.3 Write property test for announcement authorization (Property 17)
    - **Property 17: Announcement Creation Authorization**
    - Generate random users with various roles attempting creation, assert only admin/super_admin succeed
    - **Validates: Requirements G1.2**

  - [x] 10.4 Implement announcement list with pinning and priority display
    - Create `lib/features/pengumuman/bloc/announcement_list_bloc.dart` with ordering: pinned first, then by created_at descending
    - Create `lib/features/pengumuman/ui/announcement_list_page.dart` with visual priority distinction (color coding/badges)
    - Implement pin/unpin toggle for admins
    - Display unread indicator for announcements not yet opened by current user
    - _Requirements: G2.1, G2.2, G2.3, G2.4_

  - [ ] 10.5 Write property test for announcement ordering (Property 16)
    - **Property 16: Announcement Ordering with Pinning**
    - Generate random announcements (pinned/unpinned) with timestamps, assert pinned first then chronological
    - **Validates: Requirements G2.1, G2.2**

  - [x] 10.6 Implement read tracking and reach analytics
    - Create `lib/features/pengumuman/data/read_receipt_repository.dart`
    - Record read receipt when resident opens an announcement (unique per user per announcement)
    - Create `lib/features/pengumuman/bloc/read_tracking_bloc.dart` computing read_count, percentage, unread list
    - Display read count/percentage to admins; show unread resident list on demand
    - _Requirements: G3.1, G3.2, G3.3_

  - [ ] 10.7 Write property test for read tracking (Property 18)
    - **Property 18: Read Tracking Correctness**
    - Generate random announcements with N recipients and R readers, assert correct count, percentage, and unread list
    - **Validates: Requirements G3.1, G3.2, G3.3, G2.4**

- [ ] 11. Checkpoint — Community board and announcements complete
  - Ensure Papan Warga posts, comments, search work end-to-end
  - Ensure Pengumuman creation, pinning, read tracking work
  - Ensure notifications fire for comments and urgent announcements
  - Ask the user if questions arise

- [-] 12. Feature Module: Iuran (Dues Dashboard)
  - [x] 12.1 Implement IuranModule class
    - Create `lib/features/iuran/iuran_module.dart` implementing `FeatureModule`
    - Define moduleId: `'iuran'`, permissions (manage_categories, record_payment, view_all_payments, send_reminder), notification types (payment_reminder)
    - _Requirements: B2.2, J1.2_

  - [x] 12.2 Implement dues category management
    - Create `lib/features/iuran/data/category_repository.dart` for CRUD on `iuran_categories`
    - Create `lib/features/iuran/bloc/category_bloc.dart` for admin category management
    - Support: name, amount, frequency (monthly/quarterly/annual/one-time), description, unit_type_amounts
    - Ensure modifications apply to future periods only (historical immutability)
    - _Requirements: H1.1, H1.2, H1.3, H1.4_

  - [ ] 12.3 Write property test for historical payment immutability (Property 21)
    - **Property 21: Historical Payment Immutability**
    - Generate category modifications, assert existing payment records retain original values
    - **Validates: Requirements H1.3**

  - [x] 12.4 Implement payment recording
    - Create `lib/features/iuran/data/payment_repository.dart` for payment CRUD
    - Create `lib/features/iuran/bloc/record_payment_bloc.dart` for admin payment recording
    - Enforce admin/super_admin role for recording
    - Validate uniqueness: reject duplicate (tenant_id, resident_id, category_id, period_start)
    - Support proof image upload via StorageService
    - Support bulk payment recording (multiple residents at once)
    - Publish `PaymentRecordedEvent` on success
    - _Requirements: H2.1, H2.2, H2.3, H2.4_

  - [ ] 12.5 Write property tests for payment (Properties 19, 20)
    - **Property 19: Payment Uniqueness Constraint** — Generate duplicate payment attempts, assert rejection
    - **Property 20: Payment Status Transition** — Generate successful payments, assert status transitions and required fields
    - **Validates: Requirements H2.1, H2.2, H2.3**

  - [x] 12.6 Implement resident payment visibility
    - Create `lib/features/iuran/bloc/my_payments_bloc.dart` showing only the current user's payments
    - Display summary: total outstanding balance, next due date, status per category for current period
    - Display payment history with date, amount, category, period
    - Enforce data isolation: residents see only their own data
    - _Requirements: H3.1, H3.2, H3.3_

  - [x] 12.7 Implement community payment dashboard
    - Create `lib/features/iuran/bloc/community_dashboard_bloc.dart`
    - For residents: show aggregate statistics only (total collected vs expected, compliance percentage)
    - For admins: additionally show per-unit payment matrix (paid/unpaid per unit per period)
    - Ensure no individual resident identifiers exposed in community view for non-admins
    - _Requirements: H4.1, H4.2, H4.3_

  - [ ] 12.8 Write property tests for payment visibility (Properties 22, 23)
    - **Property 22: Payment Visibility Isolation** — Generate random payments and user roles, assert correct data scoping
    - **Property 23: Payment Summary Computation** — Generate payment records, assert correct outstanding balance calculation
    - **Validates: Requirements H3.1, H3.3, H4.1, H4.2, H4.3**

  - [x] 12.9 Implement payment reminders
    - Create `lib/features/iuran/bloc/reminder_bloc.dart` for manual and automated reminders
    - Implement manual reminder: admin triggers for a category/period, notify only unpaid residents
    - Implement automated monthly reminder: Edge Function triggered by cron on configurable day
    - Include outstanding amount and category name in notification text
    - _Requirements: H5.1, H5.2, H5.3_

  - [ ] 12.10 Write property test for reminder targeting (Property 24)
    - **Property 24: Reminder Recipient Targeting**
    - Generate random payment statuses, assert reminders sent only to unpaid residents with correct text
    - **Validates: Requirements H5.1, H5.3**

  - [x] 12.11 Implement expenditure category management
    - Create `lib/features/iuran/data/expenditure_category_repository.dart` for CRUD on `iuran_expenditure_categories`
    - Create `lib/features/iuran/bloc/expenditure_category_bloc.dart` for admin category management
    - Support: name, description, active/inactive status
    - Enforce admin/super_admin role for management
    - _Requirements: N2.1, N2.2, N2.3_

  - [x] 12.12 Implement expenditure logging
    - Create `lib/features/iuran/data/expenditure_repository.dart` for expenditure CRUD
    - Create `lib/features/iuran/bloc/expenditure_bloc.dart` for admin expenditure recording
    - Enforce admin/super_admin role for logging
    - Support: description, amount, category, date, optional proof image upload
    - _Requirements: N1.1, N1.2, N1.3, N1.4_

  - [x] 12.13 Implement balance calculation and expenditure display
    - Create `lib/features/iuran/bloc/balance_bloc.dart` computing total collected - total spent = remaining
    - Display balance summary on community payment dashboard (visible to all residents)
    - Display expenditure history list with filtering by category and date range
    - Display monthly expenditure summary grouped by category
    - _Requirements: N3.1, N3.2, N3.3, N4.1, N4.2, N4.3_

  - [ ] 12.14 Write property test for expenditure balance calculation (Property 29)
    - **Property 29: Expenditure Balance Calculation**
    - Generate random payment and expenditure records, assert balance = total collected - total spent regardless of order
    - **Validates: Requirements N3.1, N3.2, N3.3**

  - [ ] 12.15 Write property test for expenditure visibility (Property 33)
    - **Property 33: Expenditure Visibility**
    - Generate random expenditures and user roles, assert all residents can view but only admins can create
    - **Validates: Requirements N4.1, N1.3**

- [ ] 13. Checkpoint — All feature modules complete
  - Ensure Iuran category management, payment recording, dashboard work
  - Ensure payment visibility isolation is enforced
  - Ensure reminders target correct recipients
  - Ask the user if questions arise

- [-] 14. Integration Wiring & Final Assembly
  - [x] 14.1 Wire all modules into ModuleRegistry
    - Register PapanWargaModule, PengumumanModule, IuranModule in `lib/main.dart`
    - Initialize CoreServices with all service implementations
    - Implement app startup sequence: auth check → load tenant config → activate modules → render shell
    - _Requirements: B1.1, B1.2, J1.3_

  - [x] 14.2 Implement Supabase Realtime subscriptions
    - Create `lib/core/realtime/realtime_service.dart` subscribing to relevant table changes
    - Wire realtime updates to EventBus for cross-device sync (new posts, announcements, payments)
    - Scope subscriptions to current tenant
    - _Requirements: J2.1, J2.2_

  - [x] 14.3 Implement secure token storage
    - Create `lib/core/auth/secure_storage.dart` using `flutter_secure_storage` for auth tokens
    - Store Supabase session tokens in platform-native secure storage (Keychain/Keystore)
    - _Requirements: I4.3_

  - [ ] 14.4 Write integration tests for RLS policies
    - Test cross-tenant data access is blocked for all tables
    - Test role-based access (admin vs resident) for protected operations
    - Test RLS with actual Supabase local instance
    - _Requirements: A1.1, A1.2, A1.3, A1.4, I4.2_

  - [ ] 14.5 Write integration tests for auth flow
    - Test login (phone+password and username+password) → session establishment → JWT claims
    - Test onboarding flow: invite code validation → profile creation → pending state
    - Test session refresh and expiry handling
    - _Requirements: C1.1, C1.2, C1.3, C1.4_

  - [ ] 14.6 Write integration tests for offline sync
    - Test offline queue: enqueue during offline → flush on reconnect → verify order
    - Test conflict handling: queued write conflicts with server state
    - Test failed operation notification to user
    - _Requirements: I1.1, I1.2, I1.3_

- [ ] 15. Final Checkpoint — All components integrated
  - Ensure app starts, authenticates, loads tenant config, and renders modules
  - Ensure all property tests pass
  - Ensure integration tests pass against local Supabase
  - Ask the user if questions arise

- [-] 16. Configurable Tags Implementation
  - [x] 16.1 Implement TagConfigService
    - Create `lib/features/papan_warga/data/tag_config_service.dart` implementing the `TagConfigService` interface
    - Implement `getActiveTags()` querying `papan_warga_tags` table filtered by tenant and is_active
    - Implement `isValidTag(tagName)` checking against active tags
    - Implement admin operations: `addTag`, `deactivateTag`, `reorderTags`
    - Cache active tags locally in drift for offline access
    - _Requirements: M1.1, M1.2, M1.3, M3.1, M3.2, M3.3_

  - [x] 16.2 Implement default tag seeding
    - Create Supabase Edge Function or migration seed script for default tags per community type
    - Cluster defaults: "info", "jual-beli", "kehilangan", "diskusi", "keamanan"
    - Apartment defaults: "info", "jual-beli", "kehilangan", "diskusi", "fasilitas", "parkir"
    - Kampung defaults: "info", "jual-beli", "kehilangan", "diskusi", "gotong-royong"
    - Integrate seeding into tenant creation flow
    - _Requirements: M2.1, M2.2_

  - [x] 16.3 Update post creation to use configurable tags
    - Modify `post_validator.dart` to validate tags against `TagConfigService.isValidTag()` instead of hardcoded list
    - Update post creation UI to fetch tag options from `TagConfigService.getActiveTags()`
    - Update search/filter UI to display only active tags from config
    - _Requirements: M3.1, M3.2, M3.3_

  - [ ] 16.4 Write property test for configurable tag validation (Property 28)
    - **Property 28: Configurable Tag Validation**
    - Generate random tag configs and post submissions, assert correct accept/reject based on active tags
    - **Validates: Requirements M1.1, M1.3, M3.1, M3.2**

  - [ ] 16.5 Write property test for default tag seeding (Property 32)
    - **Property 32: Default Tag Seeding by Community Type**
    - Generate random community types, assert correct default tags are seeded
    - **Validates: Requirements M2.1**

- [-] 17. Account Transfer Implementation
  - [x] 17.1 Implement AccountTransferService
    - Create `lib/core/auth/account_transfer_service.dart` implementing the `AccountTransferService` interface
    - Implement `transferAccount()`: update phone in Supabase Auth, revoke all sessions, update profile, log audit entry
    - Implement phone masking for audit log (e.g., '+62***1234')
    - Enforce admin/super_admin role check
    - _Requirements: O1.1, O1.2, O1.3, O1.4, O1.5_

  - [x] 17.2 Implement transfer audit log
    - Create `lib/core/auth/transfer_log_repository.dart` for audit log CRUD
    - Implement `getTransferLog()` for super_admin viewing
    - Ensure audit logs are retained indefinitely (no TTL/cleanup)
    - _Requirements: O2.1, O2.2, O2.3_

  - [ ] 17.3 Write property test for account transfer (Property 30)
    - **Property 30: Account Transfer Session Invalidation**
    - Generate random transfer operations, assert old sessions invalidated and profile data preserved
    - **Validates: Requirements O1.3, O1.4, O1.5**

- [-] 18. Tenant Creation & Platform Admin
  - [x] 18.1 Implement platform super admin logic
    - Create `lib/core/auth/platform_admin_service.dart` with `isPlatformAdmin()` check
    - Create Supabase Edge Function `check-platform-admin` for server-side verification
    - Implement platform admin JWT claims or database lookup
    - _Requirements: L1.1, L1.2, L1.4_

  - [x] 18.2 Implement tenant creation service
    - Create `lib/core/tenant/tenant_creation_service.dart` with full tenant provisioning logic
    - Implement: create tenant record, generate unique invite code, seed default roles, seed default tags (by community type), seed default expenditure categories, create initial admin profile
    - Implement default module activation (all Phase 1 modules)
    - _Requirements: L2.1, L2.2, L2.3, L2.4, L2.5_

  - [x] 18.3 Implement invite code management
    - Create `lib/core/tenant/invite_code_service.dart` for invite code operations
    - Implement: regenerate code (ensure uniqueness), disable/enable code
    - Validate invite codes during resident onboarding
    - _Requirements: L3.1, L3.2, L3.3, L3.4_

  - [ ] 18.4 Write property test for platform admin isolation (Property 31)
    - **Property 31: Platform Admin Tenant Isolation Override**
    - Generate random platform admin and regular user queries, assert correct scoping behavior
    - **Validates: Requirements L1.2, L1.4**

- [ ] 19. Checkpoint — New features complete
  - Ensure configurable tags work end-to-end (admin config → post creation → filtering)
  - Ensure account transfer invalidates old sessions
  - Ensure tenant creation seeds all defaults correctly
  - Ensure expenditure tracking calculates balance correctly
  - Ask the user if questions arise

- [-] 20. Admin Panel — Project Setup
  - [x] 20.1 Initialize Next.js admin panel project
    - Create `admin-panel/` directory at project root
    - Initialize Next.js 14 project with App Router, TypeScript, Tailwind CSS
    - Add dependencies: `@supabase/supabase-js`, `@supabase/ssr`, `tailwindcss`, `@headlessui/react`, `@heroicons/react`, `react-hook-form`, `zod`
    - Configure environment variables for Supabase URL and anon key
    - Set up project structure: `src/app/`, `src/components/`, `src/lib/`, `src/types/`
    - _Requirements: K1.1, K1.4_

  - [x] 20.2 Implement Supabase client and auth middleware
    - Create `src/lib/supabase/client.ts` for browser-side Supabase client
    - Create `src/lib/supabase/server.ts` for server-side Supabase client (using cookies)
    - Create `src/middleware.ts` for auth session refresh and route protection
    - Implement auth guard: redirect to login if no session, redirect to dashboard if not admin/super_admin
    - _Requirements: K1.2, K1.3_

  - [x] 20.3 Implement admin login page
    - Create `src/app/login/page.tsx` with phone/username + password login form
    - Implement credential-based login flow using Supabase Auth (no OTP)
    - After login, verify user has admin/super_admin role; reject if resident-only
    - Redirect to dashboard on successful admin login
    - _Requirements: K1.2, K1.3_

  - [x] 20.4 Implement root layout and navigation
    - Create `src/app/layout.tsx` with responsive sidebar navigation (desktop) and hamburger menu (tablet)
    - Navigation items: Dashboard, Residents, Announcements, Iuran, Modules, Tags, Settings
    - Conditionally show "Platform" section for platform super admins
    - Apply tenant branding (primary color) to navigation theme
    - _Requirements: K1.1_

- [ ] 21. Admin Panel — Dashboard & Resident Management
  - [x] 21.1 Implement dashboard page
    - Create `src/app/page.tsx` (dashboard) with statistics cards: total residents (active/pending/suspended), posts this month, unread announcement %, dues collection rate
    - Implement recent activity feed (latest posts, registrations, payments)
    - Use Supabase realtime or polling (30s interval) for near real-time updates
    - _Requirements: K6.1, K6.2, K6.3_

  - [x] 21.2 Implement resident list and management
    - Create `src/app/residents/page.tsx` with sortable/filterable resident table
    - Display: name, unit, status (active/pending/suspended), roles, joined date
    - Implement status filter tabs: All, Active, Pending, Suspended
    - _Requirements: K2.1_

  - [x] 21.3 Implement pending resident approval flow
    - Add approve/reject actions for pending residents
    - On approve: update status to 'active', grant module access
    - On reject: update status to 'rejected'
    - Show pending count badge in navigation
    - _Requirements: K2.2, K2.3, K2.4_

  - [x] 21.4 Implement role assignment and account suspension
    - Create role assignment dialog: select from tenant's role_definitions
    - Implement suspend/reactivate actions with confirmation dialog
    - Enforce: cannot remove last super_admin, cannot suspend self
    - _Requirements: K2.5, K2.6_

- [ ] 22. Admin Panel — Announcements & Modules
  - [x] 22.1 Implement announcement management
    - Create `src/app/announcements/page.tsx` with announcement list (pinned first, then chronological)
    - Create `src/app/announcements/new/page.tsx` with creation form: title, body (rich text), attachments, priority
    - Implement pin/unpin toggle and delete actions
    - Show read count/percentage and unread resident list per announcement
    - _Requirements: K4.1, K4.2, K4.3, K4.4_

  - [x] 22.2 Implement module management
    - Create `src/app/modules/page.tsx` showing all available modules with toggle switches
    - Display module: name, description, current status (active/inactive), dependencies
    - Implement enable/disable with dependency validation warning
    - _Requirements: K3.1, K3.2, K3.3, K3.4_

  - [x] 22.3 Implement tag configuration
    - Create `src/app/tags/page.tsx` with drag-and-drop reorderable tag list
    - Implement: add new tag, rename tag, deactivate tag (with warning about existing posts)
    - Show post count per tag for context
    - _Requirements: M1.1, M1.2, M1.3_

- [ ] 23. Admin Panel — Iuran & Expenditure Management
  - [x] 23.1 Implement dues category management
    - Create `src/app/iuran/categories/page.tsx` with category CRUD
    - Support: name, amount, frequency, description, unit_type_amounts, active/inactive
    - _Requirements: K5.1_

  - [x] 23.2 Implement payment recording (individual and bulk)
    - Create `src/app/iuran/payments/page.tsx` with payment recording form
    - Implement individual payment: select resident, category, period, amount, proof image
    - Implement bulk payment: select multiple residents, same category/period, batch insert
    - Display per-unit payment matrix (paid/unpaid grid)
    - _Requirements: K5.2, K5.3_

  - [x] 23.3 Implement expenditure management
    - Create `src/app/iuran/expenditures/page.tsx` with expenditure list and creation form
    - Implement: log expenditure (category, amount, description, date, proof image)
    - Display expenditure history with category/date filters
    - Display financial summary: total collected, total spent, remaining balance
    - _Requirements: K5.4, K5.5, N1.1, N4.1, N4.2_

- [ ] 24. Admin Panel — Settings & Platform Management
  - [x] 24.1 Implement tenant settings page
    - Create `src/app/settings/page.tsx` with settings form
    - Configurable: admin approval required, notification defaults, branding (color picker, logo upload), terminology mappings
    - Implement branding preview before save
    - Display and manage invite code (show, regenerate, disable)
    - _Requirements: L4.1, L4.2, L4.3, L3.1, L3.2, L3.3_

  - [x] 24.2 Implement platform tenant management (super admin only)
    - Create `src/app/platform/tenants/page.tsx` with tenant list (all tenants)
    - Display: tenant name, type, resident count, created date, status
    - Gate access: only visible to platform super admins
    - _Requirements: L1.2, L1.3_

  - [x] 24.3 Implement tenant creation wizard
    - Create `src/app/platform/tenants/new/page.tsx` with multi-step wizard
    - Step 1: Community name and type selection
    - Step 2: Initial admin phone number and name
    - Step 3: Review and confirm
    - On submit: create tenant, seed defaults, create initial admin, display invite code
    - _Requirements: L2.1, L2.2, L2.3, L2.4, L2.5_

  - [x] 24.4 Implement account transfer
    - Add "Transfer Account" action to resident detail page
    - Implement transfer dialog: enter new phone number, confirmation step
    - On confirm: update phone, revoke sessions, log audit entry
    - _Requirements: O1.1, O1.2, O1.3, O1.4, O1.5_

  - [x] 24.5 Implement transfer audit log view
    - Create `src/app/platform/transfers/page.tsx` (or section in settings for tenant super_admins)
    - Display: resident name, old phone (masked), new phone (masked), admin who performed, timestamp
    - _Requirements: O2.1, O2.2_

- [ ] 25. Admin Panel — Testing & Deployment
  - [x] 25.1 Write admin panel component tests
    - Test auth guard: non-admin users redirected
    - Test resident approval flow: pending → active/rejected
    - Test payment recording: individual and bulk
    - Test module enable/disable with dependency validation
    - Use React Testing Library + Jest/Vitest
    - _Requirements: K1.3, K2.2, K2.3, K3.4_

  - [x] 25.2 Configure Vercel deployment
    - Create `vercel.json` with environment variable references
    - Configure build settings for Next.js
    - Set up environment variables in Vercel: NEXT_PUBLIC_SUPABASE_URL, NEXT_PUBLIC_SUPABASE_ANON_KEY
    - Configure custom domain (if applicable)
    - Test deployment with staging Supabase instance

  - [x] 25.3 Implement responsive design verification
    - Verify all pages render correctly on tablet (768px+) and desktop (1024px+)
    - Test navigation collapse/expand on different breakpoints
    - Ensure forms and tables are usable on tablet screens
    - _Requirements: K1.1_

- [ ] 26. Final Checkpoint — Complete Platform
  - Ensure admin panel authenticates and enforces role access
  - Ensure tenant creation wizard provisions all defaults correctly
  - Ensure expenditure tracking and balance calculation work end-to-end
  - Ensure configurable tags flow from admin panel to mobile app
  - Ensure account transfer invalidates sessions and logs audit
  - Ensure all property tests pass (Properties 1-33)
  - Ask the user if questions arise

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation at logical boundaries
- Property tests validate universal correctness properties from the design document (33 total, 22 implemented as property-based tests)
- The mobile tech stack is: Flutter + Supabase + flutter_bloc + drift (SQLite) + FCM + glados (for PBT, with fast_check as fallback)
- The admin panel tech stack is: Next.js 14 + TypeScript + Tailwind CSS + Supabase JS + Vercel
- All mobile code examples and implementations use Dart/Flutter
- All admin panel code uses TypeScript/React
- The admin panel shares the same Supabase backend (database, auth, storage) as the mobile app
- drift replaces Isar for local database (Isar is deprecated; drift is actively maintained and SQL-based)
