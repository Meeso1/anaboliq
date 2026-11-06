---
id: ADR-0002
title: Data model, UUID keys & session snapshot strategy
date: 2026-11-05
status: accepted
---

# ADR-0002: Data model, UUID keys & session snapshot strategy

## Context

- TASK-0004 (local persistence foundation) needs the schema decisions behind
  the behaviors in `docs/specs/` (plan/exercise ordering, set-level data,
  skipped/added sets, session statuses, self-contained session snapshots,
  soft delete) before the drift tables can be written. Storage engine: drift
  (ADR-0001).
- Constraints: local-first, local-only for now (optional sync may come later
  but must never be a hard requirement); Android-only target; history must be
  immune to later plan edits/deletion; a running session is a valid DB record.
- Naming: the glossary now defines **Exercise** as the immutable, reusable
  definition; "planned exercise" / "performed exercise" are entries that
  reference it (resolves the naming overlap).

## Decision

Entity-level model (implemented as drift table classes; no SQL is duplicated
here — the code is the source of truth):

- **exercises** — immutable definitions: `id`, `name`, `description`,
  `tracking_kind` (`reps_weight` | `time` | `distance`), optional metadata
  (trained muscle/area, color), `deleted_at`. Never updated in place; any
  change is copy-based (a new exercise). Soft delete only hides an exercise
  from pickers — plans and sessions keep referencing it.
- **plans** — `id`, `name`, `position`, `deleted_at`.
- **planned_exercises** — `id`, `plan_id`, `exercise_id`, `position`,
  `deleted_at`.
- **planned_sets** — `id`, `planned_exercise_id`, `position`, planned value
  columns (`reps` / `duration_seconds` / `distance` / `weight`; which are used
  follows the exercise's `tracking_kind`). Sets are first-class rows, not a
  JSON blob, because the session flow needs per-set state.
- **sessions** — `id`, `plan_id` (link is kept even if the plan is later soft
  deleted), `plan_name_snapshot` (display name when the plan is gone/renamed),
  `status` (`running` | `completed` | `ended`), `started_at`, `finished_at`
  (epoch millis), `deleted_at`.
- **performed_exercises** — `id`, `session_id`, `planned_exercise_id` (used for
  save-back to the plan), `exercise_id` (immutable reference — no name copy
  needed), `position` (performed order, incl. session reordering).
- **performed_sets** — `id`, `performed_exercise_id`, `position`, planned value
  columns, actual value columns (`reps` / `weight` / `duration_seconds` /
  `distance`), `status` (`done` | `skipped`).

Key rules:

1. **UUIDs for all primary keys** (text columns, UUIDv4), everywhere. Ordering
   is always a separate integer `position` column, rewritten on explicit
   reorder. Rationale: local-only today, but UUIDs keep an optional future sync
   collision-free; the storage/index cost is negligible at this scale.
2. **Session snapshot = full copy at start** of the plan link + plan name +
   planned exercise/set rows into session-owned tables. Exercise definitions
   are referenced (`exercise_id`), never copied, because they are immutable.
   Save-back to the plan maps through `planned_exercise_id`.
3. **Soft delete** = nullable `deleted_at` on plans, planned exercises,
   exercises, and sessions (glossary default).
4. **Session status** as an enum column; total session time is computed from
   `started_at`/`finished_at` wall-clock, not stored separately.

## Alternatives Considered

- **Integer autoincrement IDs** — simpler and slightly faster, but rejected:
  any future optional sync would risk ID collisions; UUIDs were chosen
  deliberately for all IDs.
- **Sets as a JSON column on the exercise row** — rejected: per-set
  done/skipped/actual state is core to the session flow; child rows are cleaner
  in drift.
- **Snapshot as references + diffs** (instead of copying plan rows) — rejected:
  later plan edits/deletion must never alter history (glossary rule), so the
  session owns copies.
- **Copying exercise definitions into snapshots** — rejected: exercises are
  immutable, so a reference is sufficient and always resolvable.
- **Naming the library entity "exercise type"** — considered; chose `Exercise`
  with the glossary defining planned/performed exercises as references to it.

## Consequences & Tradeoffs

- History integrity is structural: sessions never depend on mutable plan or
  exercise data.
- Save-back logic has a stable mapping (`planned_exercise_id`) and only touches
  performed exercises, per `docs/specs/workout-session.md`.
- Snapshot duplication is small (a session has a few dozen set rows at most).
- UUID text keys are slightly larger/slower to index than ints — irrelevant at
  this app's scale.
- Position rewrites on reorder touch all rows of the list — trivial at this
  scale and keeps ordering logic dead simple.

## Implementation Notes (TASK-0004, 2026-11-06)

Two schema details were decided during implementation and live in the code
(the code remains the source of truth for the schema):

- `performed_sets.status` has a third value **`pending`** in addition to
  `done` | `skipped`: sets copied from the plan at session start are neither
  done nor skipped yet. The column stays non-nullable; ending a session marks
  all still-`pending` sets `skipped`.
- `performed_sets` gained a nullable **`planned_set_id`** origin column (link
  to the planned set a performed set was copied from, `setNull` on removal) so
  save-back on completion writes performed values onto exactly that planned
  set. Sets added during a session have `planned_set_id = null` and are
  appended to the plan's exercise on completion.

## Code Entry Points

- `lib/data/tables/*.dart` — drift table classes implementing the entities
  above: `exercises.dart`, `plans.dart`, `planned_exercises.dart`,
  `planned_sets.dart`, `sessions.dart`, `performed_exercises.dart`,
  `performed_sets.dart` (UUID text PKs, integer `position` columns,
  int enum converters, `deleted_at` soft-delete columns).
- `lib/data/database.dart` — `AppDatabase` (`@DriftDatabase`).
- `lib/data/repositories/*.dart` — repositories implementing the snapshot and
  soft-delete rules.
