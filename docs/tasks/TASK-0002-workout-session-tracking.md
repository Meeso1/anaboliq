---
id: TASK-0002
title: Workout session tracking (in-workout flow)
query: status:done type:feature priority:high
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
spec_commit: ec081ea3f895d9395c6517634d2e5b925dfd6307
entry_points:
  - lib/features/session/session_screen.dart
  - lib/features/session/session_start_screen.dart
  - lib/features/session/session_routes.dart
  - lib/features/session/providers/session_providers.dart
  - lib/features/session/models/session_models.dart
  - lib/features/session/widgets/performed_exercise_card.dart
  - lib/features/session/widgets/performed_set_edit_sheet.dart
  - lib/features/session/widgets/session_exercise_tile.dart
  - lib/services/workout_timer_service.dart
  - lib/services/providers.dart
  - lib/data/repositories/sessions_repository.dart
  - android/app/src/main/kotlin/com/meeso/anaboliq/WorkoutTimerService.kt
  - android/app/src/main/AndroidManifest.xml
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

- [x] Pre-start adjustments: reorder/remove exercises for this session only, without modifying the plan.
- [x] Mark exercises done in any order; multi-set exercises mark sets one-by-one in order within the exercise.
- [x] Reorder exercises during the session (explicit action).
- [x] Time-based exercises: start countdown, signal end with sound via native Android foreground service (works when backgrounded/locked); finish early/late independently of the countdown.
- [x] Persistent notification while the session is running.
- [x] Edit exercise details during the session (log actual reps/weight), both before and after a set is marked done.
- [x] Skip individual sets (marked as not done).
- [x] Add sets to an exercise during the session.
- [x] Total elapsed session time tracked and visible throughout the workout.
- [x] Continuous persistence: session state saved to the DB as the workout progresses; a running session survives app restarts and is offered again on reopen.
- [x] Complete & save: mark session completed, record it in history, and update the source plan with performed exercises only (plan order unchanged; not-done exercises untouched; added sets persisted).
- [x] End without completing: mark session ended, record all not-done exercises/sets as skipped, and do not update the plan.
- [x] Resume: a running session can be continued from history (navigation/resumption flow).
- [x] Unit tests for save-back rules (performed-only updates, order preservation), session snapshotting, and end-with-skipped behavior.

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

## Resolution (2026-11-06)

Implemented in full, all acceptance criteria met. Verification: `dart run
build_runner build --delete-conflicting-outputs` clean, `flutter analyze`
clean, `flutter test` 56/56 passing (46 pre-existing + 10 new), and
`flutter build apk --debug` succeeds (compile-checks the Kotlin service).

### Schema migration (v1 → v2)

- Added two nullable epoch-millis columns to `performed_sets`:
  `timer_started_at` and `timer_ends_at` (`lib/data/tables/
  performed_sets.dart`), `schemaVersion` bumped to 2 with a drift
  `from1To2` migration adding both columns (`lib/data/database.dart`).
- ADR-0003 rule: these timestamps are the single source of truth for
  remaining countdown time; the UI recomputes from them on every tick, and
  the native end signal is only an alert.

### Fixed platform-channel contract (Dart ⇄ Kotlin)

- Channel `com.meeso.anaboliq/workout_timer`, declared in
  `lib/services/workout_timer_service.dart` and
  `android/app/src/main/kotlin/com/meeso/anaboliq/WorkoutTimerService.kt`.
- Dart → native: `startSession` {sessionId}, `showTimer`
  {label, endTimeMillis}, `clearTimer` {}, `stopSession` {}.
- Native → Dart: `timerFinished` {label} — UI-refresh hint only.
- Dart never calls the channel from feature code: the
  `WorkoutTimerService` interface lives in `lib/services/`, injected into
  `SessionController` via a riverpod provider (ADR-0004). A fake
  implementation backs the widget tests.

### Native side

- `WorkoutTimerService` is a `specialUse` foreground service (manifest
  subtype `workout_session_timer`), Handler-loop countdown, no AlarmManager,
  no wake lock. At zero it plays the bundled 880 Hz beep
  (`android/app/src/main/res/raw/timer_end_beep.wav`, generated in-repo via
  Python/wave) and posts a normal-importance "Time's up" notification.
- `MainActivity` registers the channel bridge on engine attach; the service
  invokes `timerFinished` on the same channel.
- `compileSdk` pinned to 37 (instead of `flutter.compileSdkVersion`) so the
  `permission_handler_android` AAR passes its metadata check; runtime
  POST_NOTIFICATIONS is requested from the Dart service before
  `startSession` on Android 13+.

### Behavior decisions

- Sets can only be marked done one-by-one in order: only the first pending
  set of an exercise exposes a Done action (enforced in both the
  `SessionController` and the card UI).
- "End without completing" marks every not-done performed set `skipped` and
  touches neither the plan's performed-exercise state nor its order.
- "Complete & save" writes performed values back for resolved exercises
  only, preserves plan order, persists session-added sets, and leaves
  skipped sets in the plan unchanged.
- Re-entry per ADR-0005: the router redirects a cold start into
  `/session/:id` when a running session exists, and the Plans home shows a
  "Workout in progress — Continue" banner while one runs.
- Pre-start screen replaces itself with the in-workout route after
  "Start session", so back navigation cannot return to it.
- **Bug fix landed during TASK-0003 (2026-11-06):** `endSession` originally
  flipped every `pending` row in the whole `performed_sets` table to
  `skipped`, leaking into other sessions; the update is now scoped to the
  ended session's own performed exercises (regression test added in
  `test/data/sessions_repository_test.dart`).
