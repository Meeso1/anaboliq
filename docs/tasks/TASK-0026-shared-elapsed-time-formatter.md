---
id: TASK-0026
title: Extract the shared elapsed/total session time formatting into lib/features/shared
query: status:open type:tech-debt priority:low
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
  - docs/specs/session-history.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: b25cb314521f4e4a44eab02841fd4c3b07748e83
entry_points:
  - lib/features/history/models/history_models.dart
  - lib/features/session/session_screen.dart
  - lib/features/session/session_summary_screen.dart
---

# TASK-0026: One shared elapsed-time formatter (h:mm:ss / mm:ss)

## Context / Description

The total session time is derived from `started_at`/`finished_at`
(ADR-0002 rule 4) and rendered in several screens. The same
`h:mm:ss` / `mm:ss` wall-clock formatter is now written out three times.

## Observed Friction

During TASK-0021 the summary screen needed the total elapsed time. The
history feature already has `formatElapsedTime` +
`sessionTotalMillis` (`lib/features/history/models/history_models.dart`),
but the session feature must not import from the history feature (history
imports session — the reverse would be backwards layering), so a private
copy was added to `session_summary_screen.dart`. That makes three identical
copies: `history_models.dart`, `session_screen.dart`
(`_SessionHeader._formatDuration`) and `session_summary_screen.dart`
(`_formatElapsedTime`). If the format ever changes (e.g. "1 h 05 min",
localization), one screen will inevitably drift.

## Affected Entry Points

- `lib/features/history/models/history_models.dart` — `formatElapsedTime`,
  `sessionTotalMillis` (the canonical copies).
- `lib/features/session/session_screen.dart` — private `_formatDuration`.
- `lib/features/session/session_summary_screen.dart` — private
  `_formatElapsedTime`.

## Proposed Improvement

Move `formatElapsedTime` (and arguably `sessionTotalMillis`) into
`lib/features/shared/` (a pure helper file, no feature state, ADR-0004) and
consume it from the session screen, the summary screen and all history
screens. Keep the countdown formatter of the in-workout page separate — it
uses ceil-to-second and is semantically different.

## Trigger / Urgency

Before the next screen that displays a duration (trend analysis,
docs/specs/trend-analysis-spec.md, is the likely next consumer) — or on the
next edit of any of the three copies.
