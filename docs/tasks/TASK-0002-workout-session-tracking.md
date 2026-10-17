---
id: TASK-0002
title: Workout session tracking (in-workout flow)
query: status:open type:feature priority:high
created: 2026-10-17
updated: 2026-10-17
specs:
  - docs/specs/workout-session.md
  - docs/specs/workout-plans.md
  - docs/specs/domain-glossary.md
adrs: []
spec_commit: ad16248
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
- [ ] Save at the end: record the session in history and update the source plan with performed exercises only (plan order unchanged; not-done exercises untouched; added sets persisted).
- [ ] Discard path: ending without saving does not record the session.
- [ ] Unit tests for save-back rules (performed-only updates, order preservation) and session snapshotting.

## Notes / Resolution

- Depends on TASK-0004 (persistence) and TASK-0001 (entry point from plan screen).
- Native foreground service + sound likely needs its own ADR (plugin/bridge
  choice); create it via `manage-adr` when implementation starts.
- Open questions from the spec (abandoned sessions, skipped sets on save) are
  recorded in `docs/specs/workout-session.md` and can be resolved during this
  task.
