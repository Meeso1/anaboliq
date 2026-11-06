---
id: TASK-0017
title: Reorder buttons — placement and unified icon
query: status:done type:feature priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: 57d917b6f522642947392ac83eb572763e0a5596
entry_points:
  - lib/features/plans/plans_screen.dart
  - lib/features/plans/widgets/plan_carousel.dart
  - lib/features/plans/widgets/planned_exercise_reorder_list.dart
---

# TASK-0017: Reorder buttons placement and unified icon

## Context / Description

Feedback from emulator testing: the plan-reorder and exercise-reorder buttons
sit next to each other and look different, which is confusing. Both should
use the same "horizontal lines" reorder icon, and the exercise-reorder button
should move near the bottom of the exercise list, next to the add-exercise
button.

## Scope & Acceptance Criteria

- [x] Both reorder-mode toggles use the same reorder icon (the "horizontal
      lines" icon currently used for exercise reordering).
- [x] Exercise-reorder toggle is placed near the bottom of the exercise list,
      next to the add-exercise button — not adjacent to the plan-reorder
      toggle.
- [x] Plan-reorder toggle stays associated with the plan carousel area.
- [x] Widget test: both toggles present with the same icon; exercise toggle
      located in the bottom action area.

## Notes / Resolution

- Both reorder entries now use `Icons.reorder`: the exercise toggle is an
  icon button in the bottom action bar (`_PlanActionBar`, key
  `planActionBar`) right next to the add-exercise button, and the plan
  reorder entry is a ListTile with the same icon inside the plan actions
  sheet (TASK-0022 long-press) — the plan-reorder control thereby stays
  associated with the carousel area and the two toggles are never adjacent.
  The plan reorder mode's "Done" check button remains in the app bar; the
  exercise toggle itself flips to the "Done" check while its mode is active.
- The app-bar `plansReorderToggle` (`Icons.swap_vert`) was removed. The
  reorder entry only appears when there is more than one plan/exercise.
- Widget test "TASK-0017: both reorder entries use the same icon and the
  exercise-reorder toggle sits in the bottom action bar" asserts the
  toggle's location inside the bottom action bar, both icons, and the
  absence of the old app-bar toggle.
- Pure UI placement/icon change; reorder behavior itself (explicit mode,
  TASK-0001) is unchanged. See also TASK-0012 for the onReorderItem migration
  that applies to both lists.
