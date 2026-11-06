---
id: ADR-0001
title: Local persistence with drift (SQLite ORM)
date: 2026-11-05
status: accepted
---

# ADR-0001: Local persistence with drift (SQLite ORM)

## Context

- `AGENTS.md` commits the app to **SQLite** for local-first, local-only
  persistence, but leaves the exact package open ("drift vs sqflite, still to
  be finalized/documented once added").
- TASK-0004 (local persistence foundation) requires this choice to be
  documented in an ADR before implementation; TASK-0004 is the prerequisite
  for TASK-0001 (plans), TASK-0002 (session tracking), and TASK-0003 (history).
- Project constraints that shape the choice:
  - Android is the only target platform for now, but development and
    `flutter test` run on Linux — unit/widget tests must work on the host VM
    without an Android device.
  - UI lists (plan carousel, exercise list, session history) should react to
    data changes.
  - A running workout session is persisted continuously while the UI must stay
    responsive (see `docs/specs/workout-session.md`).
  - The schema is expected to evolve during development, so migrations matter.

## Decision

Use **drift** (`package:drift` with the `NativeDatabase` executor from
`drift_flutter`, backed by `package:sqlite3` via `dart:ffi`), with
`drift_dev` + `build_runner` for code generation. Tables are defined as Dart
classes, generating type-safe DAOs and row classes. The database file stays
local-only (no sync), and is opened through a background-isolate connection
(`NativeDatabase.createInBackground`) so continuous session writes do not block
the UI thread.

## Alternatives Considered

- **sqflite** — Raw SQL with rows as `Map<String, Object?>` and manual mapping;
  queries are only checked at runtime; no built-in reactivity (manual re-query +
  `setState`); migrations are hand-written `onUpgrade` SQL; in `flutter test` on
  the host VM the platform channel does not work and `sqflite_common_ffi` setup
  is required. Rejected: its advantages (small dependency footprint, no code
  generation) do not outweigh losing compile-time query safety, reactive
  streams, structured migrations, and out-of-the-box VM testability.
- **floor** — A lighter ORM over sqflite with less active maintenance. Rejected
  for the same reactivity/testing reasons as sqflite, plus weaker maintenance.
- **raw `package:sqlite3`** — Maximum control, but all row mapping, reactivity,
  and migrations would be hand-written. Rejected as too much manual work for
  the schema this app needs (plans, exercises, sessions, sets, snapshots).
- **Non-SQLite stores (Isar, ObjectBox, Hive)** — Rejected: `AGENTS.md` fixes
  SQLite as the storage technology (single local file, local-first).

## Consequences & Tradeoffs

What becomes easier:

- **Reactive UI**: `watch()` streams drive the plan carousel, exercise list, and
  history views without manual refresh logic.
- **Compile-time-checked queries**: schema refactors fail at compile time
  instead of at runtime.
- **Migrations**: structured `schemaVersion` upgrades plus drift-generated
  migration tests.
- **Testing on Linux**: `NativeDatabase.memory()` works in unit/widget tests
  with no device or FFI setup.
- **Session persistence**: a background-isolate connection keeps the UI smooth
  while a running session is written to the DB continuously.

What becomes harder / requires ongoing attention:

- **Code generation step**: after changing table definitions, run
  `dart run build_runner build` (or `watch`) before building or testing.
  Generated `.g.dart` files are not committed.
- **Larger dependency tree** (`drift`, `drift_dev`, `build_runner`,
  `source_gen`, analyzer) and longer builds than raw sqflite.
- **Learning curve**: the table/DAO DSL is more to learn up front than raw SQL.

## Code Entry Points

- `lib/data/database.dart` — `AppDatabase` (`@DriftDatabase`, schemaVersion 1,
  foreign keys enforced; production connection
  `NativeDatabase.createInBackground` on a documents-directory file via
  `path_provider`).
- `lib/data/tables/*.dart` — drift table definitions (one file per table).
- `lib/data/repositories/*.dart` — plans, exercises, and sessions
  repositories (the only DB access points; see ADR-0004).
