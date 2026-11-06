---
id: TASK-0019
title: Richer ongoing workout notification (elapsed time, done/total exercises — exact content TBD)
query: status:done type:feature priority:medium
created: 2026-11-06
updated: 2026-11-07
specs:
  - docs/specs/workout-session.md
adrs:
  - docs/adr/0003-native-foreground-service-timer.md
spec_commit: 2ed4c8e9b2a876c03400cd60c979c196af7bc2b2
entry_points:
  - lib/services/workout_timer_service.dart
  - lib/features/session/providers/workout_notification_sync.dart
  - lib/features/session/providers/session_providers.dart
  - android/app/src/main/kotlin/com/meeso/anaboliq/WorkoutTimerService.kt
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
- [x] Extend the channel contract Dart→native (e.g. `startSession`/`updateSession`
      carrying a content string or structured fields) — keep `timerFinished`
      semantics unchanged.
- [x] Native side renders the extra info in the ongoing notification and
      refreshes it as the session progresses (Dart pushes updates on each
      state change; timestamps stay the source of truth).
- [x] Keep normal importance, ongoing, swipe-dismissible behavior (ADR-0003).
- [x] Unit/widget test for the Dart-side formatting; native change verified by
      debug APK build + manual emulator check.

## Notes / Resolution

- The end-of-timer alert notification ("Time's up") stays as is.
- Decision recorded 2026-11-06 (product decision): elapsed + done/total +
  current exercise; timer armed ⇒ countdown replaces elapsed and is
  accent-colored. Implementation detail of "current exercise" (the page the
  user is on vs. first pending) is a minor decision for the implementer.
- **Implemented 2026-11-06/07.** Channel contract as implemented (structured
  fields, not a content string): new `updateSession` {elapsedMillis,
  doneExercises, totalExercises, currentExercise, timerArmed,
  timerRemainingMillis} on `com.meeso.anaboliq/workout_timer`;
  `startSession`/`showTimer`/`clearTimer`/`stopSession` and the
  `timerFinished` event are unchanged.
- Rendering (native): notification title "Workout in progress" (unchanged),
  content text "<elapsed|countdown> · <done>/<total> done · <current
  exercise>" — the decided one-line content split across Android's
  title/text lines; before the first push the plain generic text remains.
  Countdown accent color = the app's teal seed (`0xFF009688`,
  `ForegroundColorSpan` over a `SpannableStringBuilder`). While armed, the
  countdown comes from the service's own ticking countdown (`showTimer`) or,
  when not armed natively (right after a re-entry), from the pushed
  `timerRemainingMillis`. `clearTimer`/countdown-end switch back to elapsed
  immediately. Elapsed is formatted natively as mm:ss (h:mm:ss past one
  hour), mirroring the in-workout header.
- "Current exercise" = the pager's current page's exercise (decided minor
  fallback: first unresolved exercise when the page has no match, `''` for
  an empty session).
- Dart side: `WorkoutNotificationSync`
  (`lib/features/session/providers/workout_notification_sync.dart`) maps the
  `SessionDetailSummary` DTO to the pushed content, dedups identical content
  (so the channel is hit on real changes and at most ~1/s for the elapsed
  refresh — the decided "existing ticker" throttle option: fed from the
  session screen's detail stream re-emissions and its one-second display
  ticker), and re-arms the native countdown from the persisted timestamps
  (re-entry resets the service's armed state; this keeps the end beep and
  the background countdown alive). Owned by `SessionController` (the
  ADR-0004 single owner of the timer service) so the controller can stop it
  synchronously before `stopSession` — no update can land after the service
  stops. Additionally, the channel bridge ignores
  `showTimer`/`updateSession`/`clearTimer` while no session is active
  (double protection against resurrecting a stopped notification).
- ADR-0003 constraints unchanged: normal importance, ongoing, channels
  unchanged, beep + "Time's up" unchanged, `timerFinished` unchanged,
  `START_NOT_STICKY`, no AlarmManager/wake lock/alarm stream.
- Tests: 9 unit tests for the sync (`workout_notification_sync_test.dart`) +
  2 widget tests in `session_screen_test.dart` (content follows set
  resolution/page change; armed → countdown substitution + reverts on
  clear). Two pre-existing `timer.calls.last == 'startSession(...)'`
  assertions (history + banner re-entry tests) were updated to `contains` +
  "last is an updateSession" because the re-entry start is now legitimately
  followed by a notification push. Native logic is compile-checked by
  `flutter build apk --debug` (green); a manual emulator check of the
  rendered notification remains for device verification (the subagent has
  no device access). Known accepted caveat: with the app fully backgrounded
  and **no** countdown armed, the elapsed segment goes stale until the next
  foreground push (the elapsed tick is Dart-driven by decision; an armed
  countdown keeps ticking natively).
