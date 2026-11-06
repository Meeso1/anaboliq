---
id: TASK-0014
title: Plan screen exercise tiles show only the set count (hide tracking type and set values)
query: status:open type:feature priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: dcad0dbefb4743f4e00c6ca9c6cb9ff5d7ce2a3d
entry_points:
  - lib/features/plans/widgets/planned_exercise_tile.dart
---

# TASK-0014: Plan exercise tiles show only the set count

## Context / Description

Feedback from emulator testing of the plan screen: an exercise entry in a plan
currently also shows the exercise's tracking type (reps/time/distance) and the
per-set values. That is noise on the plan screen — the plan view should show
just the exercise name and how many sets it has.

## Scope & Acceptance Criteria

- [ ] Planned-exercise tile on the plan screen shows: exercise name + number of
      sets (e.g. "Bench press · 3 sets"). No tracking-kind label, no per-set
      values.
- [ ] Set values remain visible/editable in the set editor sheet (opened via
      the tile's edit action) — only the tile summary is simplified.
- [ ] Widget test asserting the tile renders name + set count and not the
      tracking kind / values.

## Notes / Resolution

- The full set detail stays one tap away in the editor; history/session views
  are unaffected (see TASK-0020 note: history detail keeps full values).
