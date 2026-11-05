---
name: session-cli
description: Query OpenCode session history from the local database — list, show, and search past conversations.
---

## Purpose

When context is lost (compaction, new session), use this CLI to recover
information from previous conversations without putting it back into the
model's context window.

The tool reads `~/.local/share/opencode/opencode.db` directly — it does not
go through the OpenCode API and does not affect the current session.

## Invocation

All commands run from the project root:

```bash
uv run --project .agents/tools/session-cli python .agents/tools/session-cli/session_cli.py <command> [options]
```

## Commands

### list — list recent sessions

```bash
uv run --project .agents/tools/session-cli python .agents/tools/session-cli/session_cli.py list [--limit N]
```

Shows session ID, last update time, message count, and title. Use this to
find the session you need by title or recency.

### show — view session messages

```bash
uv run --project .agents/tools/session-cli python .agents/tools/session-cli/session_cli.py show SESSION_ID [--limit N]
```

Prints messages from the session with role indicators (👤 user, 🤖 assistant)
and timestamps. Reasoning blocks are prefixed `[reasoning]`, tool calls
are shown as `[tool: name]`.

Use a high `--limit` (or omit it, default 500) to see the full conversation.

### search — search across all sessions

```bash
uv run --project .agents/tools/session-cli python .agents/tools/session-cli/session_cli.py search "query text" [--limit N]
```

Full-text search across message data in all sessions. Returns matching
messages with their session and timestamp.

## When to use

- **After compaction** — the summary may not capture every detail. Search
  for specific topics or show the session to recover decisions, file paths,
  or implementation details.
- **Resuming a task** — list recent sessions to find the one where you left
  off, then show its messages to recover full context.
- **Cross-referencing** — search for a class name, file path, or error
  message to find when and how it was discussed.

## Limitations

- Only searches message text, not tool results or file contents.
- The database schema is internal to OpenCode and may change across versions.
- Large sessions produce a lot of output — pipe through `head` or `grep` when
  needed.