---
id: TASK-0027
title: Extract the shared read-only performed-set row widget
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
  - lib/features/history/widgets/session_detail_exercise_card.dart
  - lib/features/session/session_summary_screen.dart
  - lib/features/shared/widgets/performed_set_label.dart
---

# TASK-0027: One shared read-only performed-set row (summary + history)

## Context / Description

TASK-0013 deliberately shared only the *value label + status chip* rendering
(`lib/features/shared/widgets/performed_set_label.dart`), leaving the row
scaffolding to each feature. With TASK-0021's summary screen there are now
two structurally identical read-only consumers.

## Observed Friction

The history session detail card
(`lib/features/history/widgets/session_detail_exercise_card.dart`,
`_ReadOnlySetTile`) and the summary card
(`lib/features/session/session_summary_screen.dart`,
`_SummaryExerciseCard`) build the same set row: a divider-topped container
with "Set N" + [PerformedSetStatusChip] on one line and the shared
`performedSetValueLabel` below. Only the label/chip are shared today, so
row-level changes (e.g. adding units, tapping through to a set detail) have
to be made twice and can drift.

## Affected Entry Points

- `lib/features/history/widgets/session_detail_exercise_card.dart` —
  `_ReadOnlySetTile` (private).
- `lib/features/session/session_summary_screen.dart` — set rows inside
  `_SummaryExerciseCard` (private).
- `lib/features/shared/widgets/performed_set_label.dart` — today's shared
  rendering (TASK-0013).

## Proposed Improvement

Extract a dumb, read-only `PerformedSetRow` widget into
`lib/features/shared/widgets/` (set number, status chip, planned/actual
value label — [PerformedSetSummary] + [TrackingKind] in, pure rendering per
ADR-0004) and consume it from the history detail card and the summary card.
The interactive in-workout row
(`lib/features/session/widgets/performed_exercise_page.dart`) keeps its own
row — it layers inline editors and countdown controls on top and is a
different widget by design (TASK-0013).

## Trigger / Urgency

Whenever the read-only set-row presentation changes next in either the
history detail or the summary screen.
