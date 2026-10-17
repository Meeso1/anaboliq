---
name: manage-spec
description: Create or update high-level behavioral specifications in docs/specs/. Use when defining or modifying app features, screens, user flows, or domain rules.
---

# Manage Specifications (`manage-spec`)

Use this skill whenever creating or updating feature or domain specifications in `docs/specs/`.

## Core Principles

1. **High-Level Intent Only:**
   - Document *what* the feature or system does, user flows, UX behavior, business/domain rules, and edge cases.
   - **Never** include verbatim code snippets, SQL/database schemas, or low-level method signatures. Git tracks the code; specs track the baseline behavior.
2. **Link to Code Entry Points:**
   - Every spec for an implemented feature must reference the primary code entry points (file paths and top-level classes/services) so anyone reading the spec knows where the implementation starts.

## File Naming & Location

- Place specs in `docs/specs/<feature-or-domain-slug>.md` (e.g., `docs/specs/workout-session.md`, `docs/specs/trend-analysis.md`).

## Spec Template

```markdown
---
title: <Human-Readable Feature/Domain Title>
status: draft | active | deprecated
updated: YYYY-MM-DD
related_adrs:
  - docs/adr/NNNN-slug.md
---

# <Feature/Domain Title>

## Overview
High-level summary of what this part of the app does and the user problem it solves.

## Code Entry Points
- `lib/path/to/file.dart` (`ClassName`) — Brief role description (or `_Not yet implemented_` if still in planning).

## User Flows & Behavior
- Step-by-step description of how the user interacts with this feature and how the app responds.

## Domain Rules & Constraints
- Key invariants, calculation rules, background behavior requirements, and edge cases.
```

## Updating Existing Specs

- When a feature's behavior changes, update the existing spec in place so `docs/specs/` always reflects the **current baseline** of how the app works.
- Update the `updated:` date and `Code Entry Points` whenever relevant files or classes change.
- **Commit spec changes before tasks reference them.** Tasks record the git commit hash of the docs they were written against (`spec_commit:` — see the `manage-task` skill), so spec edits must be committed first, and any open tasks referencing the changed spec should then be reviewed and their `spec_commit:` refreshed.
- Keep domain terminology consistent with `docs/specs/domain-glossary.md`; do not introduce synonymous terms (e.g. "workout" vs "session") in specs.
