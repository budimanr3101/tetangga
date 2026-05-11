# Requirements Document

## Introduction

Tetangga App is a modular, multi-tenant community management platform designed to replace fragmented WhatsApp groups for Indonesian residential communities. The platform serves multiple community types — cluster perumahan (gated communities), apartemen (apartment buildings), and perkampungan/RT-RW (traditional neighborhoods) — from a single codebase with per-tenant customization.

The platform follows a plugin-like architecture where a Core Platform provides shared infrastructure (auth, tenant management, notifications, storage) and Feature Modules plug in to deliver specific community functionality. Each tenant (community) can enable/disable modules, customize terminology, branding, and roles independently.

Phase 1 (MVP) delivers the Core Platform plus three Feature Modules: Papan Warga (Community Board), Pengumuman Resmi (Official Announcements), and Status Iuran (Dues Dashboard).

## Glossary

- **Platform**: The complete Tetangga App system including Core Platform and all Feature Modules
- **Core_Platform**: The foundational layer providing auth, tenant management, module registry, notification engine, and UI shell
- **Feature_Module**: A self-contained, independently deployable unit of functionality that plugs into the Core Platform (e.g., Papan Warga, Iuran, Pengumuman)
- **Module_Registry**: The system component that tracks available modules and their activation status per tenant
- **Tenant**: A single community deployment — one cluster, one apartment building, or one kampung
- **Tenant_Config**: The per-tenant configuration store holding terminology, branding, feature flags, roles, and structural definitions
- **Resident**: A verified member of a tenant community (warga)
- **Admin**: A user with elevated permissions to manage a tenant's configuration, content, and members
- **Super_Admin_Platform**: A platform-level administrator who can create and manage tenants across the entire platform (distinct from tenant-level super_admin)
- **Unit**: A generic term for a household's physical location — maps to "rumah/blok" (cluster), "unit/lantai/tower" (apartment), or "rumah/RT" (kampung)
- **Notification_Engine**: The Core Platform service responsible for dispatching push notifications via FCM
- **UI_Shell**: The Core Platform's navigation frame, theming layer, and module mounting point
- **Admin_Panel**: A web-based administration interface (Next.js on Vercel) for tenant and community management, sharing the same Supabase backend as the mobile app
- **Papan_Warga**: Community Board module — timeline of resident posts
- **Pengumuman**: Official Announcements module — admin-published notices
- **Iuran**: Dues Dashboard module — payment tracking and transparency
- **Expenditure**: A record of money spent from collected dues, providing financial transparency
- **Tag_Config**: Per-tenant configurable tag definitions for Papan Warga posts, stored in a reference table
- **Community_Type**: The category of a tenant — one of: cluster, apartment, or kampung
- **Account_Transfer**: The process of reassigning a household account to a new phone number, invalidating the old session

## Requirements

---

## Section A: Core Platform — Multi-Tenancy

### Requirement A1: Tenant Isolation

**User Story:** As a platform operator, I want each community's data to be completely isolated, so that no tenant can access another tenant's information.

#### Acceptance Criteria

1. THE Core_Platform SHALL enforce data isolation between tenants at the database level using Row-Level Security policies
2. WHEN a Resident queries any data, THE Core_Platform SHALL return only data belonging to the Resident's associated Tenant
3. WHEN an Admin performs any operation, THE Core_Platform SHALL scope the operation to the Admin's associated Tenant
4. IF a request references data belonging to a different Tenant, THEN THE Core_Platform SHALL reject the request with an authorization error

### Requirement A2: Tenant Configuration

**User Story:** As a platform operator, I want each community to have its own configuration, so that the platform adapts to different community types and preferences.

#### Acceptance Criteria

1. THE Tenant_Config SHALL store the following per tenant: community name, community type, branding (primary color, logo URL), active modules list, terminology mappings, role definitions, and structural hierarchy
2. WHEN a Tenant is created, THE Core_Platform SHALL initialize a default Tenant_Config based on the selected Community_Type
3. WHEN a Resident accesses the app, THE UI_Shell SHALL render using the Tenant's configured branding and terminology
4. THE Tenant_Config SHALL support terminology mappings that translate generic terms (unit, block, zone) to community-specific terms (e.g., "Blok" for cluster, "Tower/Lantai" for apartment, "RT" for kampung)

### Requirement A3: Community Type Support

