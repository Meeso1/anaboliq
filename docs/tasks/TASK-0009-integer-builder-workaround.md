---
id: TASK-0009
title: Remove integer() workaround once build_runner >=5 is allowed
query: status:open type:tech-debt priority:low
created: 2026-11-06
updated: 2026-11-06
specs: []
adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
spec_commit: 2e7171efa3ac5126fb290fa2ac7963e784b87b86
entry_points:
  - lib/data/tables/
---

# TASK-0009: Remove integer() workaround once build_runner >=5 is allowed

## Context / Description

During TASK-0004 the drift code generation failed on all table classes when
run under the `build_runner` version that `riverpod_generator` (4.0.9) pins
via its `build <5.0.0` constraint: the older build runner's shared analyzer
resolves drift's `int()` column-builder call as a `dart:core` type
instantiation (`InstanceCreationExpressionImpl is not a subtype of
MethodInvocation`), breaking codegen for every table.

Workaround applied: all integer columns in `lib/data/tables/*.dart` use
drift's unambiguous `integer()` builder instead of `int()`, which is
functionally identical but not affected by the resolver confusion.

## Observed Friction

- New table columns must use `integer()` (not the drift-docs-typical `int()`)
  without an obvious reason; a future contributor copying examples from the
  drift docs will hit the same confusing codegen failure.
- `riverpod_generator` effectively pins the whole codegen toolchain to
  `build 4.x`, blocking newer `build_runner` features.

## Affected Entry Points

- `lib/data/tables/*.dart` (every `integer()` column).

## Proposed Improvement

1. When `riverpod_generator` relaxes its `build` constraint (or is otherwise
   updated so the newer build toolchain can be used), switch the table
   definitions back to the idiomatic `int()` builder.
2. Verify drift codegen (`dart run build_runner build
   --delete-conflicting-outputs`) succeeds, then remove this workaround note
   from the tables and from TASK-0004's resolution notes.

## Trigger / Urgency

Low urgency — the workaround is functionally identical and stable. Revisit
whenever `riverpod_generator` or `build_runner` dependencies are upgraded.
