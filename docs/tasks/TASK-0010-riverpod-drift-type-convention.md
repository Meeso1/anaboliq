---
id: TASK-0010
title: Shared convention for Riverpod providers exposing drift-generated types
query: status:done type:tech-debt priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/domain-glossary.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: aa1a22db1ecd42483b8b5e3d1be689f2703fbfa5
entry_points:
  - lib/features/exercises/models/exercise_summary.dart
  - lib/features/exercises/providers/exercises_providers.dart
  - lib/features/plans/models/plan_summary.dart
  - lib/features/plans/models/plan_detail.dart
---

# TASK-0010: Shared convention for Riverpod providers exposing drift-generated types

## Context / Description

Discovered while implementing TASK-0005: `riverpod_generator` throws
`InvalidTypeException: The type is invalid and cannot be converted to code`
for any `@riverpod` provider whose signature references a type declared in
drift's generated `part` file (`lib/data/database.g.dart`) — e.g. the drift
`Exercise` data class. Types declared in normal libraries (e.g. `TrackingKind`
in `lib/data/tables/exercises.dart`) generate fine.

TASK-0005 worked around this with a feature-layer DTO (`ExerciseSummary`,
mapped from drift rows inside the provider/controller). This works, but the
convention is currently implicit and undocumented as an architectural rule.

## Observed Friction

- Every future feature provider that exposes drift rows will hit the same
  build failure: the plan detail stream (TASK-0001), session streams
  (TASK-0002/TASK-0003) all return drift data classes.
- Without a documented convention, each task may invent its own DTO shape
  (or worse, try to bend drift's codegen), causing inconsistent mappings.

## Affected Entry Points

- `lib/features/exercises/models/exercise_summary.dart` — the existing
  workaround (pattern to generalize).
- `lib/features/exercises/providers/exercises_providers.dart` — mapping from
  drift rows to DTOs.
- Future: `lib/features/plans/`, `lib/features/session/`, `lib/features/history/`.

## Proposed Improvement

- Decide and document the convention (e.g. in ADR-0004 or a new ADR): feature
  providers expose plain-Dart DTOs from `features/<feature>/models/`, mapped
  from drift rows in the feature layer; drift data classes never appear in
  `@riverpod` signatures.
- Optionally add a small shared mapping/DTO helper or doc template so new
  features follow the same shape.

## Scope & Acceptance Criteria

- [x] Convention documented (ADR-0004 update or new ADR).
- [x] ADR/spec references updated so TASK-0001 (plan screen) follows it from
  the start.

## Notes / Resolution

- **Resolved 2026-11-06 during TASK-0001 implementation.**
- Convention codified in ADR-0004 ("Feature-layer DTO convention" paragraph
  in the Decision section): feature providers expose plain-Dart DTOs mapped
  from drift rows inside the feature layer; drift data classes never appear
  in `@riverpod` signatures.
- TASK-0001 follows the convention from the start:
  - `lib/features/plans/models/plan_summary.dart` — `PlanSummary` DTO
    (carousel entries; includes an `isSoftDeleted` flag for the reorder
    list).
  - `lib/features/plans/models/plan_detail.dart` — `PlanDetail` +
    `PlannedExerciseSummary` DTOs, mapped from the repository's
    `PlanDetail`/`PlannedExerciseDetail` (drift rows joined to exercise
    definitions) and `ExerciseSummary`.
- Convention note also documented inline in the plan DTO files' doc comments.
- Discovered 2026-11-06 during TASK-0005 implementation; see TASK-0005
  resolution notes for the exact failure and workaround.
