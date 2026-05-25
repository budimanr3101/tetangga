---
inclusion: always
---

# Tetangga App — Engineering Practices

> Source: code review response (`docs/code-review-response.md`) hardened into rules.
> Companion to `architecture.md` (structure) and `security.md` (key handling).

This document covers **how we work**: testing, error handling, logging, CI, and code
quality standards. The goal is a codebase that is safe to refactor and easy to reason
about. Test coverage is the single biggest gap today and the highest priority.

---

## 1. Testing

### 1.1 Pyramid

```
       /\        Integration  (slow, end-to-end happy paths)
      /  \
     /----\      Widget       (page-level rendering & interaction)
    /      \
   /--------\    Unit         (BLoC, Repository, Validator, Util)
  /----------\
 /            \  Property     (correctness laws — see spec sub-tasks `*`)
/--------------\
```

### 1.2 Required Coverage

| Surface | Test type | Target |
|---|---|---|
| Repository | Unit (with mocked `SupabaseClient`) | Every public method has happy + error path |
| BLoC | `bloc_test` | Every event has a state-emission test |
| Validator | Unit + Property | Every constraint has a counter-example test |
| Page | Widget test | Renders all major states (loading, empty, error, content) |
| Critical flow | Integration | Login, claim account, create post, record payment |

**Non-negotiables:**

- ✅ A new feature without tests is **not done**.
- ✅ A bug fix lands with a regression test that fails on the broken code and passes on the fix.
- ❌ Adding code that lowers coverage of an already-tested module without justification.

### 1.3 Property-Based Tests

The spec at `.kiro/specs/tetangga-app/tasks.md` already has property tests designed
(sub-tasks marked with `*`). These were **not executed** historically. Activate
them via the spec workflow when refactoring the relevant module — do not write
the property test as a separate effort.

Library: **`glados`** (primary). Falls back to **`fast_check`** (per spec P2).
Minimum 100 iterations per property.

### 1.4 Test Doubles

- ✅ Use `mocktail` (already in `dev_dependencies`).
- ✅ Mock at the boundary (`SupabaseClient` for repository tests, repository for BLoC tests).
- ❌ Do not mock pure functions (validators, formatters) — call them directly.
- ❌ Do not mock the BLoC under test — drive it via events.

### 1.5 Test Data

- Use builders / factories: `PostFactory.build({title: 'override'})` rather than long inline maps.
- Place factories in `test/factories/` and reuse across files.
- Generated data via `glados.generate` for property tests; never use random seeds without `seed:` for reproducibility.

---

## 2. Error Handling

### 2.1 Repository Exceptions

Repositories throw typed exceptions. Callers (BLoC) catch and translate to states.

```dart
// data/post_repository.dart
class PostNotFoundException implements Exception {
  final String postId;
  const PostNotFoundException(this.postId);
}

class RepositoryException implements Exception {
  final String message;
  final Object? cause;
  const RepositoryException(this.message, {this.cause});
}
```

Generic Supabase errors → wrap in `RepositoryException`. Domain-specific errors →
custom subclass. Never let raw `PostgrestException` leak into BLoCs.

### 2.2 BLoC Error States

Every event handler that can fail emits a typed error state with a user-facing
Indonesian message:

```dart
on<CreatePostEvent>((event, emit) async {
  emit(CreatePostLoading());
  try {
    final post = await _repository.create(event.draft);
    emit(CreatePostSuccess(post));
  } on PostValidationException catch (e) {
    emit(CreatePostError(e.message));
  } on RepositoryException catch (e, st) {
    _log.error('create post failed', e, st);
    emit(const CreatePostError('Gagal membuat postingan. Coba lagi.'));
  }
});
```

### 2.3 Forbidden Patterns

- ❌ `catch (_) {}` (silent swallow)
- ❌ `try { ... } catch (e) { print(e); }` — use logger
- ❌ Showing raw exception messages to users
- ❌ Crashing the BLoC; always emit an error state and let the user retry

### 2.4 Fail-Soft Operations

Some operations are best-effort (e.g., prefilling a phone number from profile). For
these:

