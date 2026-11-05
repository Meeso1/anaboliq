---
id: TASK-0003
title: Session history views (calendar + list)
query: status:open type:feature priority:medium
created: 2026-10-17
updated: 2026-11-06
specs:
  - docs/specs/session-history.md
  - docs/specs/domain-glossary.md
adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
spec_commit: 80136f037c7687c1032f57caa0927cd79426ae61
entry_points:
  - lib/main.dart
---

# TASK-0003: Session history views (calendar + list)

## Context / Description

Implements the third core capability: viewing past sessions. Explicitly
minimal for now (lower priority than plan management and session tracking);
trend analysis will build on this later. Behavior is specified in
`docs/specs/session-history.md`.

## Scope & Acceptance Criteria

- [ ] Calendar view marking days on which sessions occurred (including days with running sessions).
- [ ] Selecting a calendar day navigates to that day's sessions (day-level navigation, not directly to a single session).
- [ ] List view showing sessions chronologically with date, source plan name, performed exercises in performed order (including session reordering), and total time.
- [ ] Session detail view: date, source plan, performed exercises with sets, total time.
- [ ] Running sessions visible in history (marked as in progress) with actions to continue (resume) or end them (end records not-done work as skipped, plan untouched).
- [ ] History renders from session snapshots (unaffected by plan edits/deletion).
- [ ] Widget tests for calendar day marking, navigation to a day's sessions, and running-session continue/end actions.

## Notes / Resolution

- Depends on TASK-0004 (persistence); benefits from TASK-0002 producing real
  sessions but can be developed against seeded test data.
- History is read-only for completed/ended sessions per the spec; running
  sessions can be continued or ended from here.