**User Story:** As a platform operator, I want to support multiple community types from a single codebase, so that the platform can serve clusters, apartments, and kampungs without code changes.

#### Acceptance Criteria

1. THE Core_Platform SHALL support three Community_Types: cluster (gated community with blok/nomor structure), apartment (tower/lantai/unit structure), and kampung (RT/RW/nomor structure)
2. WHEN a Tenant selects a Community_Type, THE Tenant_Config SHALL pre-populate terminology and structural hierarchy appropriate for that type
3. THE Core_Platform SHALL use generic structural references in all shared logic and resolve them to tenant-specific terms only at the presentation layer

---

## Section B: Core Platform — Modular Architecture

### Requirement B1: Module Registry

**User Story:** As a platform operator, I want a registry of available modules, so that I can enable or disable features per community without code changes.

#### Acceptance Criteria

1. THE Module_Registry SHALL maintain a catalog of all available Feature_Modules with metadata: module identifier, display name, description, version, and dependencies
2. WHEN an Admin enables a Feature_Module for a Tenant, THE Module_Registry SHALL activate that module and make it accessible to the Tenant's Residents
3. WHEN an Admin disables a Feature_Module for a Tenant, THE Module_Registry SHALL deactivate that module and hide it from the Tenant's Residents while preserving the module's data
4. THE Module_Registry SHALL validate module dependencies before activation and reject activation if dependencies are not met

### Requirement B2: Module Isolation

**User Story:** As a developer, I want each module to be self-contained, so that adding or modifying one module does not require changes to other modules.

#### Acceptance Criteria

1. THE Core_Platform SHALL enforce that each Feature_Module owns its own database tables, business logic, and UI components
2. THE Core_Platform SHALL provide a module interface contract that each Feature_Module implements for registration, initialization, and teardown
3. WHEN a new Feature_Module is added to the Platform, THE Core_Platform SHALL integrate it without modifications to existing Feature_Modules
4. THE Core_Platform SHALL provide inter-module communication only through a defined event bus or shared API — direct database access between modules is prohibited

### Requirement B3: Core Services for Modules

**User Story:** As a module developer, I want access to shared platform services, so that I don't need to re-implement auth, notifications, or storage in each module.

#### Acceptance Criteria

1. THE Core_Platform SHALL expose the following shared services to Feature_Modules: authentication context (current user, tenant, roles), Notification_Engine (send push, in-app notifications), file storage (upload, retrieve, delete), and event publishing
2. WHEN a Feature_Module requests the current user context, THE Core_Platform SHALL provide the user's identity, tenant association, and role permissions
3. WHEN a Feature_Module publishes a notification request, THE Notification_Engine SHALL dispatch it according to the tenant's notification preferences

---

## Section C: Core Platform — Authentication & Authorization

### Requirement C1: Authentication with Tenant Association

**User Story:** As a resident, I want to log in and be associated with my community, so that I see only my community's content and features.

#### Acceptance Criteria

1. THE Core_Platform SHALL support two authentication methods: phone number with password, and username with password
2. WHEN a Resident opens the login screen, THE Core_Platform SHALL present both login options and allow the Resident to choose their preferred method
3. WHEN a Resident authenticates via phone number and password, THE Core_Platform SHALL verify the phone number and password against stored credentials before granting access
4. WHEN a Resident authenticates via username and password, THE Core_Platform SHALL verify the username and password against stored credentials before granting access
5. WHEN a Resident successfully authenticates via either method, THE Core_Platform SHALL establish a session that includes the Resident's tenant association and role
6. THE Core_Platform SHALL support a Resident belonging to exactly one Tenant (single-tenant membership per account in Phase 1)
7. WHEN a new Resident registers, THE Core_Platform SHALL require a valid tenant invitation code or admin approval before granting access

### Requirement C2: Role-Based Access Control

**User Story:** As an admin, I want configurable roles and permissions, so that different communities can define their own governance structure.

#### Acceptance Criteria

1. THE Core_Platform SHALL support configurable roles per Tenant with at minimum: super_admin, admin, and resident as default roles
2. THE Tenant_Config SHALL allow custom role names (e.g., "Ketua RT", "Bendahara", "Sekretaris") mapped to permission sets
3. WHEN a user performs an action, THE Core_Platform SHALL check the user's role permissions before allowing the operation
4. THE Core_Platform SHALL enforce that each Tenant has at least one super_admin role that cannot be removed

