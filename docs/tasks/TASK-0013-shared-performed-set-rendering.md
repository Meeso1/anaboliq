---
id: TASK-0013
title: Extract shared performed-set rendering and display-ticker boilerplate
query: status:open type:tech-debt priority:low
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
  - docs/specs/session-history.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: ec081ea3f895d9395c6517634d2e5b925dfd6307
entry_points:
  - lib/features/session/widgets/performed_exercise_card.dart
  - lib/features/history/widgets/session_detail_exercise_card.dart
  - lib/features/session/session_screen.dart
  - lib/features/history/history_screen.dart
---

# TASK-0013: Extract shared performed-set rendering and display-ticker boilerplate

## Context / Description

Emergent structural friction observed while implementing TASK-0003
(review-and-introspect): the session feature and the history feature now
render the same domain data with parallel, hand-maintained code.

## Observed Friction

1. **Performed-set rendering duplicated.**
   `lib/features/session/widgets/performed_exercise_card.dart` (in-workout,
   interactive) and `lib/features/history/widgets/
   session_detail_exercise_card.dart` (history detail, read-only) each carry
   their own copy of: the planned/actual value label per `TrackingKind`
   (`planned 8 @ 60 kg · logged 7 @ 62.5 kg`, seconds, metres), the
   `_fmt` double formatting, and the Done/Skipped/Pending status chips. If
   the value format changes (e.g. distance units, kg/lb), both copies must
   be edited in lockstep or the two views drift apart.
2. **Per-second display ticker copy-pasted.** The one-second
   `Timer.periodic` + `setState` + cancel boilerplate for keeping elapsed
   times/countdowns fresh lives in four screens: the in-workout session
   screen and all three history screens. Every future screen showing live
   time will copy it again, and each new screen must also remember the
   "never `pumpAndSettle` on ticking screens" test convention
   (bounded pump loops + `unmountTreeAndDrainTimers`).
3. **Minor:** `SessionsRepository.watchSessions()` (bare session rows) no
   longer has a lib consumer since `watchSessionHistory()` superseded it for
   the UI; only repository tests still use it.

## Affected Entry Points

- `lib/features/session/widgets/performed_exercise_card.dart`
- `lib/features/history/widgets/session_detail_exercise_card.dart`
- `lib/features/session/session_screen.dart`
- `lib/features/history/history_screen.dart`,
  `day_sessions_screen.dart`, `session_detail_screen.dart`
- `lib/data/repositories/sessions_repository.dart` (`watchSessions()`)

## Proposed Improvement

- Extract the performed-set value label and status chip into a shared
  widget/util file (e.g. `lib/features/session/widgets/performed_set_format.dart`
  or a `features/shared/` location) taking the `PerformedSetSummary` DTO +
  `TrackingKind`, then have both cards consume it. Note: TASK-0002
  constrained the history work from modifying session widgets, so the
  duplication was logged instead of refactored under that constraint.
- Extract a small display-ticker mixin/helper (e.g.
  `PerSecondDisplayTicker` on `State`) used by all time-refreshing screens,
  documented alongside the bounded-pump test convention in
  `test/helpers.dart`.
- Decide whether to keep `watchSessions()` as repository API (harmless,
  generic) or remove it together with its test.

## Trigger / Urgency

Low. Tackle before the next feature that renders performed sets or live
times (first candidates: TASK-0007 trend analysis, any set-editor rework);
otherwise the duplication grows by one copy per screen.
