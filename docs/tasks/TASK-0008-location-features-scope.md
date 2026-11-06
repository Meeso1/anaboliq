---
id: TASK-0008
title: Define scope of location-based features
query: status:done type:requirement priority:low
created: 2026-11-06
updated: 2026-11-06
specs:
  - docs/specs/domain-glossary.md
adrs: []
spec_commit: dee564c26b394ff7362beb2ae5ff5f065ca2c79d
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
- **Decided (2026-11-06, product decision):** location is **out of scope for
  the first releases** — no location-based feature is spec'd, no location
  permissions are in the manifest, and the mention was removed from
  `AGENTS.md` (commit dee564c). If a location feature is ever proposed, reopen
  this task and write the spec (permissions, when location is recorded, how
  it is stored) before touching the manifest.
