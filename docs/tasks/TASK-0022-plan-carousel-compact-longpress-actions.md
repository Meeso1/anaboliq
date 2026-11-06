---
id: TASK-0022
title: Compact plan carousel panels; plan actions (rename etc.) under long-press on plan name
query: status:open type:feature priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: dcad0dbefb4743f4e00c6ca9c6cb9ff5d7ce2a3d
entry_points:
  - lib/features/plans/widgets/plan_carousel.dart
  - lib/features/plans/plans_screen.dart
---

# TASK-0022: Smaller plan carousel panels + long-press actions on plan name

## Context / Description

Feedback from emulator testing: the plan panels (cards) in the top carousel are
too large and crowd the exercise list. Make the panels more compact, and move
secondary plan actions (at least rename; likely also delete/reorder entry
points) behind a **long-press on the plan name**, so the panel surface stays
clean.

## Scope & Acceptance Criteria

- [ ] Plan carousel panels are visibly more compact (less vertical space;
      exercise list gets more room). Exact sizing is a minor decision.
- [ ] Long-press on the plan name opens an actions menu/sheet with at least
      rename and delete (and reorder-mode entry per TASK-0017 placement).
- [ ] Creating a plan, selecting a plan, and starting a workout remain easily
      reachable (not hidden behind the long-press).
- [ ] Widget tests: panels render compact; long-press opens the actions menu;
      rename/delete still work from it.

## Notes / Resolution

- Interaction pattern must stay consistent with the explicit-action
  philosophy of docs/specs/workout-plans.md (no accidental reorder/delete).
