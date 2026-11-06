---
id: TASK-0025
title: Inline set-value editing persists on every keystroke through the full joined watch stream
query: status:open type:tech-debt priority:low
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0004-state-management-riverpod.md
spec_commit: affe293f73028a5a64fb98afaaab9d525f4ef2c8
entry_points:
  - lib/features/session/widgets/performed_exercise_page.dart
  - lib/features/session/providers/session_providers.dart
  - lib/data/repositories/sessions_repository.dart
---

# TASK-0025: Debounce (or narrow) the inline set-value persistence path

## Context / Description

TASK-0020 replaced the in-session edit sheet with inline `TextField`s that
persist the actual value **on every keystroke**
(`_PerformedSetRow.onChanged` → `SessionController.updateSetValues` →
`updatePerformedSet`). Each write re-triggers the session detail watch
stream, which re-runs the full 4-table join
(`SessionsRepository.watchSessionDetail`), re-maps every row to DTOs, and
rebuilds the whole pager screen — several times while typing a single number
like "62.5". Correct and simple today (small data, in-memory-speed writes),
but it is the heaviest write path in the app and the friction only shows on
real devices with long workouts.

## Observed Friction

- Typing a value fires one DB write + one joined re-query + one full-screen
  rebuild per keystroke; fast typing stacks them in flight.
- The row's `TextEditingController`s survive the rebuilds (deliberately not
  re-seeded), so correctness is fine — this is purely throughput.

## Affected Entry Points

- `lib/features/session/widgets/performed_exercise_page.dart`
  (`_PerformedSetRowState` onChanged handlers)
- `lib/features/session/providers/session_providers.dart`
  (`SessionController.updateSetValues`)
- `lib/data/repositories/sessions_repository.dart`
  (`watchSessionDetail` joined watch)

## Proposed Improvement

- Debounce the inline-edit persistence in the controller/UI layer (e.g. 300–
  500 ms trailing timer per set field, flush on focus loss / page change /
  done/skip), or
- keep write-per-keystroke but narrow the watch stream so a performed-set
  value update does not re-run the whole session join (e.g. a per-exercise
  or per-set detail stream for the pager pages).

## Trigger / Urgency

Low — fix when emulator testing shows typing jank, or ride along with the
next session-screen iteration (TASK-0021's summary work does not touch this
path).
