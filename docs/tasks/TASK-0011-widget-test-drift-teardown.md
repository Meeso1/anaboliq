---
id: TASK-0011
title: Shared widget-test teardown helper for drift watch-stream timers
query: status:done type:tech-debt priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/domain-glossary.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: aa1a22db1ecd42483b8b5e3d1be689f2703fbfa5
entry_points:
  - test/helpers.dart
  - test/features/exercises/exercise_picker_test.dart
  - test/features/plans/plans_screen_test.dart
---

# TASK-0011: Shared widget-test teardown helper for drift watch-stream timers

## Context / Description

Discovered while implementing TASK-0005 widget tests: when a drift reactive
query (`watch()`) is cancelled — which happens automatically when a
`ProviderScope` is disposed during widget-tree teardown — drift schedules an
internal zero-duration timer
(`StreamQueryStore.markAsClosed` → `FakeTimer` in `fake_async`). Because the
timer is created during the *automatic* teardown after the test body ends,
flutter_test's pending-timer invariant fails with "A Timer is still pending
even after the widget tree was disposed", and the test appears to hang until
the pump timeout.

TASK-0005 worked around this per-test with a `drainTeardownTimers` helper
(`tester.pumpWidget(const SizedBox.shrink())` + a 1 ms `pump`) that unmounts
the tree and fires the timer while the test's fake-async zone is still active.

## Observed Friction

- Every widget test that mounts a `ProviderScope` over drift watch streams
  must remember to call the helper, or the test fails/hangs at teardown.
- The helper is currently duplicated inline in
  `test/features/exercises/exercise_picker_test.dart`; all upcoming features
  (plans, sessions, history) will need the same boilerplate.

## Affected Entry Points

- `test/helpers.dart` — natural home for the shared helper.
- `test/features/exercises/exercise_picker_test.dart` — first consumer.
- Future: `test/features/plans/`, `test/features/session/` widget tests.

## Proposed Improvement

- Move `drainTeardownTimers` (or a more descriptive name, e.g.
  `unmountTreeAndDrainTimers`) into `test/helpers.dart` with a doc comment
  explaining the drift timer behavior.
- Replace the inline copy in the exercise picker test.
- Document the gotcha in the dev-workflow or testing notes so new widget
  tests use it from the start.

## Scope & Acceptance Criteria

- [x] Shared teardown helper added to `test/helpers.dart`.
- [x] Exercise picker test uses the shared helper.
- [x] All existing widget tests still pass.

## Notes / Resolution

- **Resolved 2026-11-06 during TASK-0001 implementation.**
- `unmountTreeAndDrainTimers(WidgetTester tester)` added to
  `test/helpers.dart` with a doc comment explaining the drift timer behavior
  (pump `SizedBox.shrink` to unmount the tree + a 1 ms pump to fire the
  `FakeTimer` while the fake-async zone is still active).
- Replaced the inline `drainTeardownTimers` copy in
  `test/features/exercises/exercise_picker_test.dart`.
- The TASK-0001 plan-screen widget tests
  (`test/features/plans/plans_screen_test.dart`) use the shared helper from
  the start — every test ends with `await unmountTreeAndDrainTimers(tester)`.
- Gotcha for future widget tests: **always** call the helper at the end of
  the test body, even on the happy path; otherwise teardown appears to hang
  until the pump timeout.
- Discovered 2026-11-06 during TASK-0005 implementation; see TASK-0005
  resolution notes.
