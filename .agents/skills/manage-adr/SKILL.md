---
name: manage-adr
description: Create or supersede Architecture Decision Records (ADRs) in docs/adr/. Use when making, documenting, or revising technical or architectural choices.
---

# Manage Architecture Decision Records (`manage-adr`)

Use this skill whenever making or documenting significant technical choices (e.g., selecting libraries, defining state management patterns, designing Android native service communication, structuring persistence).

## Core Principles

1. **Focus on the "Why" and "When":**
   - Record the context, constraints, alternatives considered, the decision made, and its consequences/tradeoffs.
   - Do **not** include raw code dumps or detailed database schemas.
2. **Reference Code Entry Points:**
   - Once implemented, link to the main files/classes where this architectural decision is realized.
3. **Immutable History (Superseding):**
   - Minor clarifications or entry-point link updates can be edited in place.
   - If an architectural decision is reversed or replaced later, do **not** overwrite the old ADR's reasoning. Instead, create a new ADR, set its status to `accepted`, and update the old ADR's `status` to `superseded by ADR-NNNN`.

## File Naming & Numbering

- Check existing files in `docs/adr/` using `find_path` to determine the next sequential 4-digit number.
- Name the file `docs/adr/NNNN-<kebab-case-title>.md` (e.g., `docs/adr/0001-local-database-engine.md`).

## ADR Template

```markdown
---
id: ADR-NNNN
title: <Decision Title>
date: YYYY-MM-DD
status: proposed | accepted | superseded by ADR-XXXX
---

# ADR-NNNN: <Decision Title>

## Context
What problem or requirement prompts this decision? What are the project constraints?

## Decision
What approach, pattern, or technology did we choose, and why?

## Alternatives Considered
- **Option A:** Brief pros/cons and why it was rejected.
- **Option B:** Brief pros/cons and why it was rejected.

## Consequences & Tradeoffs
What becomes easier? What becomes harder or requires ongoing attention?

## Code Entry Points
- `lib/path/to/entry.dart` (`ClassName`) — Where this decision is implemented (or `_Pending implementation_`).
```
