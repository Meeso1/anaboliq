---
id: TASK-0007
title: Spec trend analysis & progress tracking (the app's core focus)
query: status:open type:requirement priority:medium
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/session-history.md
  - docs/specs/domain-glossary.md
adrs:
  - docs/adr/0002-data-model-and-snapshots.md
spec_commit: 6d4311ce2e1f2077a3f849d25414c817c3a0c095
entry_points:
  - lib/main.dart
---

# TASK-0007: Spec trend analysis & progress tracking (the app's core focus)

## Context / Description

The app's stated focus (README, AGENTS.md) is trend analysis and progress
tracking over time, not just logging sessions. `docs/specs/session-history.md`
is intentionally minimal and says trends will build on it later — so the trend
feature area currently has no spec at all.

## Scope & Acceptance Criteria

- [ ] Write `docs/specs/trend-analysis.md`: what trends/progress views exist (per exercise, per plan, over time), what is computed, and how they read session history.
- [ ] Link it from `session-history.md` and the glossary.
- [ ] Create feature task(s) from the spec once written.

## Notes / Resolution

- Blocked on nothing, but deliberately after the core loop (TASK-0001–0003)
  works, since trends need real session data to be meaningful.
