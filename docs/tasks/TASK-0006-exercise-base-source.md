---
id: TASK-0006
title: Decide exercise base source (default exercise library)
query: status:done type:requirement priority:low
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/domain-glossary.md
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0002-data-model-and-snapshots.md
spec_commit: ec081ea3f895d9395c6517634d2e5b925dfd6307
entry_points:
  - lib/main.dart
---

# TASK-0006: Decide exercise base source (default exercise library)

## Context / Description

TASK-0005 covers custom exercises and the picker. Still open (deferred on
purpose): whether and how to ship a base of default exercises ("bench press"
etc.) — hardcoded list, bundled dataset, or a remote source later.

## Scope & Acceptance Criteria

- [ ] Decide the source of default exercises (hardcoded vs bundled asset vs remote) and whether it ships with the first release.
- [ ] If a source is chosen: specify seeding/import behavior and how updates interact with exercise immutability (ADR-0002: copy-based changes, soft delete).
- [ ] Update `docs/specs/workout-plans.md` / glossary if user-facing behavior changes.

## Notes / Resolution

- Not blocking TASK-0005; decide after the custom-exercise flow exists.
- **Decided (2026-11-06, product decision):** the first release ships **no
  default/base exercise library** — users create custom exercises or pick
  from previously defined custom ones (TASK-0005 as implemented). A seeded
  base (hardcoded list, bundled asset, or remote source later) remains an
  option for a future release; if added, seeding must respect exercise
  immutability (ADR-0002: copy-based changes, soft delete) and this task
  should be reopened to specify import/update behavior.
