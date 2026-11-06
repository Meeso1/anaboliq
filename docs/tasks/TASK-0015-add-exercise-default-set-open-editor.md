---
id: TASK-0015
title: Adding an exercise to a plan creates a non-empty default set and opens the editor immediately
query: status:open type:feature priority:high
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0004-state-management-riverpod.md
spec_commit: dcad0dbefb4743f4e00c6ca9c6cb9ff5d7ce2a3d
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

- [ ] Picking an exercise in the add-exercise picker creates the planned
      exercise with exactly 1 planned set (never zero sets).
- [ ] The default set values are sensible per tracking kind (minor decision,
      e.g. reps+weight: 8 reps @ 0 (bodyweight/empty) kg; time: 60 s; distance:
      1000 m) — document the chosen defaults in the task resolution.
- [ ] Immediately after adding, the set editor sheet for the new planned
      exercise opens automatically.
- [ ] Widget test: add exercise via picker → plan detail has 1 set with the
      default values → editor sheet is shown.

## Notes / Resolution

- Related follow-up: TASK-0016 (derive these defaults from past sessions).
- The picker currently creates one empty `PlannedSetInput()` (TASK-0001
  decision); this task replaces that with the default-valued set.
