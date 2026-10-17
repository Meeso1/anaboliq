---
name: manage-task
description: Create, query, filter, and update task files in docs/tasks/. Use when tracking requirements, features, bugs, tech-debt, or chores.
---

# Manage Tasks (`manage-task`)

Use this skill to create, search, filter, or update tasks in `docs/tasks/`.

## File Naming & Numbering

- Every task lives in its own Markdown file: `docs/tasks/TASK-NNNN-<kebab-case-slug>.md`.
- Before creating a new task, run `find_path` with glob `**/docs/tasks/TASK-*.md` to determine the next sequential 4-digit ID (`TASK-0001`, `TASK-0002`, etc.).

## Grep-Friendly Frontmatter Schema

Every task file **must** begin with YAML frontmatter containing a canonical single-line `query:` field in the exact attribute order `status:<status> type:<type> priority:<priority>`:

```markdown
---
id: TASK-NNNN
title: <Concise task title>
query: status:<status> type:<type> priority:<priority>
created: YYYY-MM-DD
updated: YYYY-MM-DD
specs:
  - docs/specs/<example>.md
adrs:
  - docs/adr/<NNNN-example>.md
spec_commit: <full git commit hash>
entry_points:
  - lib/path/to/file.dart
---

# TASK-NNNN: <Concise task title>

## Context / Description
Why this task exists and what problem or requirement it addresses.

## Scope & Acceptance Criteria
- [ ] Criterion 1
- [ ] Criterion 2

## Notes / Resolution
Optional implementation notes, links to follow-up tasks, or resolution summary.
```

### Allowed `query:` Values

- **`status`**: `open` | `in-progress` | `done` | `cancelled`
- **`type`**: `requirement` | `feature` | `bug` | `tech-debt` | `chore`
- **`priority`**: `high` | `medium` | `low`

## Spec Commit Referencing

Because specs in `docs/specs/` (and ADRs) may be edited later, every task must
record **which commit of the docs it was written against**:

- The frontmatter field `spec_commit:` holds a **single** full git commit hash.
- Set/refresh it **every time the task is created or materially edited** (scope,
  acceptance criteria, spec references), pointing at the commit that contains
  the current state of the referenced specs/ADRs.
- This means the value is effectively "one per edit of the task": the latest
  value always reflects the docs state the task was last validated against;
  previous values remain recoverable from the task file's git history.
- Prerequisite: **commit spec/ADR changes first**, then create or update the
  task with that commit's hash. Never reference a hash that doesn't contain the
  spec state the task describes.
- Tasks must **reference specs instead of duplicating them**: the task file
  carries scope, acceptance criteria, and links (`specs:`, `adrs:`), while the
  behavioral detail lives in the specs.
- When a spec changes in a way that could affect an existing open task, review
  the task and refresh its `spec_commit:` (updating the task if needed).

## Querying Tasks with `grep`

Because `query:` always follows `status:<status> type:<type> priority:<priority>` on a single line, use the `grep` tool with `include_pattern: "**/docs/tasks/*.md"` to filter tasks without reading every file:

- **All open tasks:** `^query: status:open`
- **All in-progress tasks:** `^query: status:in-progress`
- **All open tech-debt tasks:** `^query: status:open type:tech-debt`
- **All open high-priority tasks (any type):** `^query: status:open type:[a-z-]+ priority:high`
- **All open bugs:** `^query: status:open type:bug`
