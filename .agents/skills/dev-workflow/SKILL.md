---
name: dev-workflow
description: Mandatory core workflow for implementing features, bug fixes, refactors, or any code changes in anaboliq. Load this automatically before modifying code.
---

# Development Workflow (`dev-workflow`)

Use this skill whenever the user asks to implement a feature, fix a bug, refactor code, or execute a task in `anaboliq`.

## 1. Pre-Implementation Context Gathering

Before writing or editing any code:

1. **Locate Relevant Task(s):**
   - Search `docs/tasks/` using `grep` (e.g., `^query: status:(open|in-progress)`) or `find_path` to see if a task already exists for this work.
   - If working on a tracked task, update its `query:` line status to `status:in-progress` (refer to the `manage-task` skill for format rules).
2. **Read Relevant Specs & ADRs:**
   - Check `docs/specs/` for behavioral specifications covering the domain or screen being modified.
   - Check `docs/adr/` for architectural decisions governing the technology, patterns, or boundaries involved.
   - Follow the `entry_points` listed in those specs and ADRs to locate the relevant source files quickly.
3. **Respect Spec Commit Referencing:**
   - When creating or materially editing a task, first ensure the referenced specs/ADRs are committed, then set the task's `spec_commit:` frontmatter field to that commit's full hash (see the `manage-task` skill).
   - Tasks reference specs; do not duplicate behavioral detail from specs inside task files.
4. **Clarify Missing Baseline:**
   - If the request introduces a major new architectural decision (e.g., choosing a package, defining a native bridge protocol) or a new user-facing feature without a spec, propose creating/updating the ADR (`manage-adr`) or spec (`manage-spec`) first or alongside the implementation.

## 2. Implementation Standards

- **No Shortcuts or Hacks:** Write clean, idiomatic, well-structured Dart/Kotlin code from the start. Even in a high-level "vibe coding" workflow, code quality must remain production-grade.
- **Respect Architectural Boundaries:** Adhere to the decisions recorded in `docs/adr/` and the behavioral rules in `docs/specs/`.

## 3. Post-Implementation Sync

After completing the code changes:

1. **Sync Specs & ADRs:**
   - If new screens, controllers, services, or entry points were added, renamed, or moved, update the `Entry Points` section of the relevant files in `docs/specs/` and `docs/adr/`.
   - If behavior changed intentionally, update the relevant spec in `docs/specs/`.
2. **Run Self-Review & Tech-Debt Introspection:**
   - Load and execute the `review-and-introspect` skill before concluding the task.
3. **Update Task Status:**
   - If this work corresponds to a task in `docs/tasks/`, update its `query:` status to `status:done` (and update the `updated:` date).
   - If specs/ADRs were changed as part of this work, commit those doc changes first, then refresh the task's `spec_commit:` to the new docs commit.
4. **Update Terminal Allowlist / `unsandboxed_ops` (If Needed):**
   - For local Git mutations (`git_add`, `git_commit`, `git_branch`, `git_restore`), use the `unsandboxed_ops` MCP tools (`mcp:unsandboxed_ops:*`) rather than `terminal` with `unsandboxed: true`.
   - If any terminal command executed as part of the workflow required manual user confirmation because it was not yet covered by `.zed/settings.json` (`agent.tool_permissions.tools.terminal.always_allow`), edit `.zed/settings.json` to add a scoped regex pattern for it (or add a structured tool to `.agents/unsandboxed_ops/server.py` if it cannot run inside the OS sandbox). Never allow `git push` or destructive commands.
