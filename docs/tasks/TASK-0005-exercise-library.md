---
id: TASK-0005
title: Exercise library (custom exercise definitions)
query: status:done type:feature priority:high
created: 2026-11-05
updated: 2026-11-06
specs:
  - docs/specs/domain-glossary.md
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
spec_commit: f7dd5d23a948ea2753a0f14e25ea265576daa62a
entry_points:
  - lib/features/exercises/providers/exercises_providers.dart
  - lib/features/exercises/widgets/exercise_picker.dart
  - lib/features/exercises/widgets/exercise_create_form.dart
  - lib/features/exercises/models/exercise_summary.dart
---

# TASK-0005: Exercise library (custom exercise definitions)

## Context / Description

Plans are built from reusable, immutable **exercise** definitions (see
`docs/specs/domain-glossary.md` and ADR-0002). This task implements creating
custom exercises and picking existing ones when adding an exercise to a plan.
A seeded/hardcoded base exercise list may come later; for now only custom
exercises plus the picker are in scope.

## Scope & Acceptance Criteria

- [x] Create a custom exercise: name, description, tracking kind (reps + weight / time / distance), optional metadata (trained muscle/area, color).
- [x] Exercise picker used when adding an exercise to a plan: choose a previously defined exercise or create a custom one.
- [x] Library list of defined exercises.
- [x] Soft-delete an exercise from the library; existing plans/sessions referencing it are unaffected.
- [x] Immutability enforced: no in-place editing of exercises (any future change is copy-based).
- [x] Widget tests for the create flow, picker behavior, and soft delete.

## Notes / Resolution

- Depends on TASK-0004 (persistence) and ADR-0002 (data model).
- Consumed by TASK-0001 (add-exercise flow on the plan screen).

### Implemented (2026-11-06)

Custom exercises only — no seeded/pre-defined base library (confirmed scope;
a base library can be added later without changing this flow).

**Files created** (canonical set under `lib/features/exercises/`):

- `providers/exercises_providers.dart` — `activeExercisesProvider` (reactive
  stream of non-deleted exercises via the repository's drift `watch()`) and
  `ExerciseLibraryController` (`createCustomExercise`, `softDelete`) — the
  only mutation surface; widgets never touch the DB (ADR-0004 layering).
- `widgets/exercise_picker.dart` — `showExercisePicker(...)` (bottom sheet)
  plus embeddable `ExercisePickerSheet` (route-agnostic, `onPicked` callback;
  TASK-0001 embeds it in the plan screen flow). Lists non-deleted exercises,
  per-exercise soft delete with a confirmation dialog, and a
  "Create custom exercise" action; creating pops the picker with the new
  exercise so it can be added to the plan right away.
- `widgets/exercise_create_form.dart` — create form: name (required,
  whitespace-rejected), description (optional), tracking kind (required,
  `SegmentedButton`, preselects reps + weight so a value is always sent),
  trained muscle/area (optional), color (optional ARGB int picked from a
  preset palette; tapping the selected swatch clears it).
- `widgets/tracking_kind_label.dart` — shared `TrackingKind` label helper.
- `models/exercise_summary.dart` — UI-facing exercise representation.
- `test/features/exercises/exercise_picker_test.dart` — create flow incl.
  empty-name rejection, picker lists only non-deleted exercises, soft delete
  hides from the picker while plan references keep resolving (verified via
  `PlansRepository.getPlanDetail`).

**Decisions:**

- **Immutability enforced in code**: `ExercisesRepository` exposes
  create/read/soft-delete only — there is intentionally no update method;
  any change is copy-based (create a new definition). Documented in the
  repository and controller doc comments.
- **`ExerciseSummary` DTO (important constraint)**: `riverpod_generator`
  throws `InvalidTypeException` when a provider signature references a type
  declared inside a drift-generated `part` file (the `Exercise` data class
  lives in `data/database.g.dart`). Providers and widgets therefore use
  `ExerciseSummary` — a plain Dart class in a normal library — mapped from
  drift rows in the feature layer. Every future feature provider that
  exposes drift rows (plans, sessions) will need the same pattern.
- **Riverpod 3.x functional providers** for state (`@riverpod Stream<...>`)
  plus a plain controller provider for mutations; `No Exercises tab` per
  ADR-0005 — the library lives inside the picker flow.
- **Test teardown gotcha**: cancelling a drift watch stream during
  widget-tree disposal schedules an internal drift timer; widget tests must
  unmount the tree and drain that timer inside the test body (see
  `drainTeardownTimers` in the test file) or the pending-timer invariant
  fails at test end.

**Verification**: `dart run build_runner build --delete-conflicting-outputs`,
`flutter analyze` (clean), `flutter test` (36 tests pass — old + new).
