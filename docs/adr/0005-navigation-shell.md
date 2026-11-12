---
id: ADR-0005
title: Navigation shell (Plans · History tabs, session as pushed route)
date: 2026-11-06
status: accepted
---

# ADR-0005: Navigation shell

## Context

- The specs define a plan screen (entry point for starting sessions), history
  views (calendar/list/detail), and an in-workout session flow; the exercise
  library is used via the picker when adding an exercise to a plan (TASK-0005).
  No top-level app shell/navigation was defined yet.
- Requirements: a running session must be re-offered on app reopen and be
  continuable from history (`workout-session.md`, `session-history.md`); no
  empty-state tab for "current session"; Android-only, sideloaded APK.

## Decision

- **Router: `go_router` with a `ShellRoute`** and **two bottom-nav tabs:
  Plans (home) · History**.
- The **in-workout session screen and the session detail screen are pushed
  routes outside the shell** — no bottom nav is visible during a workout.
  Exiting the session screen (back) does **not** end the session; it keeps
  running and persisted (per the session spec).
- **Re-entry points for a running session**: (1) on cold start, if a running
  session exists in the DB, the router goes straight into its in-workout
  screen; (2) while a session is running, the Plans home shows a "Workout in
  progress — Continue" banner; (3) the History tab lists running sessions with
  Continue/End actions (per `session-history.md`).
- **No Exercises tab**: exercises are chosen in the add-exercise picker on the
  plan screen (pick existing or create custom); library management lives inside
  that picker flow (TASK-0005).
- **No dynamically appearing tabs** (e.g. a "Workout" tab only while a session
  runs) — tab-bar shape changes are disorienting and complicate ShellRoute index
  handling; the banner + history + cold-start deep link cover re-entry.

## Alternatives Considered

- **3 tabs incl. Exercises** — rejected: the library is low-frequency and the
  picker on the plan screen covers it.
- **Dynamic Workout tab only while a session runs** — rejected: layout jumps +
  shell-index fiddliness; re-entry is covered otherwise. Also rejected: any
  empty-state tab for the current session.
- **Drawer navigation** — rejected: extra tap to reach the core screens.
- **Built-in Navigator 2.0 or plain `Navigator.push`** — rejected: much more
  boilerplate for shell + nested routes; `go_router` is the standard and keeps
  routes testable in widget tests on the VM.

## Consequences & Tradeoffs

- Adds the `go_router` dependency.
- Session routes are plain paths outside the shell; the cold-start redirect
  needs a quick DB read for a running session (available from TASK-0004's
  repository layer).
- Two tabs keep orientation simple; future areas (trends, settings — see
  TASK-0007) can add tabs or a drawer later without breaking existing routes.

## Code Entry Points

- `lib/app.dart` — go_router `ShellRoute` with the Plans · History bottom-nav
  tabs (plus the temporary corner `ThemeSwitcherButton` overlay in
  `_NavigationShell`, ADR-0006 / TASK-0028); the Plans tab is the real plan screen (TASK-0001) and the History tab
  the real calendar/list history screen (TASK-0003). The history day view
  (`/history/day/:date`) and session detail view (`/history/session/:id`) are
  pushed OUTSIDE the shell like the session flow (TASK-0003) — no bottom
  navigation, back returns to the history tab.
- `lib/features/history/history_screen.dart` — the History tab (TASK-0003):
  month calendar marking the days with sessions (selecting a day navigates to
  `/history/day/:date`) above the chronological session list; running
  sessions carry Continue/End actions.
- `lib/features/history/day_sessions_screen.dart` — the day view; all
  sessions that started on one local calendar day.
- `lib/features/history/session_detail_screen.dart` — the session detail
  view; read-only snapshot rendering, with Continue/End for a running
  session.
- `lib/features/history/history_routes.dart` — the history route paths and
  day-key parameter helpers (TASK-0003).
- `lib/features/exercises/widgets/exercise_picker.dart` — `showExercisePicker`
  / `ExercisePickerSheet`, the route-agnostic add-exercise picker used from
  the plan screen (no Exercises tab; library management lives inside this
  flow — implemented, TASK-0005).
- `lib/features/session/session_routes.dart` — `sessionNewRoute`
  (`/session/new`), `sessionPath` (`/session/:id`) and `sessionSummaryPath`
  (`/session/:id/summary`), pushed OUTSIDE the shell: the pre-start screen is
  entered by the plan screen's start-workout button and the summary by the
  in-workout screen's Finish action (implemented, TASK-0002; summary route
  wired in TASK-0020, summary content and save-to-plan toggle in
  TASK-0021 — finishing from the summary exits to `/history`).
- `lib/features/session/session_start_screen.dart` — the pre-start
  adjustment view behind `/session/new`; on "Start session" it is replaced
  by the in-workout route so back never returns to it.
- `lib/features/session/session_screen.dart` — the in-workout screen
  (`/session/:id`); a running session's End action navigates back to the
  plans tab, and its Finish action leads to the session summary route
  (`/session/:id/summary` — implemented in TASK-0021: content plus the
  save-to-plan toggle; finishing exits to `/history`).
- `lib/app.dart` — the cold-start redirect: the router's `redirect` hook
  checks once per router lifetime for a running session and lands on
  `/session/:id`. The "Workout in progress — Continue" banner lives in
  `lib/features/plans/plans_screen.dart`.
