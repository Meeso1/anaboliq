---
id: TASK-0016
title: Derive default planned set values from past sessions (behavior TBD)
query: status:open type:requirement priority:low
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-plans.md
  - docs/specs/workout-session.md
adrs:
  - docs/adr/0002-data-model-and-snapshots.md
spec_commit: dcad0dbefb4743f4e00c6ca9c6cb9ff5d7ce2a3d
entry_points:
  - lib/features/plans/providers/plans_providers.dart
  - lib/data/repositories/sessions_repository.dart
---

# TASK-0016: Smart default planned values based on past sessions (behavior TBD)

## Context / Description

TASK-0015 introduces fixed default values for a new planned set. The follow-up
idea (raised during emulator testing): when adding an exercise to a plan,
pre-fill the default set from what the user actually performed for that
exercise in past sessions (e.g. last session's values, or a best/median).
The exact behavior is deliberately TBD and must be specified here before
implementation.

## Scope & Acceptance Criteria

- [x] **Decided rule (2026-11-06, product decision): last performed values.**
      The default set for a newly added planned exercise is pre-filled from
      the most recent past session in which that exercise was performed:
      take that session's most recently performed (done) set of the exercise
      and use its actual values (falling back to its planned values if no
      actuals were logged). Skipped sets are ignored. Minor details for the
      implementer: "most recent" = by session `started_at`; sessions with
      status `ended` count if they contain a done set for the exercise.
- [x] If there is no history for the exercise, fall back to the fixed
      defaults from TASK-0015.
- [x] The user sees/edits the pre-filled value before saving — TASK-0015
      already opens the set editor right after adding, so the pre-fill is
      simply what the editor shows.
- [ ] Update docs/specs/workout-plans.md with the decided behavior.
- [ ] Implement the rule + unit tests against seeded session data.

## Notes / Resolution

- Decision recorded 2026-11-06: "last performed values" rule (see above).
  Depends on TASK-0015 landing first (fixed defaults as fallback).
