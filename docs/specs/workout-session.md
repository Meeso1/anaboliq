---
title: Workout Session Tracking
status: draft
updated: 2026-11-06
related_adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0003-native-foreground-service-timer.md
---

# Workout Session Tracking

## Overview

The user tracks a workout in progress based on a plan. The session is a
copy-on-start snapshot of the plan that the user can adjust freely (order,
exercises, sets, actual reps/weight) without affecting the plan. Session state
is persisted continuously — a running session is a valid database record that
survives app restarts. When the workout is done, the user can complete the
session, which writes the performed exercises back to the plan; alternatively,
the session can be ended early, recording not-done work as skipped.

## Code Entry Points

- `lib/data/repositories/sessions_repository.dart` — session lifecycle
  (snapshot at start, complete with save-back, end with skip-marking) and
  in-progress mutations, including the one-by-one set-done ordering rule and
  the timer-timestamp bookkeeping of ADR-0003.
- `lib/data/tables/sessions.dart`, `performed_exercises.dart`,
  `performed_sets.dart` — the underlying drift tables (ADR-0002; schema v2
  added the nullable `timer_started_at`/`timer_ends_at` columns to
  performed_sets).
- `lib/features/session/session_start_screen.dart` — the pre-start
  adjustment view (`/session/new?planId=...`): reorder (explicit mode,
  same reorder icon as the plan screen — TASK-0017 convention, TASK-0018)
  and remove exercises for this session only.
- `lib/features/session/session_screen.dart` — the in-workout screen
  (`/session/:id`): performed exercises in performed order, per-set
  done/skip/edit actions, add-set, explicit reorder mode, live countdowns
  recomputed from the persisted timestamps, elapsed session time, and the
  complete/end actions.
- `lib/features/session/providers/session_providers.dart` — session detail
  stream, running-session stream and `SessionController` (ADR-0004 intent
  layer; wires the repository and the ADR-0003 timer service).
- `lib/features/session/models/session_models.dart` — feature-layer DTOs
  (TASK-0010 convention).
- `lib/services/workout_timer_service.dart` — the ADR-0003 timer service
  interface + platform-channel wrapper.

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
  - The remaining time is always derived from the recorded start/end
    timestamps (persisted with the session), so the correct state is shown even
    after app restarts; the native end signal is an alert, not the source of
    truth. The signal uses a normal notification sound and importance — on a
    silent device no sound plays, which is acceptable (see ADR-0003).
- Exercise details can be edited during the session (e.g. 8 reps were planned
  but 7 were done — the user logs the actual number). Editing is possible both
  before and after a set is marked as done.
- Individual sets can be skipped (marked as not done).
- Sets can be added to an exercise during the session.
- Total elapsed session time is tracked and visible during the whole workout.

### Session persistence

- Session state is saved to the database continuously as the workout
  progresses; a running session is a valid database state, not an
  in-memory-only thing.
- A running session survives app restarts and crashes: reopening the app offers
  the running session again.
- A running session is visible in history (see
  [session-history.md](session-history.md)) and can be continued (resumed) or
  ended from there.

### Completing & saving

- When the workout is complete, the user saves the session, marking it
  **completed**.
- Saving records the session in history and updates the source plan with the
  exercises that were performed:
  - Performed values (actual reps, weight, sets) are written over the planned
    values of the corresponding plan exercises.
  - Sets added during the session are persisted to the plan's exercise.
  - The plan's exercise order is not changed by saving.
  - Exercises that were not done are not updated in the plan.

### Ending a session without completing

- The user can end a running session at any point instead of completing it,
  marking it **ended**.
- Ending records the session in history with all not-done exercises/sets
  marked as skipped.
- Ending does not update the plan (not-done exercises are not written back).

## Domain Rules & Constraints

- A session is a snapshot of the plan at start; plan edits during a session do
  not affect the running session.
- Session changes never propagate to the plan until the user explicitly saves.
- Saving updates only exercises that were performed; skipped sets remain in the
  plan unchanged (only performed values are written).
- Total session time is elapsed wall-clock time from session start until the
  session is completed or ended.
- Timer end-signals and the persistent notification must work in the
  background and with the screen locked (native foreground service).
- Session state is always persisted; there is no path that discards session
  data. Ending a session marks not-done exercises/sets as skipped and does not
  update the plan.