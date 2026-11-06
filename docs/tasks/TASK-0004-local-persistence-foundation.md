---
id: TASK-0004
title: Local persistence foundation (SQLite storage layer)
query: status:done type:chore priority:high
created: 2026-10-17
updated: 2026-11-06
specs:
  - docs/specs/domain-glossary.md
  - docs/specs/workout-plans.md
  - docs/specs/workout-session.md
  - docs/specs/session-history.md
adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0004-state-management-riverpod.md
spec_commit: 2e7171efa3ac5126fb290fa2ac7963e784b87b86
entry_points:
  - lib/main.dart
  - lib/app.dart
  - lib/data/database.dart
  - lib/data/tables/
  - lib/data/repositories/
  - lib/data/providers.dart
---

# TASK-0004: Local persistence foundation (SQLite storage layer)

## Context / Description

All three core feature areas (plan management, session tracking, session
history) depend on local persistent storage, which does not exist yet. The app
is local-first; SQLite is the agreed storage technology, and the package choice
is now decided: **drift** (see ADR-0001).

## Scope & Acceptance Criteria

- [x] ADR created for the SQLite package choice (ADR-0001), including rationale and tradeoffs.
- [x] Data model & session snapshot strategy decided (ADR-0002): entities (incl. immutable exercises), UUID keys + position ordering, soft delete, snapshot rules.
- [x] Storage layer added to the app (repositories/datasources) for plans, planned exercises, sessions, and performed exercises.
- [x] Soft-delete convention from `docs/specs/domain-glossary.md` implemented as the default delete behavior (deleted records remain in the DB, marked deleted).
- [x] Sessions stored as self-contained snapshots (plan name + performed exercises), independent of later plan edits/deletion.
- [x] Schema supports session lifecycle statuses (running / completed / ended) and continuous persistence of in-progress sessions (a running session is a valid DB record that survives app restarts).
- [x] Schema supports the behaviors in the referenced specs: plan ordering, exercise ordering within plans, set-level data (reps/time/weight), skipped/added sets, session total time.
- [x] Unit tests covering basic CRUD and soft-delete behavior.

## Notes / Resolution

- Prerequisite for TASK-0001, TASK-0002, and TASK-0003.
- Keep the storage layer local-only; optional sync may come later but must not
  be a hard requirement (see `AGENTS.md`).
- **Implemented (2026-11-06).** Files created:
  - `lib/data/tables/` — one file per table: `exercises.dart`, `plans.dart`,
    `planned_exercises.dart`, `planned_sets.dart`, `sessions.dart`,
    `performed_exercises.dart`, `performed_sets.dart` (drift table classes,
    UUID text PKs with `clientDefault: uuid.v4`, integer `position` columns,
    nullable `deleted_at` soft-delete columns, int enum converters).
  - `lib/data/database.dart` — `AppDatabase` (`@DriftDatabase`, schemaVersion
    1, foreign keys enforced, production connection
    `NativeDatabase.createInBackground` on a documents-directory file via
    `path_provider`; `AppDatabase.test(executor)` for in-memory tests).
  - `lib/data/repositories/` — `exercises_repository.dart`,
    `plans_repository.dart`, `sessions_repository.dart` (soft delete default,
    reactive `watch()` streams, session snapshot at start, complete/end
    transitions incl. save-back-to-plan; the only DB access points).
  - `lib/data/providers.dart` — riverpod providers for the database singleton
    and repositories.
  - `lib/main.dart` / `lib/app.dart` — bootstrap with `ProviderScope` and the
    go_router shell with Plans · History bottom-nav placeholder tabs
    (ADR-0004/ADR-0005).
  - `test/data/*.dart`, `test/widget_test.dart`, `test/helpers.dart` — unit
    tests on `NativeDatabase.memory()` (CRUD, soft-delete behavior, snapshot
    independence, session transitions, navigation shell smoke test).
- **Minor decisions made:**
  - Pending performed sets are represented as a third `PerformedSetStatus`
    value (`pending`) rather than a nullable status — the column stays
    non-nullable and "not yet resolved" is a queryable state.
  - `performed_sets` gained a `planned_set_id` origin column (beyond the
    ADR-0002 column list) so save-back can write performed values onto the
    exact planned set; `setNull` on planned-set removal.
  - Sets added during a session have `planned_set_id = null`; on completion
    they are appended to the plan's exercise.
  - Save-back uses the user-logged actual values, falling back to the set's
    target (`planned_*`) values when nothing was logged, so mapped sets with
    no logged values keep their planned values.
  - Drift table classes are named plural (`Plans`, …) with singular row data
    classes via `@DataClassName`; companions are therefore plural
    (`PlansCompanion`, …).
  - Note: `riverpod_generator` pins `build <5.0.0`, which pulls an older
    `build_runner` (2.16.2) whose shared-analyzer resolver mis-resolves
    drift's `int()` column builder as a dart:core type instantiation. All
    integer columns use drift's unambiguous `integer()` builder instead —
    see `lib/data/tables/`.
- **Verification:** `dart run build_runner build
  --delete-conflicting-outputs`, `flutter analyze` (no issues), and
  `flutter test` (33 tests, all passing) all green. Generated `.g.dart`
  files are gitignored (ADR-0001); regenerate after schema changes.
