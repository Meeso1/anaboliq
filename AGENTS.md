# AGENTS.md

## Project

`anaboliq` is a workout tracker and planner app focused on trend analysis and
progress tracking over time (not just logging individual sessions).

## Technology

- **Flutter/Dart**, targeting Android (only platform actively developed
  right now; other platform folders may exist from `flutter create` scaffolding
  but are not a priority).
- **Local-first**, likely local-only for now. Optional sync may be added
  later, but should never be a hard requirement for the app to function.
- **SQLite** for persistent storage (exact package choice, e.g. `drift` vs
  `sqflite`, still to be finalized/documented once added).
- Development happens on Linux (Pop!_OS). Avoid suggesting tools/workflows
  that don't work well on Linux.

## Key runtime requirements

- A workout in progress must show a **persistent notification** while
  running.
- Time-based exercises must **play a sound when they end**, even when the
  app is backgrounded or the screen is locked. This requires the timer to be
  driven by a native Android foreground service, not by a Dart-side timer
  that can be suspended by the OS.
- The app may access **location data** for some features.
- Must be buildable as an installable **APK** for local sideloading (no Play
  Store distribution planned at this stage).

## Workflow & Documentation Mandate

This project uses Spec-Driven Development, Architecture Decision Records (ADRs), and per-file Task tracking in `docs/`:

- `docs/specs/` — High-level behavioral and domain specifications (with links to code entry points, no code/schema dumps).
- `docs/adr/` — Architecture Decision Records documenting technical choices, rationale, and tradeoffs.
- `docs/tasks/` — Individual `TASK-NNNN-<slug>.md` files for requirements, features, bugs, tech-debt, and chores.

### Mandatory Skill Usage & Permissions

- **Before making any code changes** (features, bug fixes, refactors, chores), you **must** automatically load and follow the `dev-workflow` skill (`.agents/skills/dev-workflow/SKILL.md`) without waiting for the user to invoke it manually.
- **After completing code changes**, you **must** execute the `review-and-introspect` skill (`.agents/skills/review-and-introspect/SKILL.md`) to perform immediate code cleanup and log any emergent structural friction as `tech-debt` tasks.
- Use `manage-spec`, `manage-adr`, and `manage-task` whenever creating or updating specs, ADRs, or task files.
- **Spec commit referencing:** tasks record the git commit hash of the docs they were written against (`spec_commit:` in task frontmatter — single value, refreshed on each task edit). Commit spec/ADR changes first, then create/update tasks with that hash. Tasks reference specs instead of duplicating them.
- **Brainstorming vs. implementation mode:** When the conversation is exploratory — "what could we do?", "what are the options?", "let's think through this" — do **not** make any code or documentation changes. Only propose, outline, or discuss ideas in the response. Wait for an explicit commitment ("let's do that", "implement option B", "go ahead") before touching files. This prevents premature changes during design discussions.
- **Command Allowlist & Unsandboxed Operations (`unsandboxed_ops`):**
  - Project-scoped tool permissions live in `opencode.jsonc` (OpenCode) and `.zed/settings.json` (Zed).
  - Operations that cannot run inside Zed's Bubblewrap (`bwrap`) sandbox (such as local Git mutations: `git_add`, `git_commit`, `git_branch`, `git_restore`) are exposed as structured MCP tools via the isolated `uv` project in `.agents/unsandboxed_ops/` (`mcp:unsandboxed_ops:*`). Always prefer these MCP tools over requesting `unsandboxed: true` in `terminal`.
  - Whenever you encounter a workflow command that is not yet auto-approved (or needs a new structured unsandboxed operation), propose and apply an edit to `opencode.jsonc` or `.zed/settings.json` (and `.agents/unsandboxed_ops/server.py` if unsandboxed execution is required). Both locations are protected by confirmation rules so the editor will ask the user to approve the change. Never allow `git push` or remote-destructive git commands.

## Status

This file is intentionally minimal and delegates specific workflows to `.agents/skills/`.