### Requirement C3: Onboarding Flow

**User Story:** As a new resident, I want a simple onboarding process, so that I can join my community without technical difficulty.

#### Acceptance Criteria

1. WHEN a Resident opens the app for the first time, THE Core_Platform SHALL present a guided onboarding flow: registration (phone + password or username + password) → tenant selection (via code or search) → profile setup (name, unit) → admin approval wait
2. WHEN a Resident completes onboarding, THE Core_Platform SHALL assign the default "resident" role and grant access to all active Feature_Modules
3. IF admin approval is required by the Tenant_Config, THEN THE Core_Platform SHALL hold the Resident in a pending state until an Admin approves
4. THE Core_Platform SHALL complete the onboarding flow in no more than 4 screens

---

## Section D: Core Platform — Notification Engine

### Requirement D1: Push Notification Dispatch

**User Story:** As a resident, I want to receive push notifications for important community updates, so that I stay informed without constantly checking the app.

#### Acceptance Criteria

1. THE Notification_Engine SHALL dispatch push notifications via Firebase Cloud Messaging to registered devices
2. WHEN a Feature_Module requests a notification, THE Notification_Engine SHALL deliver it to the specified recipients within the same Tenant
3. THE Notification_Engine SHALL support three delivery scopes: single user, role-based group, and all-tenant broadcast
4. IF a device token is invalid or expired, THEN THE Notification_Engine SHALL remove the token and skip delivery without failing the entire batch

### Requirement D2: Notification Preferences

**User Story:** As a resident, I want to control which notifications I receive, so that I'm not overwhelmed by irrelevant alerts.

#### Acceptance Criteria

1. THE Notification_Engine SHALL allow each Resident to configure notification preferences per Feature_Module (enabled/disabled)
2. WHEN a Resident disables notifications for a Feature_Module, THE Notification_Engine SHALL suppress push notifications from that module for that Resident
3. THE Notification_Engine SHALL always deliver notifications categorized as "emergency" regardless of user preferences

---

## Section E: Core Platform — UI Shell

### Requirement E1: Theming and Branding

**User Story:** As a community admin, I want the app to reflect my community's identity, so that residents feel ownership of the platform.

#### Acceptance Criteria

1. THE UI_Shell SHALL apply the Tenant's configured primary color, logo, and community name throughout the interface
2. WHEN a Resident opens the app, THE UI_Shell SHALL display the Tenant's community name and logo on the home screen
3. THE UI_Shell SHALL use the Tenant's terminology mappings in all navigation labels and UI text

### Requirement E2: Module Navigation

**User Story:** As a resident, I want to navigate between active features easily, so that I can access community services without confusion.

#### Acceptance Criteria

1. THE UI_Shell SHALL display navigation items only for Feature_Modules that are active for the Resident's Tenant
2. WHEN a Feature_Module is disabled for a Tenant, THE UI_Shell SHALL remove its navigation entry without leaving empty spaces or broken links
3. THE UI_Shell SHALL support bottom navigation with a maximum of 5 items and an overflow menu for additional modules

---

## Section F: Feature Module — Papan Warga (Community Board)

### Requirement F1: Post Creation

**User Story:** As a resident, I want to post updates to my community board, so that I can share information with my neighbors.

#### Acceptance Criteria

1. WHEN a Resident submits a post, THE Papan_Warga module SHALL publish it to the Tenant's community timeline with the author's name, unit, and timestamp
2. THE Papan_Warga module SHALL support text posts with optional image attachments (up to 3 images per post, max 5MB each)
3. WHEN a post is published, THE Papan_Warga module SHALL categorize it using author-selected tags from the Tenant's configured Tag_Config
4. IF a post contains no text and no image, THEN THE Papan_Warga module SHALL reject the submission with a validation message

### Requirement F2: Timeline Display

**User Story:** As a resident, I want to browse my community's posts in a timeline, so that I can stay updated on neighborhood activity.

#### Acceptance Criteria

1. THE Papan_Warga module SHALL display posts in reverse chronological order as an infinite-scrolling timeline
2. WHEN a Resident opens the Papan_Warga module, THE module SHALL load the 20 most recent posts and fetch additional posts as the Resident scrolls
3. THE Papan_Warga module SHALL display each post with: author name, author unit, timestamp (relative format), content text, images (if any), tag, and comment count

### Requirement F3: Search and Filter

