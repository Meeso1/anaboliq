---
title: Domain Glossary & General Rules
status: draft
updated: 2026-11-05
related_adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0002-data-model-and-snapshots.md
---

# Domain Glossary & General Rules

## Overview

Standardized domain language used across all specs, tasks, ADRs, and code in
anaboliq. Keeping terminology consistent prevents ambiguity between "what the
user plans" and "what the user actually did". This spec also records general
domain-wide rules that individual feature specs rely on.

## Code Entry Points

- `lib/data/tables/*.dart` — drift table definitions implementing the
  glossary's entities and the soft-delete rule (`deleted_at` columns).
- `lib/data/repositories/*.dart` — plans, exercises, and sessions
  repositories; the only places that touch the database (ADR-0004 layering
  rule).
- `lib/features/exercises/` — exercise library & picker (TASK-0005):
  `providers/exercises_providers.dart` (reactive library stream + mutation
  controller), `widgets/exercise_picker.dart` (`showExercisePicker` +
  embeddable `ExercisePickerSheet`), `widgets/exercise_create_form.dart`,
  `widgets/tracking_kind_label.dart`, `models/exercise_summary.dart`.
- `lib/main.dart` / `lib/app.dart` — app bootstrap and navigation shell
  (Plans · History tabs; the plans screen is TASK-0001, the history views
  TASK-0003).

## Glossary

- **Workout plan (plan)** — A named, ordered collection of planned exercises.
  Plans are "loose": each plan is a standalone routine; there is no grouping of
  plans into days, splits, or programs (may be added later).
- **Exercise** — An immutable, reusable exercise definition (e.g. "Bench
  press"): name, description, a tracking kind (**reps + weight**, **time**, or
  **distance**), and optional metadata (trained muscle/area, color). Exercises
  are never edited in place — any change is copy-based (a new exercise is
  created). Removing an exercise from the library is a soft delete and never
  affects plans or sessions that reference it.
- **Planned exercise** — A single entry within a plan: a reference to an
  **exercise** plus its planned configuration (sets with
  reps/duration/distance/weight) and a position in the plan's exercise order.
- **Set** — A single unit of work within an exercise. The kind of a set follows
  the exercise's tracking kind: **reps-based** (count of repetitions, optionally
  with weight), **time-based** (a duration to be performed), or
  **distance-based** (a distance to cover).
- **Time-based exercise** — An exercise whose sets are defined by duration; the
  app counts down the remaining time and signals when the time is up.
- **Session (workout session)** — One instance of executing a plan (or a
  modified subset of it). A session records when it happened, which plan it was
  based on, which exercises were performed (including any reordering or edits),
  and its total time.
- **Performed exercise** — An entry as actually executed within a session: a
  reference to an **exercise**, including deviations from the plan (different
  reps, skipped or added sets, changed order).
- **Session status** — Lifecycle state of a session:
  - **Running** — In progress; state is persisted continuously and survives
    app restarts.
  - **Completed** — Finished normally and saved; performed exercises were
    written back to the plan.
  - **Ended** — Finished early without completing; not-done exercises/sets are
    recorded as skipped, and the plan is not updated.
- **Session snapshot** — The self-contained copy of plan data a session keeps
  (the plan link plus its name, and copies of the planned exercises/sets), so
  that later edits to (or deletion of) the plan never alter recorded history.
  Exercise definitions are referenced, not copied (they are immutable).

## General Domain Rules

- **Soft delete by default.** User-facing delete actions mark records as
  deleted in the local database instead of physically removing them. This is a
  default, not an absolute rule; exceptions must be justified in the relevant
  spec or ADR. It applies to plans, planned exercises, sessions, and exercises
  (removing an exercise from the library only hides it).
- **Sessions are self-contained.** Deleting or editing a plan never changes
  past sessions; sessions always display from their own snapshot.
- **Session state is always persisted.** A session — including a running one —
  is a valid database record at all times; there is no discard path that loses
  session data. Running sessions appear in history and can be continued or
  ended (see [workout-session.md](workout-session.md)).
- **Session changes stay local until saved.** Anything the user changes during
  a session affects only that session. The source plan is updated only by an
  explicit save when the workout is completed (see
  [workout-session.md](workout-session.md)).