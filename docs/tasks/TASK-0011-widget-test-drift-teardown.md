---
id: TASK-0011
title: Shared widget-test teardown helper for drift watch-stream timers
query: status:open type:tech-debt priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/domain-glossary.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: f7dd5d23a948ea2753a0f14e25ea265576daa62a
entry_points:
  - test/helpers.dart
  - test/features/exercises/exercise_picker_test.dart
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

- [ ] Shared teardown helper added to `test/helpers.dart`.
- [ ] Exercise picker test uses the shared helper.
- [ ] All existing widget tests still pass.

## Notes / Resolution

- Trigger/urgency: **before TASK-0001** — its plan-screen widget tests will
  mount the same reactive stack.
- Discovered 2026-11-06 during TASK-0005 implementation; see TASK-0005
  resolution notes.
