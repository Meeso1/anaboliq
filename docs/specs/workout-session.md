---
title: Workout Session Tracking
status: draft
updated: 2026-10-17
related_adrs: []
---

# Workout Session Tracking

## Overview

The user tracks a workout in progress based on a plan. The session is a
copy-on-start snapshot of the plan that the user can adjust freely (order,
exercises, sets, actual reps/weight) without affecting the plan. When the
workout is done, the user can save the session, which records it in history and
writes the performed exercises back to the plan.

## Code Entry Points

- _Not yet implemented._

## User Flows & Behavior

### Starting a session

- A session is started from the plan screen (see
  [workout-plans.md](workout-plans.md)).
- Before the session starts, the user can adjust it for this run only:
  - Reorder exercises.
  - Remove exercises.
  - These changes apply only to this session and never modify the plan.

### During the session

- Exercises can be marked as done in any order; out-of-order execution is
  allowed.
- When an exercise has multiple sets, its sets are marked done one-by-one, in
  order within that exercise.
- Exercises can be reordered during the session (explicit action, same
  philosophy as plan editing).
- Time-based exercises:
  - The user starts the timer for a time-based exercise; the remaining time
    counts down and the end of the time is signalled (sound). The signal must
    work while the app is backgrounded or the screen is locked — the countdown
    is driven by a native Android foreground service, not a Dart-side timer,
    and the session shows a persistent notification while running.
  - Independently of the countdown, the user can finish the exercise earlier
    or later than the signalled end.
- Exercise details can be edited during the session (e.g. 8 reps were planned
  but 7 were done — the user logs the actual number). Editing is possible both
  before and after a set is marked as done.
- Individual sets can be skipped (marked as not done).
- Sets can be added to an exercise during the session.
- Total elapsed session time is tracked and visible during the whole workout.

### Completing & saving

- When the workout is complete, the user can save the session.
- Saving records the session in history and updates the source plan with the
  exercises that were performed:
  - Performed values (actual reps, weight, sets) are written over the planned
    values of the corresponding plan exercises.
  - Sets added during the session are persisted to the plan's exercise.
  - The plan's exercise order is not changed by saving.
  - Exercises that were not done are not updated in the plan.
- If the user ends the app flow without saving, the session is discarded and is
  not recorded in history (open question — see below).

## Domain Rules & Constraints

- A session is a snapshot of the plan at start; plan edits during a session do
  not affect the running session.
- Session changes never propagate to the plan until the user explicitly saves.
- Saving updates only exercises that were performed; skipped sets remain in the
  plan unchanged (only performed values are written).
- Total session time is elapsed wall-clock time from session start until the
  session is saved/finished.
- Timer end-signals and the persistent notification must work in the
  background and with the screen locked (native foreground service).

## Open Questions

- Should abandoned/unsaved sessions be kept anywhere (e.g. as incomplete
  sessions in history), or is discarding them acceptable?
- Should skipped sets eventually be removed from the plan on save instead of
  being kept?