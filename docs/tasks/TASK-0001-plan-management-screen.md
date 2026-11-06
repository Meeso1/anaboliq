---
id: TASK-0001
title: Plan management screen (create/edit workout plans)
query: status:done type:feature priority:high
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
spec_commit: aa1a22db1ecd42483b8b5e3d1be689f2703fbfa5
entry_points:
  - lib/features/plans/plans_screen.dart
  - lib/features/plans/providers/plans_providers.dart
  - lib/features/plans/models/plan_summary.dart
  - lib/features/plans/models/plan_detail.dart
  - lib/features/plans/widgets/plan_carousel.dart
  - lib/features/plans/widgets/planned_exercise_tile.dart
  - lib/features/plans/widgets/planned_exercise_reorder_list.dart
  - lib/features/plans/widgets/set_editor_sheet.dart
  - lib/features/plans/widgets/plan_name_dialog.dart
  - lib/features/plans/widgets/confirm_delete_dialog.dart
  - lib/features/session/session_placeholder.dart
  - lib/app.dart
  - lib/data/repositories/plans_repository.dart
---

# TASK-0001: Plan management screen (create/edit workout plans)

## Context / Description

Implements the first core capability of the app: creating and editing "loose"
workout plans (no day/program grouping). Behavior is specified in
`docs/specs/workout-plans.md`; this task covers the UI and view-model work on
top of the storage layer from TASK-0004.

## Scope & Acceptance Criteria

- [x] Plan carousel: horizontal scrolling between plans near the top of the screen (below app bar, above the exercise list); exercise list below scrolls vertically and shows the selected plan.
- [x] Create a new (empty) plan.
- [x] Rename a plan.
- [x] Reorder plans via an explicit reorder mode (no accidental drag reordering).
- [x] Delete a plan with confirmation (soft delete).
- [x] Add an exercise to a plan (button at the bottom of the exercise list).
- [x] Edit an exercise (sets, reps/duration, weight, etc.).
- [x] Delete an exercise with confirmation (soft delete).
- [x] Reorder exercises within a plan via an explicit reorder mode.
- [x] Entry point to start a session from the selected plan (navigation only; session behavior is TASK-0002).
- [x] Widget tests for plan selection, reorder mode gating, and delete confirmations.

## Notes / Resolution

- **Implemented 2026-11-06.** All acceptance criteria met; `flutter analyze`
  clean, all 47 tests pass (old + new).
- Repository layer (from TASK-0004) required no schema changes; the
  repositories already exposed watch streams and mutations. DB access stays
  in `lib/data/repositories/` (ADR-0004 layering).
- Feature structure (`lib/features/plans/`):
  - `plans_screen.dart` — the screen wired into the shell at `/plans`,
    replacing the placeholder. Carousel below the app bar; exercise list
    below the carousel; `_PlanActionBar` bottom bar with Start workout +
    Add exercise; explicit reorder modes for plans (replaces the carousel
    with a vertical `PlanReorderList`) and for exercises
    (`PlannedExerciseReorderList`).
  - `providers/plans_providers.dart` — `plansListProvider` (watch stream →
    DTOs), `selectedPlanIdProvider` (in-memory family Notifier, defaults to
    position 0), `planDetailProvider` (per-plan detail stream), and
    `PlansController` (create/rename/delete/reorder/add exercise/set
    update/delete set/delete planned exercise/reorder exercises).
  - `models/plan_summary.dart`, `models/plan_detail.dart` — plain-Dart DTOs
    per the TASK-0010 convention (providers never expose drift row types).
  - `widgets/` — `PlanCarousel`, `PlanReorderList`, `PlannedExerciseTile`,
    `PlannedExerciseReorderList`, `SetEditorSheet` (bottom sheet with
    add/remove set rows and per-set field editing; dismissible),
    `PlanNameDialog` (create/rename), `ConfirmDeleteDialog` (shared
    destructive-action confirmation).
  - `showExercisePicker` (TASK-0005) opens from the bottom action bar;
    picking appends a planned exercise with one empty `PlannedSetInput`
    (positions append; values are edited in the set editor).
- "Start workout" pushes `/session/new?planId=<uuid>` outside the shell
  (ADR-0005); `lib/features/session/session_placeholder.dart` is a clearly
  marked TASK-0002 placeholder (no shell nav bar on the route).
- Selected plan kept in-memory (Notifier), defaulting to the first plan by
  position; not persisted across restarts (minor decision, spec allows).
- Repository additions: `renamePlan`, `reorderPlans`, `updatePlannedSet`,
  `deletePlannedSet`, `deletePlannedExercise` (soft), `reorderPlannedExercises`
  — all in `lib/data/repositories/plans_repository.dart`.
- Widget tests: `test/features/plans/plans_screen_test.dart` (11 tests) —
  plan selection switching the exercise list; reorder-mode gating (both plan
  and exercise modes; drags outside the mode are no-ops); plan/exercise
  delete confirmations (cancel vs confirm, soft-delete rows asserted in the
  DB); add-exercise flow through the picker; set editor editing/removing/
  adding sets; create/rename validation; session route push.
- **Framework note:** `ReorderableListView.onReorderItem` (the replacement
  for the deprecated `onReorder`) never fires for custom
  `ReorderableDragStartListener` handles in this Flutter version — verified
  by an isolation test; the screens use `onReorder` with a documented
  `// ignore: deprecated_member_use`. Widget-test drags must be *stepped*
  gestures with pumps (see `dragBelow` in `test/helpers.dart`); a single
  `tester.drag` lands in the drop-index dead zone.
- Folded-in tech debt: TASK-0010 (DTO convention codified in ADR-0004 and
  applied here) and TASK-0011 (shared `unmountTreeAndDrainTimers` test
  helper used by all these widget tests).

## Notes / Resolution

- Depends on TASK-0004 (persistence).
- The add-exercise flow uses the exercise picker/library from TASK-0005.
- The "start workout" action itself is scoped to TASK-0002.