**User Story:** As a resident, I want to search and filter community posts, so that I can find specific information without scrolling through everything.

#### Acceptance Criteria

1. WHEN a Resident enters a search query, THE Papan_Warga module SHALL return posts matching the query against post text content and author name
2. WHEN a Resident selects a tag filter, THE Papan_Warga module SHALL display only posts matching the selected tag
3. THE Papan_Warga module SHALL support combining search query and tag filter simultaneously

### Requirement F4: Post Interaction

**User Story:** As a resident, I want to comment on posts, so that I can engage in community discussions.

#### Acceptance Criteria

1. WHEN a Resident submits a comment on a post, THE Papan_Warga module SHALL append the comment to the post's comment thread with author name, unit, and timestamp
2. WHEN a new comment is added to a post, THE Papan_Warga module SHALL notify the post author via the Notification_Engine
3. THE Papan_Warga module SHALL allow the post author and Admins to delete comments on their posts

---

## Section G: Feature Module — Pengumuman Resmi (Official Announcements)

### Requirement G1: Announcement Creation

**User Story:** As an admin, I want to publish official announcements, so that important community information reaches all residents reliably.

#### Acceptance Criteria

1. WHEN an Admin creates an announcement, THE Pengumuman module SHALL publish it with: title, body text, optional attachments (PDF, images), priority level (normal, important, urgent), and author attribution
2. THE Pengumuman module SHALL restrict announcement creation to users with admin role or higher
3. WHEN an announcement with priority "important" or "urgent" is published, THE Pengumuman module SHALL trigger a push notification to all Tenant Residents via the Notification_Engine

### Requirement G2: Announcement Display

**User Story:** As a resident, I want to see official announcements prominently, so that I don't miss important community information.

#### Acceptance Criteria

1. THE Pengumuman module SHALL display announcements in reverse chronological order with pinned announcements always appearing at the top
2. WHEN an Admin marks an announcement as pinned, THE Pengumuman module SHALL keep it at the top of the list until unpinned
3. THE Pengumuman module SHALL visually distinguish announcements by priority level using color coding or badges
4. THE Pengumuman module SHALL track read status per Resident and display an unread indicator for new announcements

### Requirement G3: Announcement Reach Tracking

**User Story:** As an admin, I want to know how many residents have read an announcement, so that I can follow up with those who haven't.

#### Acceptance Criteria

1. WHEN a Resident opens an announcement, THE Pengumuman module SHALL record a read receipt with timestamp
2. THE Pengumuman module SHALL display read count and percentage to Admins on each announcement
3. WHEN an Admin requests the unread list for an announcement, THE Pengumuman module SHALL display the list of Residents who have not opened it

---

## Section H: Feature Module — Status Iuran (Dues Dashboard)

### Requirement H1: Dues Configuration

**User Story:** As an admin, I want to configure dues categories and amounts, so that the system reflects my community's actual financial structure.

#### Acceptance Criteria

1. THE Iuran module SHALL allow Admins to define dues categories with: name, amount, frequency (monthly, quarterly, annual, one-time), and description
2. THE Iuran module SHALL support multiple concurrent dues categories per Tenant (e.g., iuran keamanan, iuran kebersihan, iuran parkir)
3. WHEN an Admin modifies a dues category, THE Iuran module SHALL apply changes to future billing periods only — historical records remain unchanged
4. THE Iuran module SHALL allow different dues amounts per unit type if configured by the Admin (e.g., corner units pay more)

### Requirement H2: Payment Recording

**User Story:** As an admin, I want to record resident payments, so that the community has an accurate financial ledger.

#### Acceptance Criteria

1. WHEN an Admin records a payment, THE Iuran module SHALL create a payment record with: resident, unit, dues category, amount, period covered, payment date, and optional proof image
2. THE Iuran module SHALL prevent duplicate payment records for the same resident, category, and period combination
3. WHEN a payment is recorded, THE Iuran module SHALL update the Resident's payment status for the corresponding period from "unpaid" to "paid"
4. THE Iuran module SHALL support bulk payment recording for Admins processing multiple payments at once

### Requirement H3: Resident Payment Visibility

**User Story:** As a resident, I want to see my payment history and current status, so that I know what I owe and can verify my records.

#### Acceptance Criteria

