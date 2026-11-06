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
  (`/session/:id`): a horizontal **pager with one page per performed
  exercise**, a top progress indicator (resolved/total exercises plus one
  dot per exercise), inline-editable set values, the bottom Done/Skip
  actions (first pending set of the current page), add-set per page,
  explicit reorder mode, live countdowns recomputed from the persisted
  timestamps, elapsed session time, the subtle end action and the Finish
  action (see the flows below).
- `lib/features/session/widgets/performed_exercise_page.dart` — one pager
  page: the exercise with its ordered set rows and their inline
  actual-value input fields plus countdown controls.
- `lib/features/session/session_summary_screen.dart` — the post-session
  summary view (`/session/:id/summary`, reached via Finish): the plan-name
  snapshot, the total elapsed time, the exercise/set counts, one read-only
  card per performed exercise, and the "Save changes to plan" toggle above
  the finish action (route and navigation entry wired by TASK-0020, content
  and toggle implemented by TASK-0021).
- `lib/features/session/providers/session_providers.dart` — session detail
  stream, running-session stream, `SessionController` (which also owns the
  notification sync below) and the pager's current-page notifier (ADR-0004
  intent layer; wires the repository and the ADR-0003 timer service).
- `lib/features/session/providers/workout_notification_sync.dart` —
  `WorkoutNotificationSync` (TASK-0019): maps the session state to the
  ADR-0003 foreground service's ongoing-notification content (elapsed,
  done/total exercises, current exercise, armed countdown), throttled to
  ~1/s; owned by the controller so it stops with the session.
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

- The in-workout screen is a **pager with one page per performed exercise**,
  navigated horizontally (swipe) or via the progress dots at the top. The
  current page is app state (not just widget state) so it survives the
  continuous persistence re-emissions.
- The top progress indicator shows the resolved/total exercise count (e.g.
  "2/5 done") and one dot per exercise — filled once the exercise is fully
  resolved, ringed on the current page.
- The bottom action bar offers **Done** and **Skip** for the **first pending
  set of the exercise on the current page**. Sets are still marked done
  one-by-one, in order within that exercise; the buttons simply target the
  next set that can be resolved on the visible page. When that exercise has
  no pending set, both actions are disabled (not hidden).
- Exercises can be marked as done in any order; out-of-order execution is
  allowed.
- Exercises can be reordered during the session (explicit mode, entered via
  the shared reorder icon — same philosophy and icon as plan editing).
- Actual set values are **inline input fields** on each set row (reps/weight,
  duration or distance per tracking kind), editable both before and after a
  set is marked as done. There is no separate edit dialog in the workout.
- Individual sets can be skipped (marked as not done) via the bottom Skip
  action.
- Sets can be added to an exercise during the session (per-page "Add set").
- Total elapsed session time is tracked and visible during the whole workout.
- The persistent notification while the workout runs (ADR-0003) carries the
  live session state: total elapsed time (replaced by the countdown, in an
  accent color, while a set timer is armed), the done/total exercise count
  (e.g. "2/5 done") and the current exercise — the exercise on the pager's
  current page (falling back to the first unresolved exercise when the page
  has no match). It refreshes on session-state changes and once per second
  for the elapsed time; the persisted timestamps stay the source of truth.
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
  - The countdown start/clear controls live on the exercise's page.
- Ending vs finishing the workout:
  - While sets are still pending, ending the session without completing is a
    small, non-intrusive action (text button in the app bar).
  - When every set is resolved (done or skipped), the bottom bar shows the
    prominent **Finish** action. It navigates to the session summary
    (`/session/:id/summary`), from which the session is completed or ended:
    a "Save changes to plan" switch sits directly above the finish action —
    ON completes the session with save-back to the plan, OFF ends it without
    saving. The session stays running on the summary screen; it becomes
    completed/ended (with `finished_at` set) only when the finish action is
    pressed, so back navigation still returns to the workout. Either way the
    foreground service stops and the app leaves the session flow for
    history, where the session now shows with its final status (TASK-0021).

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

- The completion decision is reached through the session summary: when no set
  is pending anymore, the workout's prominent Finish action opens
  `/session/:id/summary`, where the "Save changes to plan" switch (default
  ON) decides the outcome (TASK-0021): completing means pressing the finish
  action with the switch on.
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
  marking it **ended** — from the in-workout app bar action, from history, or
  via the summary's save-to-plan switch turned off ("Finish without
  saving").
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