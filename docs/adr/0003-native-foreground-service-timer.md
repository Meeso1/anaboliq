---
id: ADR-0003
title: Native Android foreground service for session timer & end signal
date: 2026-11-06
status: accepted
---

# ADR-0003: Native Android foreground service for session timer & end signal

## Context

- `AGENTS.md` runtime requirements: a running workout session shows a
  **persistent notification**, and time-based exercises must **signal the end
  with a sound while the app is backgrounded or the screen is locked** — the
  countdown must be driven by a native Android foreground service, not a
  Dart-side timer that the OS can suspend.
- `docs/specs/workout-session.md`: session state is persisted continuously and
  survives restarts; the user may finish a time-based exercise earlier or later
  than the signalled end.
- Constraints: Android-only, sideloaded APK (no Play Store distribution);
  Flutter embedding v2; keep required permissions minimal.

## Decision

A **custom native foreground service (Kotlin)** controlled from Dart via
platform channels — no third-party foreground-service plugin:

- `WorkoutTimerService` is declared in `AndroidManifest.xml` with
  `android:foregroundServiceType="specialUse"` and
  `PROPERTY_SPECIAL_USE_FGS_SUBTYPE="workout_session_timer"`. Permissions:
  `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE`, `POST_NOTIFICATIONS`
  (runtime request on Android 13+). No wake-lock and no alarm permissions.
- Dart sends the timer's **end wall-clock timestamp**, which is persisted with
  the session state (sessions are persisted continuously per the spec). The
  service counts down natively (Handler loop) and keeps the persistent,
  ongoing, normal-importance notification up to date. Service lifecycle =
  session lifecycle: started when a session starts/resumes, stopped when it
  is completed or ended.
- The ongoing notification's content is decided in TASK-0019 (2026-11-06):
  total elapsed time, done/total exercises ("2/5 done") and the current
  exercise — rendered as the notification title "Workout in progress" plus
  the content text "<elapsed or countdown> · <done>/<total> done · <current
  exercise>". Dart pushes structured fields (`updateSession {elapsedMillis,
  doneExercises, totalExercises, currentExercise, timerArmed,
  timerRemainingMillis}`) on session-state changes and at ~1/s for the
  elapsed refresh (throttled in Dart — the channel is never hit more than
  ~1/s). While a set countdown is armed (`timerArmed`), the elapsed segment
  is replaced by the countdown — this service's own ticking countdown when
  armed via `showTimer`, else the pushed `timerRemainingMillis` — and
  rendered in an accent color (colored span over the content text). The
  channel bridge ignores `showTimer`/`updateSession`/`clearTimer` while no
  session is active, so a late push can never resurrect a stopped
  notification after `stopSession`.
- At the end, the service plays a bundled sound via `MediaPlayer` on the
  **default notification/media stream** and posts a normal "Time's up"
  notification (tap opens the app). Deliberately **not** the alarm stream and
  not high-importance: if the device is on silent/DND, no sound plays — that is
  acceptable. The signal is an end-point alert only.
- **No AlarmManager, no exact alarms, no broadcast receivers.** The timer never
  depends on alarm permissions or on the app process surviving. The source of
  truth for remaining time is the persisted start/end timestamps in the session
  record; the Dart UI always recomputes from them (correct state after
  restarts/process death), and native→Dart channel events only refresh the UI
  live. Even with no permissions granted, the in-app countdown works from the
  recorded timestamp.

## Alternatives Considered

- **`flutter_foreground_task` plugin** — rejected: it wraps the notification
  boilerplate but does not drive the countdown natively, so we would still write
  native code; it also pins Kotlin 2.2.20+ / Gradle 8.11.1+.
- **`alarm` package** — rejected: built for alarm-app UX (full-screen
  lock-screen intents, snooze), heavier than needed here.
- **AlarmManager `setExactAndAllowWhileIdle` backstop** — rejected by decision:
  the end signal must not depend on alarm permissions; in-app state is derived
  from persisted timestamps instead.
- **Alarm-stream sound (`USAGE_ALARM`) / high-importance alert** — rejected by
  decision: silent devices should simply stay silent.
- **Pure Dart timer + `audioplayers`** — rejected by `AGENTS.md`: a Dart-side
  timer can be suspended/killed when backgrounded.

## Consequences & Tradeoffs

- The sound/notification fires while the app is backgrounded or locked as long
  as the process lives (the FGS guarantees that). If the process is killed,
  no sound fires, but on reopen the app shows the correct end state from the
  persisted timestamps — accepted tradeoff, bought at the cost of zero alarm
  permissions.
- Cost: one Kotlin service file + manifest entries + a small Dart channel
  wrapper; no new pub dependencies.
- The FGS notification is normal importance and swipe-dismissible; the service
  itself keeps running regardless.
- Verification needs a real device or emulator for background/locked behavior.

## Code Entry Points

- `android/app/src/main/kotlin/com/meeso/anaboliq/WorkoutTimerService.kt` —
  the foreground service (Handler-loop countdown, bundled
  `res/raw/timer_end_beep.wav` beep played on the notification stream,
  normal-importance "Time's up" notification) plus the
  `com.meeso.anaboliq/workout_timer` channel bridge.
- `android/app/src/main/AndroidManifest.xml` — service declaration
  (`android:foregroundServiceType="specialUse"` +
  `PROPERTY_SPECIAL_USE_FGS_SUBTYPE=workout_session_timer`, `exported=false`)
  and the FOREGROUND_SERVICE / FOREGROUND_SERVICE_SPECIAL_USE /
  POST_NOTIFICATIONS permissions (runtime request on Android 13+ from Dart
  via `permission_handler`).
- `android/app/src/main/kotlin/com/meeso/anaboliq/MainActivity.kt` —
  registers the timer channel on the Flutter engine.
- `lib/services/workout_timer_service.dart` — Dart side: the
  [WorkoutTimerService] interface (including the TASK-0019
  `updateSession` notification push with the
  [WorkoutNotificationUpdate] value object), the MethodChannel
  implementation and a test fake; `lib/services/providers.dart` exposes it
  to feature code so no feature file touches platform channels directly
  (ADR-0004).
- `lib/features/session/providers/workout_notification_sync.dart`
  ([WorkoutNotificationSync], TASK-0019) — maps the session DTOs to the
  notification content, dedups/throttles pushes to the channel, keeps the
  native countdown armed from the persisted timestamps (re-entry resets the
  service's armed state), and is owned by the `SessionController` so it
  stops synchronously when the session is completed or ended.
- The timer start/end timestamps are persisted on `performed_sets`
  (`timer_started_at` / `timer_ends_at`, epoch millis — schema v2,
  `lib/data/tables/performed_sets.dart`, migrated in
  `lib/data/database.dart`); the UI recomputes remaining time from them.
