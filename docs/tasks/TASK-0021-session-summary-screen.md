---
id: TASK-0021
title: Post-session summary screen with save-to-plan toggle (content TBD, default decisions first)
query: status:open type:feature priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
  - docs/specs/session-history.md
adrs:
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0004-state-management-riverpod.md
spec_commit: dcad0dbefb4743f4e00c6ca9c6cb9ff5d7ce2a3d
entry_points:
  - lib/features/session/
  - lib/features/session/providers/session_providers.dart
---

# TASK-0021: Session summary screen after Finish, with save-changes toggle

## Context / Description

From the TASK-0020 redesign: after the last set is resolved, the workout shows
a **Finish** button leading to a **summary screen**. At the bottom of that
screen there is a finish/exit action with a **toggle/switch** for "save changes
to the plan" (i.e. complete-with-save-back vs. plain end/exit). The rest of
the summary content is TBD — implement with sensible default decisions, then
refine with the user.

## Scope & Acceptance Criteria

- [ ] Summary screen reached via Finish when no pending sets remain (TASK-0020).
- [ ] Shows a sensible default summary (minor decision; candidates: plan
      name, total elapsed time, exercises done/skipped counts, per-exercise
      performed vs planned sets).
- [ ] Bottom action: a switch/toggle "Save changes to plan" above/over the
      finish/exit button. Toggle ON = complete session with save-back to the
      plan (workout-session.md rules); toggle OFF = end session (not-done
      work recorded as skipped, plan untouched).
- [ ] Exact summary content is intentionally TBD: implement defaults, record
      them in this task, and mark the task for a refinement pass with the
      user.
- [ ] Widget tests: summary renders after finish; toggle switches the
      completion mode; both paths persist the correct session status.

## Notes / Resolution

- Depends on TASK-0020 (Finish entry point). Save-back/end semantics are
  already implemented in SessionsRepository (TASK-0002) — this task is the UI
  + wiring.
