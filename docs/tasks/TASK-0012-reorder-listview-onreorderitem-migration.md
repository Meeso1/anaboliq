---
id: TASK-0012
title: Migrate ReorderableListView.onReorder to onReorderItem when the framework fix lands
query: status:open type:tech-debt priority:low
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: aa1a22db1ecd42483b8b5e3d1be689f2703fbfa5
entry_points:
  - lib/features/plans/widgets/plan_carousel.dart
  - lib/features/plans/widgets/planned_exercise_reorder_list.dart
---

# TASK-0012: Migrate ReorderableListView.onReorder to onReorderItem when the framework fix lands

## Context / Description

Discovered while implementing TASK-0001 (plan/exercise reorder modes). The
Flutter version in use (v3.41+ era) deprecates `ReorderableListView.onReorder`
in favor of `onReorderItem` (which pre-adjusts `newIndex` for the removed
item). However, `onReorderItem` **never fires** for drags started from a
custom `ReorderableDragStartListener` handle inside the item's `leading`
slot — the callback is silently never invoked, breaking drag reordering
entirely. Verified empirically with an isolation widget test:
`onReorder` fires reliably for the identical widget tree, `onReorderItem`
does not.

## Observed Friction

- Both reorder widgets carry a documented
  `// ignore: deprecated_member_use` on `onReorder:` plus an explanation
  comment. The workaround is correct today but version-bound: a future
  Flutter release that fixes `onReorderItem` (or changes the ignore rule to
  an error) will require migrating both call sites.
- The manual `newIndex > oldIndex → newIndex -= 1` correction must be
  removed at the same time (the two callbacks have different index
  semantics).

## Affected Entry Points

- `lib/features/plans/widgets/plan_carousel.dart` (`PlanReorderList`)
- `lib/features/plans/widgets/planned_exercise_reorder_list.dart`
  (`PlannedExerciseReorderList`)
- Any future reorder UI (e.g. TASK-0002 session screens) that hits the same
  limitation.

## Proposed Improvement

When the Flutter SDK fixes `onReorderItem` for custom drag handles (or on the
next planned SDK upgrade, whichever comes first):

1. Switch both `ReorderableListView.builder` call sites to
   `onReorderItem`.
2. Remove the manual index correction in `_handleReorder` (the pre-adjusted
   index is already the direct target).
3. Remove the `// ignore: deprecated_member_use` and its explanatory
   comments.
4. Re-run the reorder widget tests in
   `test/features/plans/plans_screen_test.dart` (they assert the resulting
   DB order, so they will catch any semantics mismatch immediately).

## Scope & Acceptance Criteria

- [ ] Both call sites use `onReorderItem` without the ignore comment.
- [ ] Manual index correction removed.
- [ ] All plan-screen reorder tests pass unchanged.

## Notes / Resolution

- Trigger/urgency: **next Flutter SDK upgrade** — migrate proactively once
  the framework fix is confirmed, before the deprecation becomes an error.
- Discovered 2026-11-06 during TASK-0001; the empirical evidence is recorded
  in the TASK-0001 resolution notes.
