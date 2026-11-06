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

- [x] **Decided content (2026-11-06):** the ongoing notification shows **total
      elapsed time**, **done/total exercises** (e.g. "2/5 done"), and the
      **current exercise name**. When a set timer is armed, the elapsed time
      is **replaced by the countdown** and the countdown text is shown in an
      accent color (colored span in the notification text).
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
- Decision recorded 2026-11-06 (product decision): elapsed + done/total +
  current exercise; timer armed ⇒ countdown replaces elapsed and is
  accent-colored. Implementation detail of "current exercise" (the page the
  user is on vs. first pending) is a minor decision for the implementer.
