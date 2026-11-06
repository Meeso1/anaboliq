---
id: TASK-0018
title: Explicit reorder mode for exercises on the start-workout (pre-start) screen
query: status:done type:feature priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
spec_commit: e476b86635d150c51adae97d6ffdedb7dfcf72fb
entry_points:
  - lib/features/session/session_start_screen.dart
  - lib/features/session/providers/session_providers.dart
---

# TASK-0018: Reorder exercises on the pre-start screen

## Context / Description

The session spec requires pre-start adjustments (reorder/remove exercises for
this session only), and TASK-0002 implemented removal + reorder on the
pre-start screen. Feedback from emulator testing: reordering there is not
discoverable / not available as an explicit mode like elsewhere. Add an
explicit reorder-mode toggle on the start-workout screen, consistent with the
plan screen's reorder mode (same icon, see TASK-0017).

## Scope & Acceptance Criteria

- [x] Start-workout screen has an explicit reorder-mode toggle (same reorder
      icon as the plan screen per TASK-0017); drag-to-reorder is only active
      in that mode.
- [x] Reordering there only changes the session's performed-exercise order,
      never the plan.
- [x] Widget test: toggle enables reorder; a drag reorder updates the
      session's performed order and leaves the plan unchanged.

## Notes / Resolution

- Uses the same deprecated `onReorder` workaround as TASK-0001/TASK-0002
  (TASK-0012 tracks the eventual migration).
- Resolved 2026-11-06: TASK-0002 already had the explicit reorder-mode toggle
  (`preStartReorderToggle`/`preStartReorderDone`, drag handles only inside
  the mode, order applied to the session snapshot at start via
  `orderedPlannedExerciseIds`); the missing piece was the TASK-0017 icon
  convention — the app-bar toggle used `Icons.swap_vert` and is now
  `Icons.reorder` like the plan screen's reorder entries, so the mode is
  discoverable as "the reorder entry" everywhere.
- New widget tests in `test/features/session/session_start_screen_test.dart`
  (shared `dragBelow` helper, TASK-0011): toggle enables/disables the mode
  (drag handles appear, remove buttons hidden) and a drag reorder becomes
  the persisted performed order while the plan's planned order stays
  unchanged.
