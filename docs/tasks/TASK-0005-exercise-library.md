---
id: TASK-0005
title: Exercise library (custom exercise definitions)
query: status:in-progress type:feature priority:high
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
spec_commit: 80136f037c7687c1032f57caa0927cd79426ae61
entry_points:
  - lib/main.dart
---

# TASK-0005: Exercise library (custom exercise definitions)

## Context / Description

Plans are built from reusable, immutable **exercise** definitions (see
`docs/specs/domain-glossary.md` and ADR-0002). This task implements creating
custom exercises and picking existing ones when adding an exercise to a plan.
A seeded/hardcoded base exercise list may come later; for now only custom
exercises plus the picker are in scope.

## Scope & Acceptance Criteria

- [ ] Create a custom exercise: name, description, tracking kind (reps + weight / time / distance), optional metadata (trained muscle/area, color).
- [ ] Exercise picker used when adding an exercise to a plan: choose a previously defined exercise or create a custom one.
- [ ] Library list of defined exercises.
- [ ] Soft-delete an exercise from the library; existing plans/sessions referencing it are unaffected.
- [ ] Immutability enforced: no in-place editing of exercises (any future change is copy-based).
- [ ] Widget tests for the create flow, picker behavior, and soft delete.

## Notes / Resolution

- Depends on TASK-0004 (persistence) and ADR-0002 (data model).
- Consumed by TASK-0001 (add-exercise flow on the plan screen).