```dart
try {
  final phone = await _profileRepo.getPhone();
  if (mounted) _waController.text = phone;
} on Object catch (e, st) {
  _log.warn('prefill phone failed', e, st);  // log but don't surface
}
```

Always log. Never silently swallow.

---

## 3. Logging

### 3.1 Logger

Use a single shared logger at `lib/core/logging/app_logger.dart` wrapping
`package:logging` (or similar). Levels: `trace`, `debug`, `info`, `warn`, `error`.

```dart
final _log = AppLogger.tag('PostRepository');

_log.info('fetched timeline: count=${posts.length}');
_log.warn('cache miss for tenant ${tenantId}', e, st);
_log.error('insert failed', e, st);
```

### 3.2 Production Telemetry

- `error` level → forward to Sentry (or equivalent) once configured
- `warn` and below → local file rotation in debug, dropped in release
- Never log: passwords, JWTs, full phone numbers, full email addresses, OTP codes

### 3.3 PII Masking

Helpers in `lib/core/logging/mask.dart`:

```dart
String maskPhone(String phone) =>
    phone.length < 6 ? '***' : '${phone.substring(0, 2)}***${phone.substring(phone.length - 2)}';

String maskEmail(String email) {
  final parts = email.split('@');
  if (parts.length != 2) return '***';
  final user = parts[0];
  return '${user.substring(0, 1)}***@${parts[1]}';
}
```

Use in audit logs (account transfer) and debug logs.

---

## 4. Async & Lifecycle

### 4.1 `mounted` Guards

After every `await` in a `State`, before any `setState` / `context` use:

```dart
final result = await _service.doThing();
if (!mounted) return;
setState(() => _result = result);
```

The Dart analyser flags this with `use_build_context_synchronously` — treat as error.

### 4.2 `initState` Rules

- ✅ Subscribe to streams, set up controllers
- ❌ Call `context.read<X>()` directly — use `addPostFrameCallback` or `didChangeDependencies`
- ❌ Run synchronous DB calls — start async work and let UI render loading state

### 4.3 Disposing

Every controller / subscription / timer created has a `.dispose()` / `.cancel()`
counterpart. CI lint enforces this via `cancel_subscriptions` and
`close_sinks` rules.

---

## 5. Code Quality

### 5.1 Linting

`analysis_options.yaml` extends `package:flutter_lints/flutter.yaml` with these
elevated to errors:

```yaml
linter:
  rules:
    - use_build_context_synchronously
    - cancel_subscriptions
    - close_sinks
    - prefer_const_constructors
    - prefer_final_locals
    - avoid_print
    - require_trailing_commas
```

Run `flutter analyze` locally. CI rejects any `error` and any `warning`.

### 5.2 Formatting

`dart format --set-exit-if-changed .` runs in CI. Pre-commit hook recommended.

### 5.3 Naming

- Files: `snake_case.dart`
- Classes: `PascalCase`
- Methods/vars: `camelCase`
- Private fields: leading `_`
- Constants: `lowerCamelCase` (per Dart convention, not `SCREAMING_CASE`)
- Generic params: single uppercase or descriptive (`<T>`, `<TKey, TValue>`)

### 5.4 Comments

- Comment **why**, not what
- Public APIs need dartdoc (`///`) with at minimum a one-line summary
- TODOs include a ticket reference: `// TODO(BUDI-123): ...`
- Avoid block comments (`/* */`) in Dart code

---

## 6. Duplication & Shared Code

### 6.1 Rule of Three

When a piece of code appears in **three** places, extract it. Don't extract too
early — duplication is cheaper than a wrong abstraction.

### 6.2 Standard Locations

| Kind | Path |
|---|---|
| Utility functions | `lib/core/utils/` |
| Reusable widgets | `lib/core/widgets/` |
| Cross-feature constants | `lib/core/constants/` |
| Shared validators | `lib/core/validation/` |
| Models used by ≥2 features | `lib/core/models/` |

### 6.3 Known Debts to Pay

These were created during rapid feature work and need extraction:

- `ThousandsSeparatorFormatter` → `lib/core/utils/price_format.dart`
- `_priceHelperText` / `_trimZeros` → same file
- `_formatPrice` (display Rp) → `lib/core/utils/currency.dart`
- `_buildExistingImageTile` / `_buildNewImageTile` → `lib/core/widgets/image_picker_grid.dart`
- WhatsApp link builder → `lib/core/utils/whatsapp.dart`

Extract during the next refactor of the touching module.

---

## 7. Internationalisation (i18n)

### 7.1 Status

Currently all strings are hardcoded Indonesian. Migration to `flutter_localizations`
is approved and will roll out incrementally.

### 7.2 Going Forward

For **new code**:

- ✅ Strings go to `lib/l10n/app_id.arb` (master) and `app_en.arb`
- ✅ Read via `AppLocalizations.of(context)!.errorPhoneRequired`
- ❌ Inline string literals in widgets (except for keys, log messages, and constants)

For **existing code**:

- ✅ When you touch a widget, migrate its strings as part of the change
- ❌ Don't do a separate "i18n migration" PR — too much churn

### 7.3 String Style

- Indonesian, conversational, no jargon (`"Coba lagi"` not `"Retry"`)
- No exclamation marks except for emergency / urgent contexts
- Numbers use Indonesian format: `Rp 150.000`, not `Rp 150,000`
- Dates relative when recent (`"3 jam lalu"`), absolute when older (`"23 Mei 2026"`)

---

## 8. Performance Standards

### 8.1 Targets (per spec I2)

| Operation | Target |
|---|---|
| Home screen first paint | ≤ 2s on 4G |
| Timeline pagination (next 20) | ≤ 1s |
| Post submission (text only) | ≤ 3s including server confirm |

### 8.2 Practices

- ✅ Pagination on every list (default page size 20)
- ✅ `const` constructors everywhere possible
- ✅ `ListView.builder` not `ListView(children:)` for variable-length lists
- ✅ Image caching via `CachedNetworkImage` for remote URLs
- ✅ SQL-side filtering, not client-side `.where().toList()` for non-trivial datasets
- ❌ Loading the whole table into memory then filtering
- ❌ Synchronous file I/O on the UI thread

---

## 9. CI/CD

### 9.1 Required Workflows (GitHub Actions)

Workflow file: `.github/workflows/ci.yml`. Triggers on every PR and push to `main`.

```yaml
jobs:
  flutter:
    steps:
      - flutter pub get
      - dart run build_runner build --delete-conflicting-outputs
      - dart format --set-exit-if-changed .
      - flutter analyze
      - flutter test --coverage

  admin-panel:
    steps:
      - npm ci
      - npm run lint
      - npx tsc --noEmit
      - npm run build
```

### 9.2 Release Builds

- APK on push to `main` → uploaded as artifact
- Phase 2: TestFlight + Firebase App Distribution from CI
- Versioning: semver (`1.4.2`); auto-bump build number from CI run number

### 9.3 Branch Protection

- `main` requires PR + CI green + 1 review
- No direct pushes to `main`
- Force pushes disabled

---

## 10. Code Review Checklist

Before approving a PR, verify:

- [ ] Follows architecture layering (`architecture.md`)
- [ ] No `Supabase.instance.client` in UI files
- [ ] All `await` in `State` followed by `if (!mounted) return;`
- [ ] No `catch (_) {}`, all errors logged
- [ ] No new duplicate utilities (rule of three)
- [ ] New code has tests; touched code has tests added if missing
- [ ] No hardcoded secrets / keys / tokens
- [ ] No new `print()` calls — use logger
- [ ] All hero tags use stable IDs
- [ ] Indonesian strings via `AppLocalizations` for new code
- [ ] PR description: summary, what was tested, screenshots if UI

---

## 11. References

- `.kiro/steering/architecture.md` — structural rules
- `.kiro/steering/security.md` — secrets & RLS
- `.kiro/steering/ui-design-system.md` — visuals
- `.kiro/specs/tetangga-app/tasks.md` — sub-task `*` items are property tests to activate
- `docs/code-review-response.md` — origins of these practices