1. WHEN a Resident opens the Iuran module, THE module SHALL display a summary showing: total outstanding balance, next due date, and payment status per category for the current period
2. THE Iuran module SHALL display the Resident's payment history with date, amount, category, and period for each recorded payment
3. THE Iuran module SHALL display only the requesting Resident's own payment data — Residents cannot view other Residents' payment details

### Requirement H4: Payment Transparency (Community View)

**User Story:** As a resident, I want to see overall community payment compliance, so that there is social accountability without exposing individual details.

#### Acceptance Criteria

1. THE Iuran module SHALL display an aggregated community payment summary showing: total collected vs total expected per category per period, and overall compliance percentage
2. THE Iuran module SHALL NOT expose individual Resident payment status in the community view — only aggregate statistics are shown
3. WHEN an Admin views the community summary, THE Iuran module SHALL additionally show a per-unit payment matrix (paid/unpaid per unit per period)

### Requirement H5: Payment Reminders

**User Story:** As an admin, I want to send payment reminders to residents with outstanding dues, so that collection rates improve.

#### Acceptance Criteria

1. WHEN an Admin triggers a reminder for a dues category, THE Iuran module SHALL send a push notification via the Notification_Engine to all Residents with unpaid status for that category and period
2. THE Iuran module SHALL support automated monthly reminders that trigger on a configurable day of the month for overdue payments
3. THE Iuran module SHALL include the outstanding amount and category name in the reminder notification text

---

## Section I: Non-Functional Requirements

### Requirement I1: Offline Tolerance

**User Story:** As a resident with unreliable internet, I want the app to remain usable during brief connectivity loss, so that I'm not blocked from viewing content.

#### Acceptance Criteria

1. WHILE the device has no internet connection, THE Platform SHALL display cached content from the last successful sync for read operations
2. WHEN connectivity is restored, THE Platform SHALL synchronize any queued write operations (posts, comments) in the order they were created
3. IF a queued write operation fails after connectivity is restored, THEN THE Platform SHALL notify the Resident and retain the draft for retry

### Requirement I2: Performance

**User Story:** As a resident, I want the app to feel responsive, so that I'm not frustrated by slow loading times.

#### Acceptance Criteria

1. THE Platform SHALL load the home screen content within 2 seconds on a 4G connection
2. THE Platform SHALL render timeline pagination (next 20 posts) within 1 second
3. THE Platform SHALL complete post submission (text only) within 3 seconds including server confirmation

### Requirement I3: Scalability Target

**User Story:** As a platform operator, I want the system to handle the expected load, so that communities can use it without degradation.

#### Acceptance Criteria

1. THE Platform SHALL support up to 500 Residents per Tenant without performance degradation
2. THE Platform SHALL support up to 50 concurrent Tenants on a single Supabase instance
3. THE Platform SHALL handle up to 100 concurrent active users per Tenant during peak usage

### Requirement I4: Security

**User Story:** As a platform operator, I want the system to protect resident data, so that privacy is maintained and trust is preserved.

#### Acceptance Criteria

1. THE Platform SHALL encrypt all data in transit using TLS 1.2 or higher
2. THE Platform SHALL enforce Row-Level Security on all database tables to prevent cross-tenant data access
3. THE Platform SHALL store authentication tokens securely using platform-native secure storage (Keychain on iOS, Keystore on Android)
4. THE Platform SHALL validate and sanitize all user-generated content before storage to prevent injection attacks

---

## Section J: Extensibility Requirements

### Requirement J1: Future Module Support

**User Story:** As a platform operator, I want the architecture to support adding new modules without platform changes, so that the product can grow over time.

#### Acceptance Criteria

1. THE Core_Platform SHALL define a Module Interface specification that any new Feature_Module must implement to integrate with the platform
2. THE Module Interface SHALL include: module metadata registration, database migration hooks, navigation entry definition, notification type registration, and permission declarations
3. WHEN a new Feature_Module is deployed, THE Core_Platform SHALL discover and register it without requiring changes to existing modules or core platform code
4. THE Core_Platform SHALL support at least 10 concurrent active Feature_Modules per Tenant without architectural changes

### Requirement J2: Event-Driven Integration

**User Story:** As a module developer, I want to react to events from other modules without direct coupling, so that modules can collaborate without dependencies.

#### Acceptance Criteria

