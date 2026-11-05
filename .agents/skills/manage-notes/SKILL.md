---
name: manage-notes
description: Create and update status notes for long tasks that span sessions or compactions. Read notes to resume context after loss.
---

## Purpose

Status notes preserve task progress across compactions and session boundaries.
When context is lost, the note tells the agent where it left off without
relying on the compacted summary alone.

## When to use

- **Create a note** at the start of any task expected to span multiple turns
  or when the agent anticipates compaction.
- **Update the note** after each meaningful unit of work (a file created, a
  feature completed, a decision made).
- **Read the note** when resuming a task — at session start or after
  compaction — to recover context that may have been summarized away.

## Note location

```
.agents/notes/<slug>.md
```

Notes are agent-internal files under `.agents/notes/`, separate from
human-facing `docs/`. OpenCode's skill discovery only scans for `SKILL.md`
and root `*.md` files in `.agents/skills/`, so arbitrary notes in
`.agents/notes/` do not interfere.

Use a short kebab-case slug that describes the task (e.g.
`auth-migration`, `sqlite-schema-design`, `notification-service`).

## Note format

The note is **internal to the agent**. No need for polished prose or human
readability — write in whatever format helps the agent resume efficiently.

Include at minimum:

```markdown
<!-- status-note for: <task-slug> -->
<!-- last-updated: <timestamp> -->

## Objective
One sentence describing the task goal.

## Done
- Item 1
- Item 2

## Next
- [ ] Next step 1
- [ ] Next step 2

## Decisions
- Decision made and why (brief)

## Key files
- `path/to/file` — why it matters

## Sessions
- `ses_abc123` — session that did X
```

## Git tracking

Notes live in `.agents/notes/` inside the project repository. Commit them
alongside the code changes they track.

## Search

If the agent cannot remember which note is relevant, use the session CLI
(see `session-cli` skill) to search recent conversation for the task name,
then read the corresponding note. Alternatively, list `.agents/notes/` and read
candidates.