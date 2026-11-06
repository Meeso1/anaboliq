---
id: TASK-0020
title: In-workout screen redesign — one page per exercise, inline set inputs, bottom actions
query: status:done type:feature priority:high
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
adrs:
  - docs/adr/0003-native-foreground-service-timer.md
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
spec_commit: affe293f73028a5a64fb98afaaab9d525f4ef2c8
entry_points:
  - lib/features/session/session_screen.dart
  - lib/features/session/widgets/
  - lib/features/session/providers/session_providers.dart
---

# TASK-0020: In-workout screen redesign (pager per exercise, inline values, bottom actions)

## Context / Description

Feedback from emulator testing: the current in-workout screen (one long list)
doesn't look good. Redesign it as a horizontally scrollable **page per
exercise** with a progress indication at the top. History session detail view
stays as it is (no pager there).

## Scope & Acceptance Criteria

- [x] In-workout screen is a horizontal PageView, one page per performed
      exercise; top shows an indication of remaining/done exercises
      (e.g. "2/5 done" dots or counter).
- [x] Bottom action area has **Done** and **Skip** buttons acting on the last
      not-done (pending) set of the exercise on the current page; if that
      exercise has no pending set, the Done button is disabled/hidden.
- [x] Set values (reps/weight/duration/distance) are shown as **inline input
      fields** on the page (tap-to-edit is fine) — remove the separate
      edit popup/sheet during the workout (TASK-0002's
      performed_set_edit_sheet usage in-session).
- [x] **End session** button is small and non-intrusive while not all
      exercises/sets are done or skipped; when everything is resolved it
      becomes the prominent default action.
- [x] When no sets remain pending in the whole workout, show a **Finish**
      button instead, leading to the summary screen (TASK-0021).
- [x] Time-based exercises keep the countdown start/clear behavior on their
      page (timer timestamps persisted, native FGS signal per ADR-0003).
- [x] Exercise reordering during the session stays available (explicit
      reorder mode, TASK-0002/TASK-0018 icon convention).
- [x] Widget tests: pager navigation, top progress indicator, bottom
      done/skip targeting the current page's last pending set, disabled Done
      when none pending, end-session prominence rules, finish flow entry.
- [x] History session detail (lib/features/history/) remains a plain
      non-paged view — do not change it here.

## Notes / Resolution

- Session behavior rules (ordered set-done, any-order exercises, save-back on
  complete, end-with-skipped) are unchanged — this is a presentation/flow
  redesign per docs/specs/workout-session.md.

## Resolution (2026-11-06)

Implemented in full, all acceptance criteria met. Verification:
`dart run build_runner build --delete-conflicting-outputs` clean,
`flutter analyze` clean, `flutter test` 82/82 passing, and
`flutter build apk --debug` succeeds.

### Implementation notes

- `session_screen.dart` is now a `PageView.builder` (`sessionExercisePager`)
  with one `PerformedExercisePage` per performed exercise. The current page
  index lives in a new `sessionCurrentPageProvider` notifier
  (`session_providers.dart`), not in widget state, so swipes, dot taps and
  the bottom bar agree across stream re-emissions and the display ticker;
  it auto-disposes with the screen, so re-entering a session starts at
  page 0 (regression-tested).
- Top progress: "X/Y done" (`sessionProgressText`, resolved exercises /
  total) plus one tappable dot per exercise (`sessionProgressDot-<i>`;
  filled = resolved, ringed = current page, tap = jump). Elapsed time and
  plan-name snapshot stay in the header.
- Bottom bar: Done (`bottomDoneButton`, filled) and Skip
  (`bottomSkipButton`, outlined) act on the current page's first pending
  set — the repository's one-by-one ordering rule is untouched. **Decision:
  disabled, not hidden**, when the page has no pending set (stable layout,
  page state stays visible).
- End session is a subtle app-bar `TextButton` (`endSessionButton`, key
  kept from TASK-0002) with its confirmation dialog while sets are pending;
  it stays available after everything is resolved. When
  `SessionDetailSummary.allSetsResolved` (new helper), the bottom bar
  switches to the prominent `finishSessionButton`, which navigates to
  `/session/:id/summary` — the direct "Complete & save" bottom action was
  removed; completing now happens via the summary (TASK-0021's
  save-to-plan toggle). Until that lands, the summary screen is a stub
  (`session_summary_screen.dart`, route `sessionSummaryRoute`) and the
  session keeps running — documented deviation in
  docs/specs/workout-session.md.
- Inline set values: `widgets/performed_exercise_page.dart` renders each set
  with `TextField`s for the tracking kind (reps/weight, duration, distance),
  seeded from actual ?? planned, persisted per keystroke through
  `SessionController.updateSetValues`, editable before and after the set is
  done. `performed_set_edit_sheet.dart` and `performed_exercise_card.dart`
  were deleted (no longer referenced); the reorder-mode list now reuses
  `SessionExerciseTile`.
- Time-based sets keep start/clear on their page; timestamps persist and the
  native FGS arms/disarms via `WorkoutTimerService` (unchanged, ADR-0003).
- Reorder mode unchanged except the toggle icon: `Icons.reorder` now (was
  `Icons.swap_vert`) — resolves TASK-0024.
- History session detail untouched (plain `ListView`, non-paged).