1. THE Core_Platform SHALL provide an event bus that Feature_Modules can publish to and subscribe from
2. WHEN a Feature_Module publishes an event, THE Core_Platform SHALL deliver it to all subscribed modules within the same Tenant context
3. THE Core_Platform SHALL define a standard event envelope format including: event type, source module, tenant ID, timestamp, and payload
4. IF a subscribing module fails to process an event, THEN THE Core_Platform SHALL log the failure and continue delivery to other subscribers without blocking

---

## Section K: Admin Panel (Web)

### Requirement K1: Admin Panel Web Interface

**User Story:** As a community admin, I want a web-based admin panel, so that I can manage my community from a tablet or desktop without needing the mobile app.

#### Acceptance Criteria

1. THE Admin_Panel SHALL provide a responsive web interface accessible from tablet and desktop browsers
2. THE Admin_Panel SHALL authenticate administrators using the same Supabase Auth backend as the mobile app
3. THE Admin_Panel SHALL enforce the same role-based access control as the mobile app — only users with admin or super_admin roles can access the panel
4. THE Admin_Panel SHALL share the same Supabase database and RLS policies as the mobile app, ensuring data consistency across platforms

### Requirement K2: Resident Management

**User Story:** As a community admin, I want to manage residents from the admin panel, so that I can approve new members, assign roles, and handle account issues efficiently.

#### Acceptance Criteria

1. THE Admin_Panel SHALL display a list of all residents in the tenant with their name, unit, status, and roles
2. WHEN a new resident registration is pending, THE Admin_Panel SHALL display the pending request with resident details and provide approve/reject actions
3. WHEN an Admin approves a pending resident, THE Admin_Panel SHALL update the resident's status to "active" and grant access to all active Feature_Modules
4. WHEN an Admin rejects a pending resident, THE Admin_Panel SHALL update the resident's status to "rejected" and prevent access
5. THE Admin_Panel SHALL allow Admins to assign or remove roles for any resident within the tenant
6. THE Admin_Panel SHALL allow Admins to suspend a resident account, revoking their access until reactivated

### Requirement K3: Module Management

**User Story:** As a community admin, I want to enable or disable feature modules from the admin panel, so that I can customize which features are available to my community.

#### Acceptance Criteria

1. THE Admin_Panel SHALL display all available Feature_Modules with their current activation status for the tenant
2. WHEN an Admin enables a Feature_Module, THE Admin_Panel SHALL update the tenant's active_module_ids and make the module accessible to residents
3. WHEN an Admin disables a Feature_Module, THE Admin_Panel SHALL remove the module from active_module_ids while preserving all module data
4. THE Admin_Panel SHALL validate module dependencies before activation and display a warning if dependencies are not met

### Requirement K4: Announcement Management

**User Story:** As a community admin, I want to manage announcements from the admin panel, so that I can create, pin, and delete announcements from a larger screen.

#### Acceptance Criteria

1. THE Admin_Panel SHALL allow Admins to create announcements with title, body, attachments, and priority level
2. THE Admin_Panel SHALL allow Admins to pin or unpin existing announcements
3. THE Admin_Panel SHALL allow Admins to delete announcements
4. WHEN an announcement is created via the Admin_Panel, THE Pengumuman module SHALL process it identically to announcements created via the mobile app (including notifications)

### Requirement K5: Iuran Management

**User Story:** As a community admin, I want to manage dues from the admin panel, so that I can handle bulk operations and financial reporting more efficiently on a larger screen.

#### Acceptance Criteria

1. THE Admin_Panel SHALL allow Admins to create, edit, and deactivate dues categories
2. THE Admin_Panel SHALL allow Admins to record individual and bulk payments with proof image upload
3. THE Admin_Panel SHALL display the per-unit payment matrix showing paid/unpaid status per unit per period
4. THE Admin_Panel SHALL allow Admins to log expenditures with category, amount, description, and date
5. THE Admin_Panel SHALL display a financial summary: total collected, total spent, remaining balance

### Requirement K6: Dashboard and Statistics

**User Story:** As a community admin, I want a dashboard with community statistics, so that I can quickly assess the health and activity of my community.

#### Acceptance Criteria

1. THE Admin_Panel SHALL display a dashboard with: total residents (active, pending, suspended), total posts this month, unread announcement percentage, and dues collection rate
2. THE Admin_Panel SHALL update dashboard statistics in near real-time (within 30 seconds of data changes)
3. THE Admin_Panel SHALL display recent activity feed showing the latest posts, registrations, and payments

---

## Section L: Tenant Creation & Onboarding

