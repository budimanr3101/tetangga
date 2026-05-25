---
inclusion: always
---

# Tetangga App — Architecture Standards

> Source of truth for **how code is organized**. Compiled from the modular spec
> in `.kiro/specs/tetangga-app/design.md` and remediation items from
> `docs/code-review-response.md`.

This document is **mandatory** for all new code and **the target** for refactors of
existing code. When in doubt, follow this. Inconsistency between modules is a
known debt — do not contribute more.

---

## 1. Layering Rules

```
┌──────────────────────────────────────────────┐
│  Presentation: Pages, Widgets                │  ← lib/features/*/ui/
├──────────────────────────────────────────────┤
│  State Management: BLoC / Cubit              │  ← lib/features/*/bloc/
├──────────────────────────────────────────────┤
│  Domain: Models, Validators                  │  ← lib/features/*/domain/
├──────────────────────────────────────────────┤
│  Data: Repository, Mappers                   │  ← lib/features/*/data/
├──────────────────────────────────────────────┤
│  Infrastructure: SupabaseClient, FCM, etc.   │  ← lib/core/**, injected
└──────────────────────────────────────────────┘
```

**Strict dependency direction:** upper layers import from lower layers, never the reverse.

### Forbidden in UI / Widgets

- ❌ Direct `Supabase.instance.client` calls
- ❌ Direct REST / HTTP calls
- ❌ Reading from / writing to `flutter_secure_storage` directly
- ❌ Reading from JWT or auth state (read from BLoC / `AuthContext`)
- ❌ `setState` for cross-widget data flow (only ephemeral local UI state allowed)

### Required in BLoC

- ✅ Repository injected via constructor
- ✅ Pure event handlers — no async work spawning outside event flow
- ✅ Emit only typed states (`Equatable` or `freezed`)

### Required in Repository

- ✅ Owns one Supabase table family (e.g., `PostRepository` owns `papan_warga_posts` + `papan_warga_comments`)
- ✅ Returns domain models, never `Map<String, dynamic>` or raw rows
- ✅ Throws typed exceptions (`PostNotFoundException`, `RepositoryException`)
- ✅ Tenant scoping handled via JWT/RLS — repository should not need to filter by `tenant_id` manually unless query crosses tenants intentionally (platform admin)

---

## 2. Standard Pattern Template

Every feature follows this structure:

```
lib/features/<feature>/
├── <feature>_module.dart       # FeatureModule implementation
├── data/
│   ├── <entity>_repository.dart
│   └── models/
│       └── <entity>_model.dart
├── domain/
│   └── <entity>_validator.dart
├── bloc/
│   ├── <feature>_bloc.dart
│   ├── <feature>_event.dart
│   └── <feature>_state.dart
└── ui/
    ├── <feature>_page.dart
    └── widgets/
        └── ...
```

A new feature is **not done** until it has all four layers.

---

## 3. Migration Targets (Modules That Don't Follow This Yet)

These modules currently call `Supabase.instance.client` directly from widgets and
will be refactored. **Do not add more code in this style** — when touching them,
extract into a repository as part of the change.

| Module | Status | Refactor priority |
|---|---|---|
| `marketplace` | needs Repo + BLoC | High |
| `laporan_darurat` | needs Repo + BLoC | High |
| `notifications` | partial — has channel, no repo | Medium |
| `lainnya_module` | God module — needs split into sub-pages | Medium |
| `papan_warga` | ✅ compliant |  |
| `pengumuman` | ✅ compliant |  |
| `iuran` | ✅ compliant |  |

When refactoring: keep functionality identical, just move code between layers.
Add the missing tests as part of the refactor.

---

## 4. Dependency Injection

### Current state

Manual constructor injection via `app_initializer.dart` → `CoreServices` bundle.
This works for the modules that follow the BLoC pattern but doesn't reach the
non-compliant modules.

### Target

Once a critical mass of modules use the standard pattern, introduce **`get_it`**
as the registry:

```dart
// lib/bootstrap.dart
final getIt = GetIt.instance;

void registerDependencies() {
  // Singletons
  getIt.registerLazySingleton<SupabaseClient>(() => Supabase.instance.client);
  getIt.registerLazySingleton<EventBus>(() => DartStreamEventBus());

  // Per-tenant scoped (re-registered on tenant switch)
  getIt.registerFactory<PostRepository>(
    () => SupabasePostRepository(getIt.get<SupabaseClient>()),
  );
}
```

