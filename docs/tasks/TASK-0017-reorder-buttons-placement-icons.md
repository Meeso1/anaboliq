---
id: TASK-0017
title: Reorder buttons — placement and unified icon
query: status:open type:feature priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: dcad0dbefb4743f4e00c6ca9c6cb9ff5d7ce2a3d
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

- [ ] Both reorder-mode toggles use the same reorder icon (the "horizontal
      lines" icon currently used for exercise reordering).
- [ ] Exercise-reorder toggle is placed near the bottom of the exercise list,
      next to the add-exercise button — not adjacent to the plan-reorder
      toggle.
- [ ] Plan-reorder toggle stays associated with the plan carousel area.
- [ ] Widget test: both toggles present with the same icon; exercise toggle
      located in the bottom action area.

## Notes / Resolution

- Pure UI placement/icon change; reorder behavior itself (explicit mode,
  TASK-0001) is unchanged. See also TASK-0012 for the onReorderItem migration
  that applies to both lists.
