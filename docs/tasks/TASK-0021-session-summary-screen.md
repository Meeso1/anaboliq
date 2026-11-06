---
id: TASK-0021
title: Post-session summary screen with save-to-plan toggle (content TBD, default decisions first)
query: status:done type:feature priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
  - docs/specs/session-history.md
adrs:
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0004-state-management-riverpod.md
spec_commit: b25cb314521f4e4a44eab02841fd4c3b07748e83
entry_points:
  - lib/features/session/session_summary_screen.dart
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

- [x] Summary screen reached via Finish when no pending sets remain (TASK-0020).
- [x] Shows a sensible default summary (minor decision; candidates: plan
      name, total elapsed time, exercises done/skipped counts, per-exercise
      performed vs planned sets).
- [x] Bottom action: a switch/toggle "Save changes to plan" above/over the
      finish/exit button. Toggle ON = complete session with save-back to the
      plan (workout-session.md rules); toggle OFF = end session (not-done
      work recorded as skipped, plan untouched).
- [x] Exact summary content is intentionally TBD: implement defaults, record
      them in this task, and mark the task for a refinement pass with the
      user.
- [x] Widget tests: summary renders after finish; toggle switches the
      completion mode; both paths persist the correct session status.

## Notes / Resolution

- Depends on TASK-0020 (Finish entry point). Save-back/end semantics are
  already implemented in SessionsRepository (TASK-0002) — this task is the
  UI + wiring.

## Resolution (2026-11-06)

Implemented in full; all acceptance criteria met, using the existing
`SessionController.completeSession`/`endSession` (repository save-back and
skip-marking, foreground-service stop) — no repository or controller changes.
Verification: `dart run build_runner build --delete-conflicting-outputs`
clean, `flutter analyze` clean, `flutter test` 85/85 passing (3 new summary
tests in `test/features/session/session_summary_screen_test.dart`),
`flutter build apk --debug` succeeds.

### Default content decisions (recorded for the refinement pass)

- Header: the plan-name snapshot + "Workout finished"; app bar title
  "Workout summary" (kept from the TASK-0020 stub).
- Total elapsed time: `started_at` → `finished_at`/now (the session is still
  running while the summary is open), formatted `h:mm:ss` / `mm:ss`, derived
  statically at render — no [PerSecondDisplayTicker] on this screen.
- Counts: "Exercises X/Y done" counts an exercise as done only when **all**
  of its sets are done (an exercise with a skipped set is not done);
  "Sets N done · M skipped · T total" counts by set status.
- Per-exercise read-only cards: name + "done/total sets done" subtitle; each
  set row reuses the shared rendering ([PerformedSetStatusChip] +
  `performedSetValueLabel`, TASK-0013) — the summary reads exactly like the
  session will look in the history detail view afterwards.
- The "Save changes to plan" switch defaults to **ON** (saving performed
  values is the normal path; turning it off is the explicit "don't touch my
  plan" choice). The finish button label follows the switch: "Save &
  finish" / "Finish without saving".
- Either action navigates to `/history`; the session becomes
  completed/ended (with `finished_at` set) only at that moment — back
  navigation before pressing it returns to the still-running workout
  (TASK-0020 semantics).
- Defensive UI: if the session is no longer running when the summary is open
  (it was finished elsewhere meanwhile), the bottom action is hidden; a
  [StateError] from the transition surfaces as a SnackBar.
