---
id: TASK-0019
title: Richer ongoing workout notification (elapsed time, done/total exercises — exact content TBD)
query: status:open type:feature priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
adrs:
  - docs/adr/0003-native-foreground-service-timer.md
spec_commit: dcad0dbefb4743f4e00c6ca9c6cb9ff5d7ce2a3d
entry_points:
  - lib/services/workout_timer_service.dart
  - android/app/src/main/kotlin/com/meeso/anaboliq/WorkoutTimerService.kt
  - lib/features/session/providers/session_providers.dart
---

# TASK-0019: More information in the active-workout notification

## Context / Description

The persistent notification during a running session (ADR-0003) currently
shows only "Workout in progress" (plus the countdown label when a timer is
armed). Feedback: it should show more session info — e.g. total elapsed time
and done/total exercise count. The exact content is TBD and should be decided
here before implementation.

## Scope & Acceptance Criteria

- [ ] Decide the exact notification content (candidates: elapsed total time,
      done/total exercises, current exercise, remaining sets; mind the
      notification's limited width and the armed-timer countdown variant).
- [ ] Extend the channel contract Dart→native (e.g. `startSession`/`updateSession`
      carrying a content string or structured fields) — keep `timerFinished`
      semantics unchanged.
- [ ] Native side renders the extra info in the ongoing notification and
      refreshes it as the session progresses (Dart pushes updates on each
      state change; timestamps stay the source of truth).
- [ ] Keep normal importance, ongoing, swipe-dismissible behavior (ADR-0003).
- [ ] Unit/widget test for the Dart-side formatting; native change verified by
      debug APK build + manual emulator check.

## Notes / Resolution

- The end-of-timer alert notification ("Time's up") stays as is.
