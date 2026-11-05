---
id: TASK-0002
title: Workout session tracking (in-workout flow)
query: status:open type:feature priority:high
created: 2026-10-17
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
  - docs/specs/workout-plans.md
  - docs/specs/domain-glossary.md
  - docs/specs/session-history.md
adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0003-native-foreground-service-timer.md
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
spec_commit: 80136f037c7687c1032f57caa0927cd79426ae61
entry_points:
  - lib/main.dart
---

# TASK-0002: Workout session tracking (in-workout flow)

## Context / Description

Implements the second core capability: tracking a workout in progress based on
a plan, with session-only adjustments and save-back-to-plan on completion.
Behavior is specified in `docs/specs/workout-session.md`. Includes the Android
runtime requirements from `AGENTS.md`: persistent notification during a
session, and time-based exercise end-signals that work when backgrounded or
locked (native foreground service, not a Dart-side timer).

## Scope & Acceptance Criteria

- [ ] Pre-start adjustments: reorder/remove exercises for this session only, without modifying the plan.
- [ ] Mark exercises done in any order; multi-set exercises mark sets one-by-one in order within the exercise.
- [ ] Reorder exercises during the session (explicit action).
- [ ] Time-based exercises: start countdown, signal end with sound via native Android foreground service (works when backgrounded/locked); finish early/late independently of the countdown.
- [ ] Persistent notification while the session is running.
- [ ] Edit exercise details during the session (log actual reps/weight), both before and after a set is marked done.
- [ ] Skip individual sets (marked as not done).
- [ ] Add sets to an exercise during the session.
- [ ] Total elapsed session time tracked and visible throughout the workout.
- [ ] Continuous persistence: session state saved to the DB as the workout progresses; a running session survives app restarts and is offered again on reopen.
- [ ] Complete & save: mark session completed, record it in history, and update the source plan with performed exercises only (plan order unchanged; not-done exercises untouched; added sets persisted).
- [ ] End without completing: mark session ended, record all not-done exercises/sets as skipped, and do not update the plan.
- [ ] Resume: a running session can be continued from history (navigation/resumption flow).
- [ ] Unit tests for save-back rules (performed-only updates, order preservation), session snapshotting, and end-with-skipped behavior.

## Notes / Resolution

- Depends on TASK-0004 (persistence) and TASK-0001 (entry point from plan screen).
- Native foreground service + end-of-timer signal: decided in ADR-0003 —
  custom Kotlin foreground service, no AlarmManager dependency; the end signal
  is a normal-importance alert on top of persisted start/end timestamps (silent
  device ⇒ no sound, accepted).
- Former spec open questions are resolved: sessions are always persisted
  (running sessions are valid DB records, continuable from history, or ended
  with not-done work recorded as skipped), and skipped sets are kept in the
  plan on save.
