---
id: TASK-0006
title: Decide exercise base source (default exercise library)
query: status:open type:requirement priority:low
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/domain-glossary.md
  - docs/specs/workout-plans.md
adrs:
  - docs/adr/0002-data-model-and-snapshots.md
spec_commit: 6d4311ce2e1f2077a3f849d25414c817c3a0c095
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
