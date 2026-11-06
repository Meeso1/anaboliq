---
id: TASK-0023
title: Set editor "Add set" should reuse defaultPlannedSetInput (single source of new-set defaults)
query: status:done type:tech-debt priority:low
created: 2026-11-06
updated: 2026-11-07
specs:
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
spec_commit: 51c6bfbbfa7d3a24efaf260dbec28d5d214fbded
entry_points:
  - lib/features/plans/widgets/set_editor_sheet.dart
  - lib/features/plans/models/planned_set_defaults.dart
---

# TASK-0023: Set editor "Add set" reuses defaultPlannedSetInput

## Context / Description

TASK-0015 introduced `defaultPlannedSetInput(trackingKind)` as the single
source of the values a new planned set starts with, applied to the
add-exercise flow. The set editor's own "Add set" action, however, still
stages an *empty* draft (`_SetDraft.empty` → all-null `PlannedSetInput` on
"Done"), so there are now two different notions of "a new set" in the plans
feature.

## Observed Friction

- Adding an exercise creates `8 reps @ 0 kg` / `60 s` / `1000 m`; tapping
  "Add set" inside the editor creates an all-null set — inconsistent UX and
  a second, divergent source of "new set values" that undermines the
  single-source intent of `defaultPlannedSetInput`.

## Affected Entry Points

- `lib/features/plans/widgets/set_editor_sheet.dart` (`_SetDraft.empty`,
  `_addSet`)
- `lib/features/plans/models/planned_set_defaults.dart`

## Proposed Improvement

- Stage editor drafts for *new* sets from `defaultPlannedSetInput(kind)`
  (prefilled fields, still editable), so both paths share one default source.

## Trigger / Urgency

- Should be folded in with (or right before) TASK-0016, which replaces the
  default computation with last-performed values — that task will want the
  editor's "Add set" to pick up the same derived defaults.

## Notes / Resolution

- Implemented 2026-11-07 together with TASK-0016: the editor's `_addSet`
  stages new drafts from
  `PlansController.defaultPlannedSetInputFor(exercise)` — the same
  history-aware default the add-exercise flow uses — instead of the
  all-null `_SetDraft.empty`. Drafts remain fully editable; "Done"
  persists the staged (possibly edited) values. The async default lookup
  runs before the draft is staged (`mounted`-guarded), so the editor's
  "Add set" is one tap behind a sub-millisecond DB read.
- Widget tests cover that the staged draft shows the last performed values
  untouched, that nothing is persisted before "Done", and that "Done"
  writes the pre-filled values.