### Requirement L1: Platform Super Admin

**User Story:** As a platform operator, I want a platform-level super admin role, so that I can create and manage tenants across the entire platform.

#### Acceptance Criteria

1. THE Core_Platform SHALL support a Super_Admin_Platform role that is distinct from tenant-level super_admin roles
2. THE Super_Admin_Platform SHALL have the ability to create new tenants, view all tenants, and manage platform-wide settings
3. THE Admin_Panel SHALL provide a platform management section accessible only to Super_Admin_Platform users
4. THE Core_Platform SHALL enforce that Super_Admin_Platform operations bypass tenant-scoped RLS for platform management queries only

### Requirement L2: Tenant Creation Wizard

**User Story:** As a platform super admin, I want a guided tenant creation process, so that new communities can be set up correctly with minimal effort.

#### Acceptance Criteria

1. THE Admin_Panel SHALL provide a tenant creation wizard with steps: community name input, community type selection, initial admin setup (phone number and name), and confirmation
2. WHEN a Super_Admin_Platform completes the wizard, THE Core_Platform SHALL create the tenant with default configuration based on the selected Community_Type
3. WHEN a tenant is created, THE Core_Platform SHALL generate a unique invite code for the community
4. WHEN a tenant is created, THE Core_Platform SHALL seed default data: role definitions (super_admin, admin, resident), default module activation (all Phase 1 modules), and default notification settings
5. WHEN a tenant is created, THE Core_Platform SHALL create the initial admin profile with super_admin role using the provided phone number

### Requirement L3: Invite Code Management

**User Story:** As a community admin, I want to manage invite codes, so that I can control who can join my community.

#### Acceptance Criteria

1. THE Admin_Panel SHALL display the current active invite code for the tenant
2. THE Admin_Panel SHALL allow Admins to regenerate the invite code, invalidating the previous code
3. THE Admin_Panel SHALL allow Admins to temporarily disable the invite code, preventing new registrations
4. WHEN an invite code is regenerated, THE Core_Platform SHALL ensure the new code is unique across all tenants

### Requirement L4: Tenant Settings Management

**User Story:** As a community admin, I want to configure tenant settings, so that the platform behavior matches my community's preferences.

#### Acceptance Criteria

1. THE Admin_Panel SHALL allow Admins to configure: whether admin approval is required for new residents, default notification preferences, community branding (primary color, logo), and terminology mappings
2. WHEN an Admin updates tenant settings, THE Core_Platform SHALL apply changes immediately to all subsequent operations
3. THE Admin_Panel SHALL provide a preview of branding changes before saving

---

## Section M: Configurable Tags (Papan Warga)

### Requirement M1: Admin Tag Configuration

**User Story:** As a community admin, I want to define custom tags for the community board, so that the categories reflect my community's actual needs.

#### Acceptance Criteria

1. THE Admin_Panel SHALL allow Admins to define custom tags for Papan Warga posts within their tenant
2. THE Admin_Panel SHALL allow Admins to add, rename, reorder, and deactivate tags
3. WHEN a tag is deactivated, THE Papan_Warga module SHALL hide it from the tag selection list but preserve existing posts with that tag
4. THE Core_Platform SHALL store tag definitions in a Tag_Config reference table per tenant, not as hardcoded database constraints

### Requirement M2: Default Tag Presets

**User Story:** As a platform operator, I want default tag presets based on community type, so that new communities start with sensible defaults.

#### Acceptance Criteria

1. WHEN a new Tenant is created, THE Core_Platform SHALL seed default tags based on the Community_Type: cluster defaults ("info", "jual-beli", "kehilangan", "diskusi", "keamanan"), apartment defaults ("info", "jual-beli", "kehilangan", "diskusi", "fasilitas", "parkir"), kampung defaults ("info", "jual-beli", "kehilangan", "diskusi", "gotong-royong")
2. THE Admin_Panel SHALL allow Admins to modify the default tags after tenant creation without restriction

### Requirement M3: Tag Validation

**User Story:** As a developer, I want tag validation to reference the configuration table, so that the system remains flexible without hardcoded constraints.

#### Acceptance Criteria

1. WHEN a Resident selects a tag for a post, THE Papan_Warga module SHALL validate the tag against the tenant's active Tag_Config entries
2. IF a Resident submits a post with a tag not in the tenant's Tag_Config, THEN THE Papan_Warga module SHALL reject the submission with a validation error
3. THE Papan_Warga module SHALL display only active tags from the tenant's Tag_Config in the tag selection UI

