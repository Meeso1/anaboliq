---
title: Session History
status: draft
updated: 2026-10-17
related_adrs: []
---

# Session History

## Overview

The user can view past workout sessions: which sessions were done, based on
which plan, when, which exercises were performed (including any changed order),
and total time. This is intentionally minimal for now; trend analysis and
progress tracking will build on it later.

## Code Entry Points

- _Not yet implemented._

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

## Domain Rules & Constraints

- Sessions are rendered from their own snapshot; history is unaffected by later
  plan edits or plan deletion.
- History is read-only for now: no editing or deleting of past sessions (may be
  revisited later).