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

## Querying Tasks with `grep`

Because `query:` always follows `status:<status> type:<type> priority:<priority>` on a single line, use the `grep` tool with `include_pattern: "**/docs/tasks/*.md"` to filter tasks without reading every file:

- **All open tasks:** `^query: status:open`
- **All in-progress tasks:** `^query: status:in-progress`
- **All open tech-debt tasks:** `^query: status:open type:tech-debt`
- **All open high-priority tasks (any type):** `^query: status:open type:[a-z-]+ priority:high`
- **All open bugs:** `^query: status:open type:bug`