**Rules:**

- ✅ All shared infrastructure (`SupabaseClient`, `EventBus`, `OfflineQueue`) registered as singletons
- ✅ Repositories registered as factories — fresh instance per consumer
- ✅ BLoCs are NOT registered in `get_it` — they're tied to widget lifecycles via `BlocProvider`
- ✅ For tests, override the registration with mock before `runApp`
- ❌ Do not call `Supabase.instance.client` outside `bootstrap.dart` and tests

This is **not yet implemented**. Until it is, follow constructor injection from
`CoreServices`. New repositories must accept `SupabaseClient` via constructor so
they're DI-ready.

---

## 5. Inter-Module Communication

Modules **do not** import each other's code. Communication goes through:

1. **EventBus** for fire-and-forget signals (`PostCreatedEvent`, `PaymentRecordedEvent`)
2. **CoreServices** for shared services (Auth, Storage, Notifications)
3. **Supabase Realtime** for cross-device synchronisation

Never:

- ❌ Import `PostRepository` from inside `iuran_module`
- ❌ Read another module's database tables directly

If shared logic emerges, lift it to `lib/core/`.

---

## 6. Realtime Strategy

`RealtimeService` (per `design.md`) wraps Supabase Realtime. Modules subscribe
through it, not directly:

- `papan_warga` subscribes to `papan_warga_posts` filtered by `tenant_id` → forwards `PostCreatedEvent`
- `pengumuman` subscribes to `pengumuman_announcements` → forwards `AnnouncementPublishedEvent`
- `iuran` subscribes to `iuran_payments` for the resident's own rows
- `payment_transactions` subscribed by Midtrans webview to replace polling

**Rules:**

- Each subscription is scoped to the active tenant.
- On tenant switch, all subscriptions are torn down and re-established.
- Subscription lifecycle is owned by the module — set up in `initialize()`, torn down in `dispose()`.

---

## 7. Code Generation

### Required

- **`freezed`** + **`json_serializable`** for new models from this point onward.
- Existing manual `fromJson` models migrated when the model is touched.

```dart
@freezed
class Post with _$Post {
  const factory Post({
    required String id,
    required String tenantId,
    required String authorId,
    required String? content,
    @Default([]) List<String> images,
    required String tag,
    required DateTime createdAt,
  }) = _Post;

  factory Post.fromJson(Map<String, dynamic> json) => _$PostFromJson(json);
}
```

### Generated artifacts

- Run `dart run build_runner build --delete-conflicting-outputs` before commit
- `*.g.dart` and `*.freezed.dart` are committed to repo (CI verifies they're in sync)

---

## 8. Edge Functions vs Client SDK

Use Edge Functions for:

- Operations that need elevated privileges beyond RLS (creating users, force-delete tenant)
- Server-side validation that cannot run on client (Midtrans signature verification)
- Cross-tenant operations (platform admin actions)
- Operations that must atomically touch multiple tables with rollback

Use Client SDK directly (via Repository) for:

- Standard CRUD on the user's own tenant data — RLS handles authorisation
- Read-only queries

---

## 9. Anti-Patterns to Reject in Code Review

1. ❌ `Supabase.instance.client` inside `lib/features/*/ui/`
2. ❌ `setState` after `await` without `if (mounted)` guard
3. ❌ `catch (_) {}` (silent swallow). Replace with `catch (e, st) { _log.warn('...', e, st); }`
4. ❌ Hero tags built from free-form text. Use UUID/database IDs
5. ❌ Reading `context.read<X>()` from `initState` directly. Use `WidgetsBinding.instance.addPostFrameCallback` or `didChangeDependencies`
6. ❌ Client-side filtering of large lists when SQL filtering is available
7. ❌ Duplicating utilities (formatters, helpers) — extract to `lib/core/utils/`
8. ❌ Models passed around as `Map<String, dynamic>`
9. ❌ Adding more "Edge Function returns service-role-using SQL" without first confirming RLS can't handle it

---

## 10. References

- `.kiro/specs/tetangga-app/design.md` — full architecture
- `.kiro/specs/onboarding-v2/design.md` — onboarding flow architecture
- `docs/code-review-response.md` — concrete remediation items
- `.kiro/steering/engineering-practices.md` — testing, error handling, CI
- `.kiro/steering/security.md` — RLS, key handling, secrets
- `.kiro/steering/ui-design-system.md` — visual standards (this document covers structure only)
