---
id: TASK-0004
title: Local persistence foundation (SQLite storage layer)
query: status:open type:chore priority:high
created: 2026-10-17
updated: 2026-10-17
specs:
  - docs/specs/domain-glossary.md
  - docs/specs/workout-plans.md
  - docs/specs/workout-session.md
  - docs/specs/session-history.md
adrs: []
spec_commit: 9af35da
entry_points:
  - lib/main.dart
---

# TASK-0004: Local persistence foundation (SQLite storage layer)

## Context / Description

All three core feature areas (plan management, session tracking, session
history) depend on local persistent storage, which does not exist yet. The app
is local-first; SQLite is the agreed storage technology, but the exact package
choice (e.g. `drift` vs `sqflite`) is still open and must be documented in an
ADR before implementation.

## Scope & Acceptance Criteria

- [ ] ADR created for the SQLite package choice (see `manage-adr` skill), including rationale and tradeoffs.
- [ ] Storage layer added to the app (repositories/datasources) for plans, planned exercises, sessions, and performed exercises.
- [ ] Soft-delete convention from `docs/specs/domain-glossary.md` implemented as the default delete behavior (deleted records remain in the DB, marked deleted).
- [ ] Sessions stored as self-contained snapshots (plan name + performed exercises), independent of later plan edits/deletion.
- [ ] Schema supports session lifecycle statuses (running / completed / ended) and continuous persistence of in-progress sessions (a running session is a valid DB record that survives app restarts).
- [ ] Schema supports the behaviors in the referenced specs: plan ordering, exercise ordering within plans, set-level data (reps/time/weight), skipped/added sets, session total time.
- [ ] Unit tests covering basic CRUD and soft-delete behavior.

## Notes / Resolution

- Prerequisite for TASK-0001, TASK-0002, and TASK-0003.
- Keep the storage layer local-only; optional sync may come later but must not
  be a hard requirement (see `AGENTS.md`).
