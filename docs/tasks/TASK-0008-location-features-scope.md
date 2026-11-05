---
id: TASK-0008
title: Define scope of location-based features
query: status:open type:requirement priority:low
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/domain-glossary.md
adrs: []
spec_commit: 6d4311ce2e1f2077a3f849d25414c817c3a0c095
entry_points:
  - lib/main.dart
---

# TASK-0008: Define scope of location-based features

## Context / Description

`AGENTS.md` says the app "may access location data for some features", but no
spec defines any location-based feature yet.

## Scope & Acceptance Criteria

- [ ] Decide whether any location feature is in scope for the first releases (e.g. tagging sessions with a place/gym), or drop location entirely for now.
- [ ] If kept: write a spec covering permission requests (Android `ACCESS_FINE_LOCATION` etc.), when location is recorded, and how it is stored (soft-delete/retention rules).
- [ ] If dropped: remove the mention from `AGENTS.md`.

## Notes / Resolution

- Low priority; decide before any permission is added to the manifest.
