---
id: TASK-0001
title: Plan management screen (create/edit workout plans)
query: status:open type:feature priority:high
created: 2026-10-17
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
  - docs/specs/domain-glossary.md
adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
spec_commit: 80136f037c7687c1032f57caa0927cd79426ae61
entry_points:
  - lib/main.dart
---

# TASK-0001: Plan management screen (create/edit workout plans)

## Context / Description

Implements the first core capability of the app: creating and editing "loose"
workout plans (no day/program grouping). Behavior is specified in
`docs/specs/workout-plans.md`; this task covers the UI and view-model work on
top of the storage layer from TASK-0004.

## Scope & Acceptance Criteria

- [ ] Plan carousel: horizontal scrolling between plans near the top of the screen (below app bar, above the exercise list); exercise list below scrolls vertically and shows the selected plan.
- [ ] Create a new (empty) plan.
- [ ] Rename a plan.
- [ ] Reorder plans via an explicit reorder mode (no accidental drag reordering).
- [ ] Delete a plan with confirmation (soft delete).
- [ ] Add an exercise to a plan (button at the bottom of the exercise list).
- [ ] Edit an exercise (sets, reps/duration, weight, etc.).
- [ ] Delete an exercise with confirmation (soft delete).
- [ ] Reorder exercises within a plan via an explicit reorder mode.
- [ ] Entry point to start a session from the selected plan (navigation only; session behavior is TASK-0002).
- [ ] Widget tests for plan selection, reorder mode gating, and delete confirmations.

## Notes / Resolution

- Depends on TASK-0004 (persistence).
- The add-exercise flow uses the exercise picker/library from TASK-0005.
- The "start workout" action itself is scoped to TASK-0002.
