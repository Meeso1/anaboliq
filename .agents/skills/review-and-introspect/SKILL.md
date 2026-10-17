---
name: review-and-introspect
description: Post-implementation self-review, validation, cleanup, and emergent tech-debt introspection. Run this after completing code changes.
---

# Post-Implementation Review & Introspection (`review-and-introspect`)

Run this workflow after implementing code changes and before yielding back to the user. It has two mandatory phases: immediate code cleanup and structural tech-debt introspection.

## Phase 1: Self-Review & Immediate Cleanup (Fix Now)

Review all modified and newly created files:

1. **Code Cleanliness:**
   - Check for clear naming, single responsibility, proper null-safety usage, and absence of dead code, leftover debug prints, or unused imports.
   - Ensure error states and edge cases required by the spec are handled cleanly rather than ignored.
   - Fix any localized issues immediately. Do not defer small, localized cleanups to tech-debt tasks.
2. **Automated Validation:**
   - Run `flutter analyze` and relevant `flutter test` targets via the `terminal` tool (or `diagnostics` tool) to verify there are no new warnings, errors, or broken tests.

## Phase 2: Structural Introspection (Detect Emergent Tech Debt)

Tech debt in this project is not "hacky code written to save time"—it is **emergent structural friction** that gradually creeps in as the codebase evolves.

Step back and evaluate the change you just made against these questions:

1. **Boilerplate & Friction:** Did implementing this change require tedious, repetitive edits across multiple places (e.g., cumbersome DB migration steps, manual wiring across too many layers, repetitive serialization)?
2. **Stretched Abstractions:** Did you have to bend an existing class, service, or state management pattern in a way it wasn't originally designed for?
3. **Leaky Boundaries:** Is logic leaking between UI widgets, domain models, persistence, or native Android service channels in a way that will make future features harder to build or test?
4. **Missing Infrastructure:** Is the project missing a shared utility, test harness, or convention that would make similar future tasks cleaner and less error-prone?

### Action When Friction Is Detected

If you answer **yes** to any of the above:

1. Use the `manage-task` convention to create a new task file in `docs/tasks/TASK-NNNN-<slug>.md` with `type:tech-debt` in its `query:` field.
2. In the task body, clearly document:
   - **Observed Friction:** What felt awkward, repetitive, or brittle during the recent implementation.
   - **Affected Entry Points:** Specific files/classes involved.
   - **Proposed Improvement:** Concrete refactoring or architectural adjustment to resolve it.
   - **Trigger / Urgency:** Whether it should be tackled immediately or before a specific upcoming feature.
3. Mention any newly logged `tech-debt` tasks in your final summary to the user.
