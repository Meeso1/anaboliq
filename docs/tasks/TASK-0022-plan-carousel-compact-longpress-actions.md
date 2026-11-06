---
id: TASK-0022
title: Compact plan carousel panels; plan actions (rename etc.) under long-press on plan name
query: status:done type:feature priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: 57d917b6f522642947392ac83eb572763e0a5596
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

- [x] Plan carousel panels are visibly more compact (less vertical space;
      exercise list gets more room). Exact sizing is a minor decision.
- [x] Long-press on the plan name opens an actions menu/sheet with at least
      rename and delete (and reorder-mode entry per TASK-0017 placement).
- [x] Creating a plan, selecting a plan, and starting a workout remain easily
      reachable (not hidden behind the long-press).
- [x] Widget tests: panels render compact; long-press opens the actions menu;
      rename/delete still work from it.

## Notes / Resolution

- Sizing (minor decision): the carousel is now a 72 px-tall band (down from
  112 px) with name-only cards (160 px wide, `titleSmall`, max 2 lines,
  selected state via container color) — no inline action buttons on the
  panel.
- Long-press on the plan name (the card's whole surface) opens the new
  `plan_actions_sheet.dart` (`showPlanActionsSheet`) with Rename / Reorder
  plans (only when there is more than one plan, per TASK-0017) / Delete.
  Rename keeps the existing name dialog, delete keeps the confirmed soft
  delete; the screen dispatches the chosen `PlanAction`.
- Create-plan (app bar), plan selection (tap) and Start workout (bottom bar)
  are untouched and directly reachable.
- Widget test "TASK-0022: plan panels render compact; the long-press on the
  plan name opens the actions menu with working rename and delete" covers
  panel height (< 100 px), sheet contents, rename-from-menu, and
  delete-from-menu with confirmation.
- Interaction pattern stays consistent with the explicit-action philosophy
  of docs/specs/workout-plans.md (no accidental reorder/delete).
