---
id: TASK-0020
title: In-workout screen redesign — one page per exercise, inline set inputs, bottom actions
query: status:open type:feature priority:high
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/workout-session.md
adrs:
  - docs/adr/0003-native-foreground-service-timer.md
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
spec_commit: dcad0dbefb4743f4e00c6ca9c6cb9ff5d7ce2a3d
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

- [ ] In-workout screen is a horizontal PageView, one page per performed
      exercise; top shows an indication of remaining/done exercises
      (e.g. "2/5 done" dots or counter).
- [ ] Bottom action area has **Done** and **Skip** buttons acting on the last
      not-done (pending) set of the exercise on the current page; if that
      exercise has no pending set, the Done button is disabled/hidden.
- [ ] Set values (reps/weight/duration/distance) are shown as **inline input
      fields** on the page (tap-to-edit is fine) — remove the separate
      edit popup/sheet during the workout (TASK-0002's
      performed_set_edit_sheet usage in-session).
- [ ] **End session** button is small and non-intrusive while not all
      exercises/sets are done or skipped; when everything is resolved it
      becomes the prominent default action.
- [ ] When no sets remain pending in the whole workout, show a **Finish**
      button instead, leading to the summary screen (TASK-0021).
- [ ] Time-based exercises keep the countdown start/clear behavior on their
      page (timer timestamps persisted, native FGS signal per ADR-0003).
- [ ] Exercise reordering during the session stays available (explicit
      reorder mode, TASK-0002/TASK-0018 icon convention).
- [ ] Widget tests: pager navigation, top progress indicator, bottom
      done/skip targeting the current page's last pending set, disabled Done
      when none pending, end-session prominence rules, finish flow entry.
- [ ] History session detail (lib/features/history/) remains a plain
      non-paged view — do not change it here.

## Notes / Resolution

- Session behavior rules (ordered set-done, any-order exercises, save-back on
  complete, end-with-skipped) are unchanged — this is a presentation/flow
  redesign per docs/specs/workout-session.md.
