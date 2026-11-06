---
id: TASK-0015
title: Adding an exercise to a plan creates a non-empty default set and opens the editor immediately
query: status:done type:feature priority:high
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0004-state-management-riverpod.md
spec_commit: 57d917b6f522642947392ac83eb572763e0a5596
entry_points:
  - lib/features/plans/plans_screen.dart
  - lib/features/plans/providers/plans_providers.dart
  - lib/features/plans/widgets/set_editor_sheet.dart
  - lib/features/exercises/widgets/exercise_picker.dart
---

# TASK-0015: Add-exercise flow — default set + immediate editor

## Context / Description

Feedback from emulator testing: adding an exercise to a plan currently creates
it with an empty set (or zero sets), which is not a usable state. The
exercise should be added with one set carrying default values appropriate to
its tracking kind, and the set editor should open right away so the defaults
can be changed immediately.

## Scope & Acceptance Criteria

- [x] Picking an exercise in the add-exercise picker creates the planned
      exercise with exactly 1 planned set (never zero sets).
- [x] The default set values are sensible per tracking kind (minor decision,
      e.g. reps+weight: 8 reps @ 0 (bodyweight/empty) kg; time: 60 s; distance:
      1000 m) — document the chosen defaults in the task resolution.
- [x] Immediately after adding, the set editor sheet for the new planned
      exercise opens automatically.
- [x] Widget test: add exercise via picker → plan detail has 1 set with the
      default values → editor sheet is shown.

## Notes / Resolution

- Chosen defaults (minor decision): **reps + weight → 8 reps @ 0 kg** (0 kg =
  bodyweight / not yet specified), **time → 60 s**, **distance → 1000 m**.
- Defaults live in exactly one place:
  `lib/features/plans/models/planned_set_defaults.dart`
  (`defaultPlannedSetInput(trackingKind)`) so TASK-0016 can replace the body
  with last-performed-value derivation without touching callers.
- `PlansController.addPlannedExercise` now passes
  `[defaultPlannedSetInput(kind)]` (repository still accepts arbitrary
  `PlannedSetInput` lists and keeps its empty default for other callers) and
  returns the new planned exercise's id; a one-shot
  `PlansController.getPlanDetail` resolves the fresh row as DTOs.
- `PlansScreen._addExercise` opens `showSetEditor` for the new planned
  exercise immediately after the insert (TASK-0015).
- Widget test "add-exercise flow: picking an exercise creates one default set
  and opens the set editor right away" covers picker → 1 default set (DB +
  editor field values) → auto-opened editor → tile shows "1 set".
