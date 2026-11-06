---
id: TASK-0014
title: Plan screen exercise tiles show only the set count (hide tracking type and set values)
query: status:done type:feature priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: 57d917b6f522642947392ac83eb572763e0a5596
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

- [x] Planned-exercise tile on the plan screen shows: exercise name + number of
      sets (e.g. "Bench press · 3 sets"). No tracking-kind label, no per-set
      values.
- [x] Set values remain visible/editable in the set editor sheet (opened via
      the tile's edit action) — only the tile summary is simplified.
- [x] Widget test asserting the tile renders name + set count and not the
      tracking kind / values.

## Notes / Resolution

- Implemented in `planned_exercise_tile.dart`: the subtitle is now only
  `_setCountLabel()` (`"2 sets"` / `"1 set"`); the tracking-kind label and the
  per-set value summary (`_setSummary`, `_formatValue`) were removed. Tapping
  the tile still opens the set editor sheet with the full values.
- Widget test "TASK-0014: planned-exercise tile shows only the exercise name
  and the set count — values stay in the set editor" asserts the name and
  `"2 sets"` render and that the kind label and value labels do not, and that
  the editor still shows the values.
- The full set detail stays one tap away in the editor; history/session views
  are unaffected (see TASK-0020 note: history detail keeps full values).
