---
title: Session History
status: draft
updated: 2026-11-06
related_adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0002-data-model-and-snapshots.md
---

# Session History

## Overview

The user can view past workout sessions: which sessions were done, based on
which plan, when, which exercises were performed (including any changed order),
and total time. Running sessions are also visible here and can be continued or
ended. This is intentionally minimal for now; trend analysis and progress
tracking will build on it later.

## Code Entry Points

- `lib/features/history/history_screen.dart` — the History tab
  (`/history`, ADR-0005): a month calendar marking the days with sessions
  above the chronological session list.
- `lib/features/history/widgets/history_calendar.dart` — the calendar
  widget (hand-rolled month grid; day markers derived from the sessions of
  the watched overview).
- `lib/features/history/widgets/session_tile.dart` — the session row used by
  the list and the day view (date, plan name, performed exercises, total
  time; running sessions carry Continue/End).
- `lib/features/history/day_sessions_screen.dart` — the day view
  (`/history/day/:date`, pushed outside the shell per ADR-0005).
- `lib/features/history/session_detail_screen.dart` — the session detail
  view (`/history/session/:id`, pushed outside the shell): date, plan name,
  performed exercises with their sets (planned vs actual values and
  statuses), total time; read-only except for a running session's
  Continue/End actions.
- `lib/features/history/history_routes.dart` — the history route paths and
  the `yyyy-MM-dd` day parameter helpers.
- `lib/features/history/providers/history_providers.dart` — the
  `historyOverview` stream ([SessionDetailSummary] DTOs, TASK-0010
  convention) behind the calendar, list, and day views.
- `lib/features/history/models/history_models.dart` — local-day
  grouping/formatting helpers and total-time formatting (ADR-0002 rule 4).
- `lib/data/repositories/sessions_repository.dart` — `watchSessionHistory()`
  (all non-deleted sessions newest-first, performed exercises + sets joined)
  and the session detail queries backing the history views.

## User Flows & Behavior

### Calendar view

- A calendar view marks on which days sessions occurred.
- The main goal of the calendar is orientation: seeing which days had sessions
  and navigating to a day.
- Selecting a day navigates to that day's sessions — not directly to a single
  session, since multiple sessions may exist per day.

### List view

- A list view shows sessions chronologically with more detail than the
  calendar: date, source plan name, the exercises performed within the session
  (in the order they were performed, including reordering done during the
  session), and total session time.
- The list exists because the calendar is not convenient for plan names and
  other details.

### Session details

- Selecting a session (from either view) shows its details: date, source plan,
  performed exercises with their sets, and total time.

### Running sessions

- Running sessions appear in history (marked as in progress), including in the
  calendar view for the day they were started.
- From history, the user can continue (resume) a running session, returning to
  the in-workout flow.
- From history, the user can also end a running session: all not-done
  exercises/sets are recorded as skipped, and the plan is not updated (see
  [workout-session.md](workout-session.md)).

## Domain Rules & Constraints

- Sessions are rendered from their own snapshot; history is unaffected by later
  plan edits or plan deletion.
- History includes sessions in every status: running, completed, and ended.
- History is read-only for completed and ended sessions: no editing or deleting
  of past sessions (may be revisited later). Running sessions are the exception
  — they can be continued or ended.