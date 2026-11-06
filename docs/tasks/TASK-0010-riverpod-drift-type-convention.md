---
id: TASK-0010
title: Shared convention for Riverpod providers exposing drift-generated types
query: status:open type:tech-debt priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/domain-glossary.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: f7dd5d23a948ea2753a0f14e25ea265576daa62a
entry_points:
  - lib/features/exercises/models/exercise_summary.dart
  - lib/features/exercises/providers/exercises_providers.dart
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

- [ ] Convention documented (ADR-0004 update or new ADR).
- [ ] ADR/spec references updated so TASK-0001 (plan screen) follows it from
  the start.

## Notes / Resolution

- Trigger/urgency: **before TASK-0001** — the plan screen is the next feature
  that builds reactive providers over drift rows.
- Discovered 2026-11-06 during TASK-0005 implementation; see TASK-0005
  resolution notes for the exact failure and workaround.
