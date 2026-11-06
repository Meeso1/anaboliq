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

- [ ] Decide and document the exact rule: which past sessions count, which
      value is picked (last performed / most frequent / best / average), how
      skipped sets and multiple sets per exercise are handled, what happens
      with no history (fall back to TASK-0015 fixed defaults).
- [ ] Decide whether the user sees/edits the pre-filled value before it is
      saved (TASK-0015 already opens the editor, so likely yes).
- [ ] Update docs/specs/workout-plans.md with the decided behavior.
- [ ] Implement the rule + unit tests against seeded session data.

## Notes / Resolution

- Blocked on a product decision; do not implement before the rule is written
  down in this task and the plans spec.
