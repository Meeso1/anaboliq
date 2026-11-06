---
id: TASK-0024
title: In-workout session screen reorder toggle should use the shared reorder icon (TASK-0017 convention)
query: status:done type:tech-debt priority:low
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: affe293f73028a5a64fb98afaaab9d525f4ef2c8
entry_points:
  - lib/features/session/session_screen.dart
---

# TASK-0024: Unify the in-workout reorder toggle icon with the TASK-0017 convention

## Context / Description

TASK-0017 established `Icons.reorder` as the app-wide icon for explicit
reorder-mode entries (plan actions sheet + plan exercise toggle), and
TASK-0018 applied the same icon to the pre-start screen's reorder toggle.
The in-workout session screen's reorder toggle predates that convention
(TASK-0002) and still uses `Icons.swap_vert`, so one of the three
reorder-mode entries now deviates — the exact discoverability inconsistency
TASK-0017/0018 were fixing.

## Observed Friction

- Three reorder-mode toggles exist (plan actions sheet, plan exercise
  toggle, pre-start toggle) and all use `Icons.reorder`; the in-workout
  screen's `sessionReorderToggle` is the fourth and still uses
  `Icons.swap_vert` — inconsistent affordance for the same gesture-based
  mode.
- The convention is enforced only by comments at each call site; there is no
  shared constant or guard, so future screens can drift again.

## Affected Entry Points

- `lib/features/session/session_screen.dart` (AppBar reorder action, line
  ~318: `Icon(reorderMode ? Icons.check : Icons.swap_vert)`)

## Proposed Improvement

- Switch the in-workout toggle to `Icon(reorderMode ? Icons.check :
  Icons.reorder)` and extend the existing icon assertions (e.g. the
  TASK-0017 test in `test/features/plans/plans_screen_test.dart`, the
  session screen tests) so every reorder entry is pinned to `Icons.reorder`.
- Optionally introduce one shared constant (e.g. in a small shared widgets/
  constants location per ADR-0004's shared folder) referenced by all
  reorder toggles instead of relying on per-site comments.

## Trigger / Urgency

Low — pure polish; batch it with the next emulator-testing UX round (the
TASK-0019/0020/0021 session-screen work touches the same AppBar area, so it
is a natural ride-along).

## Resolution (2026-11-06)

Done as part of TASK-0020's session-screen redesign: the in-workout
reorder toggle now uses `Icon(reorderMode ? Icons.check : Icons.reorder)`
(`lib/features/session/session_screen.dart`), matching the plan actions
sheet, the plan exercise toggle and the pre-start screen. The session-screen
widget test pins the icon (`sessionReorderToggle` asserts `Icons.reorder`).
The icon is still enforced only by per-site comments/tests — the optional
shared constant was not introduced (no further drift observed; reopen a
task if a new reorder entry appears).
