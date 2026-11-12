---
id: ADR-0004
title: State management & app architecture (Riverpod 3.x, feature folders, strict UI/business-logic layering)
date: 2026-11-06
status: accepted
---

# ADR-0004: State management & app architecture (Riverpod 3.x)

## Context

- No state management is chosen yet — `lib/main.dart` is still the Flutter
  counter template.
- Requirements: reactive UI bound to drift `watch()` streams (ADR-0001); a
  running-session state machine incl. the native timer channel (TASK-0002,
  ADR-0003); unit/widget tests must run on the Linux VM without a device;
  production-grade code despite the vibe-coded workflow (dev-workflow skill).
- Explicit requirement: **business logic must not be coupled to UI widgets** —
  the chosen setup must enforce that layering, not just allow it.

## Decision

**Riverpod 3.x with code generation** (`riverpod` + `riverpod_annotation`,
dev: `riverpod_generator` + `build_runner` — build_runner is already required
for drift, so codegen adds no new tooling). Compile-safe providers, built-in
`AsyncValue` for async state, no `BuildContext` needed to read state, and
provider overrides make tests trivial on the VM.

Feature-first folder layout:

```
lib/
  main.dart     — bootstrap + ProviderScope
  app.dart      — MaterialApp + router (navigation shell, ADR-0005)
  data/         — drift database, tables/, repositories/   (TASK-0004)
  services/     — platform-channel wrappers (timer service, ADR-0003), permissions
  features/
    plans/      — plan screen, providers, widgets            (TASK-0001)
    exercises/  — exercise library & picker                  (TASK-0005)
    session/    — in-workout flow, session notifier          (TASK-0002)
    history/    — calendar/list/detail views                 (TASK-0003)
    shared/     — cross-feature UI helpers (no feature state) (TASK-0013)
```

**Layering rule (the decoupling requirement):** UI widgets are dumb — they
render state and forward user intents to notifiers; all business logic and all
database access live in repositories (`lib/data/`) and providers/notifiers
(`lib/features/`), never inside widgets. Providers depend on repositories and
services, never on widgets or `BuildContext`. Native bridges (e.g. the timer
channel from ADR-0003) sit in `lib/services/` behind plain Dart interfaces, so
feature code never touches platform channels directly.

**Feature-layer DTO convention:** feature providers must never expose
drift-generated row types (`riverpod_generator` cannot codegen part-file
types referenced from provider signatures). Instead, features map drift rows
to plain-Dart DTOs in `features/<feature>/models/` and expose those from
providers and controllers (established by `ExerciseSummary` in TASK-0005 and
applied to the plans feature in TASK-0001: `PlanSummary`, `PlanDetail`,
`PlannedExerciseSummary`).

## Alternatives Considered

- **Bloc 9.x / Cubit** — explicit event→state, auditable, but heavy ceremony;
  best for large enterprise teams, not a solo project. Rejected.
- **Provider 6.x** — legacy; not recommended for new projects in 2026. Rejected.
- **GetX / plain `setState`** — poor testability and exactly the UI-coupling
  risk the team wants to avoid. Rejected.

## Consequences & Tradeoffs

- Riverpod 3.x is codegen-first: provider changes need `dart run build_runner
  build/watch` (same step as drift schema changes).
- Slight learning curve for the 3.x annotation API.
- Tests: override providers with fakes; widget tests need no device (Linux VM).
- The layering rule is a convention enforced by review + folder structure, not by
  the framework — drift repositories and service interfaces are the only
  places allowed to touch the DB / platform channels.

## Code Entry Points

- `lib/main.dart` — bootstrap (`runApp` + `ProviderScope`).
- `lib/app.dart` — `MaterialApp.router` + go_router shell (ADR-0005).
- `lib/data/providers.dart` — riverpod providers for the `AppDatabase`
  singleton and the repositories.
- `lib/data/` — `database.dart`, `tables/`, `repositories/` (implemented;
  TASK-0004).
- `lib/features/exercises/` — exercise library & picker (implemented;
  TASK-0005): `providers/exercises_providers.dart` (stream + mutation
  controller), `models/exercise_summary.dart`, `widgets/` (picker, create
  form, tracking-kind label).
- `lib/features/plans/` — plan management screen (implemented; TASK-0001):
  `plans_screen.dart`, `providers/plans_providers.dart` (plans list, selected
  plan, mutation controller), `models/plan_summary.dart` + `plan_detail.dart`
  (feature-layer DTOs) + `models/planned_set_defaults.dart` (single source of
  new-set defaults, TASK-0015), `widgets/` (compact carousel with long-press
  plan actions sheet, name + set-count planned exercise tiles, reorder lists,
  set editor sheet, name/delete dialogs — TASK-0014/0015/0017/0022).
- `lib/features/session/` — in-workout flow (implemented, TASK-0002; pager
  redesign in TASK-0020): `session_start_screen.dart` (pre-start
  adjustments), `session_screen.dart` (in-workout, horizontal pager with one
  page per performed exercise), `session_summary_screen.dart`
  (`/session/:id/summary`, reached via Finish; content and the save-to-plan
  toggle implemented in TASK-0021),
  `providers/session_providers.dart` (session detail + running-session
  streams, `SessionController`, and the pager's current-page notifier),
  `models/session_models.dart` (feature-layer DTOs), `widgets/`
  (performed-exercise page with inline set-value editors, exercise tile), and
  `session_routes.dart` (ADR-0005 route paths).
- `lib/services/` — platform-channel wrappers (implemented, TASK-0002):
  `workout_timer_service.dart` (ADR-0003 timer service behind a plain Dart
  interface) and `providers.dart` (service provider). Feature code depends
  only on the interface; the MethodChannel lives entirely in
  `lib/services/`.
- `lib/features/history/` — history views (implemented, TASK-0003):
  `history_screen.dart` (the History tab: calendar + chronological list),
  `day_sessions_screen.dart` (`/history/day/:date`),
  `session_detail_screen.dart` (`/history/session/:id`),
  `providers/history_providers.dart` (history overview stream of
  [SessionDetailSummary] DTOs), `models/history_models.dart` (day
  grouping/formatting helpers), `widgets/` (calendar, session tile,
  read-only detail cards), and `history_routes.dart` (route paths).
  Running sessions are continued/ended through the session feature's
  `SessionController` (repository + foreground-service stop).
- `lib/features/shared/` — cross-feature UI helpers with no feature state
  (implemented, TASK-0013): `widgets/performed_set_label.dart`
  ([PerformedSetStatusChip] + `performedSetValueLabel()`, the one copy of
  the planned/actual value label and status-chip rendering consumed by both
  the session and history cards) and `widgets/per_second_display_ticker.dart`
  ([PerSecondDisplayTicker], the one-second display-rebuild mixin used by
  the session screen and the history screens; pure `DateTime.now()`
  derivation stays per-screen per ADR-0003). Dumb, pure rendering per the
  layering rule — no providers, no database access; tests must use the
  bounded-pump convention documented in `test/helpers.dart` for screens
  using the ticker.
- `lib/features/theming/` — app theming, persistence, and temporary corner
  switcher (implemented, TASK-0029, ADR-0006): `models/app_theme.dart`
  ([AppThemeDefinition], [ThemePreference], `appThemes`),
  `data/theme_preferences_repository.dart` ([ThemePreferencesRepository],
  [SharedPrefsThemeRepository]), `providers/theme_providers.dart`
  (`ThemeController`), and `widgets/theme_switcher_button.dart`
  ([ThemeSwitcherButton]).