---

## Section N: Expenditure Tracking

### Requirement N1: Expenditure Logging

**User Story:** As a community admin, I want to log how collected dues are spent, so that residents can see where their money goes.

#### Acceptance Criteria

1. THE Iuran module SHALL allow Admins to create expenditure records with: description, amount, category, date, and optional proof image
2. THE Iuran module SHALL support expenditure categories configurable per tenant (e.g., "keamanan", "kebersihan", "perbaikan", "lain-lain")
3. THE Iuran module SHALL restrict expenditure logging to users with admin or super_admin roles
4. WHEN an expenditure is logged, THE Iuran module SHALL update the running balance calculation

### Requirement N2: Expenditure Categories

**User Story:** As a community admin, I want to categorize expenditures, so that spending can be tracked and reported by type.

#### Acceptance Criteria

1. THE Admin_Panel SHALL allow Admins to define expenditure categories per tenant
2. THE Iuran module SHALL require an expenditure category for every expenditure record
3. THE Iuran module SHALL support adding new categories without affecting existing expenditure records

### Requirement N3: Balance Calculation

**User Story:** As a resident, I want to see the community's financial balance, so that I can verify funds are being managed responsibly.

#### Acceptance Criteria

1. THE Iuran module SHALL calculate and display the community balance as: total collected dues minus total expenditures equals remaining balance
2. THE Iuran module SHALL display the balance calculation on the community payment dashboard visible to all residents
3. WHEN a new payment or expenditure is recorded, THE Iuran module SHALL recalculate the balance immediately

### Requirement N4: Expenditure Transparency

**User Story:** As a resident, I want to see expenditure history, so that I can verify how community funds are being used.

#### Acceptance Criteria

1. THE Iuran module SHALL display an expenditure history list to all residents showing: description, amount, category, and date for each expenditure
2. THE Iuran module SHALL support filtering expenditures by category and date range
3. THE Iuran module SHALL display a monthly expenditure summary grouped by category

---

## Section O: Account Transfer

### Requirement O1: Account Transfer by Admin

**User Story:** As a community admin, I want to transfer a household account to a new phone number, so that when a resident changes their phone or a unit changes ownership, the account can be reassigned.

#### Acceptance Criteria

1. THE Admin_Panel SHALL allow Admins to initiate an account transfer for any resident in their tenant
2. WHEN an Admin initiates a transfer, THE Core_Platform SHALL require the new phone number and a confirmation step
3. WHEN an account transfer is completed, THE Core_Platform SHALL update the resident's phone number to the new number
4. WHEN an account transfer is completed, THE Core_Platform SHALL invalidate all existing sessions for the old phone number
5. THE Core_Platform SHALL retain the resident's profile data (name, unit, payment history) after transfer

### Requirement O2: Transfer Audit Log

**User Story:** As a platform operator, I want an audit trail of account transfers, so that disputes can be investigated.

#### Acceptance Criteria

1. WHEN an account transfer is completed, THE Core_Platform SHALL create an audit log entry with: resident ID, old phone number (masked), new phone number (masked), admin who performed the transfer, and timestamp
2. THE Admin_Panel SHALL display the transfer audit log to super_admin users
3. THE Core_Platform SHALL retain transfer audit logs indefinitely

---

## Section P: Tech Stack Clarification

### Requirement P1: Local Database Selection

**User Story:** As a developer, I want a stable and actively maintained local database solution, so that offline caching is reliable and maintainable long-term.

#### Acceptance Criteria

1. THE Platform SHALL use drift (SQLite wrapper for Flutter) as the local database for offline caching and queue persistence
2. THE Platform SHALL NOT use Isar for local storage due to deprecation concerns
3. THE Platform SHALL leverage drift's SQL-based query model which aligns with the Supabase PostgreSQL mental model for developer consistency

### Requirement P2: Property-Based Testing Library

**User Story:** As a developer, I want a reliable property-based testing library, so that correctness properties can be verified with confidence.

#### Acceptance Criteria

1. THE Platform SHALL use glados as the primary property-based testing library for Dart
2. IF glados encounters compatibility issues with the project's Dart SDK version, THEN THE Platform SHALL fall back to fast_check as an alternative PBT library
3. THE Platform SHALL document both library options in the project's testing guide
