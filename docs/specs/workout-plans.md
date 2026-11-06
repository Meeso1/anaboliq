---
title: Workout Plans (Create & Edit)
status: draft
updated: 2026-11-07
related_adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0002-data-model-and-snapshots.md
---

# Workout Plans

## Overview

Users create and maintain workout plans that sessions are based on. Plans are
"loose" for now: each plan is a standalone, ordered list of exercises, with no
grouping into days or programs. This screen is also the entry point for
starting a session (see [workout-session.md](workout-session.md)).

## Code Entry Points

- `lib/data/repositories/plans_repository.dart` — plan and planned
  exercise/set storage (create, rename, reorder, soft delete, reactive
  `watch()` streams).
- `lib/data/tables/plans.dart`, `planned_exercises.dart`, `planned_sets.dart`,
  `exercises.dart` — the underlying drift tables (ADR-0002).
- `lib/features/exercises/widgets/exercise_picker.dart` — `showExercisePicker`
  / `ExercisePickerSheet`, the route-agnostic add-exercise flow used from the
  plan screen (ADR-0005: no Exercises tab; library management — soft delete —
  lives inside this picker flow).
- `lib/features/plans/plans_screen.dart` — the plan management screen
  (TASK-0001): plan carousel, exercise list, create/rename/delete/reorder
  (explicit modes), add/edit planned exercises and sets.
- `lib/features/plans/providers/plans_providers.dart` — reactive plans list,
  selected-plan state and the plan mutation controller.
- `lib/features/plans/models/plan_summary.dart`, `plan_detail.dart` —
  feature-layer DTOs (ADR-0004: providers never expose drift row types).
- `lib/features/plans/widgets/` — `plan_carousel.dart` (compact plan
  panels — rename/reorder/delete live behind a long-press on the plan name
  via `plan_actions_sheet.dart`, TASK-0022 — plus the plan reorder list),
  `planned_exercise_tile.dart` (compact summary: exercise name + set count
  only, TASK-0014), `planned_exercise_reorder_list.dart`,
  `set_editor_sheet.dart` (opens automatically after adding an exercise,
  TASK-0015; its own "Add set" action stages new sets from the same shared
  defaults, TASK-0023), `plan_name_dialog.dart`, `confirm_delete_dialog.dart`.
- `lib/features/plans/models/planned_set_defaults.dart` — the pure default
  derivation for new planned sets (TASK-0015/0016):
  `defaultPlannedSetInputFromHistory(trackingKind, lastPerformed)` maps the
  last performed values onto the fields of the tracking kind and falls back
  to the fixed `defaultPlannedSetInput(trackingKind)` (8 reps @ 0 kg / 60 s
  / 1000 m) when there is no history. The repository lookup behind
  `lastPerformed` is `SessionsRepository.getLatestPerformedValues`
  (workout-session.md); the controller exposes the combination as
  `PlansController.defaultPlannedSetInputFor`, the one entry point both
  consumption paths share (TASK-0016/0023).
- `lib/features/session/session_placeholder.dart` — `startWorkoutRoute`
  (`/session/new`), the pushed route outside the shell opened by the
  plan screen's start-workout button (session behavior is TASK-0002).

## User Flows & Behavior

### Browsing plans

- The plan screen shows the user's plans as a horizontally scrollable carousel
  positioned near the top of the screen — below the app bar, above the exercise
  list (not at the very top of the screen).
- Scrolling/swiping the carousel left or right brings the previous or next plan
  into view; the exercise list below always shows the currently selected plan.
- The selected plan's exercises are listed below the carousel and scroll
  vertically.
- A workout session can be started from this screen for the selected plan.

### Creating & editing plans

- The user can create a new plan. A new plan starts empty; exercises are added
  afterwards.
- The user can rename a plan.
- Secondary plan actions — rename, the reorder-mode entry, delete — are
  reached through a long-press on the plan name in the carousel; creating a
  plan, selecting a plan and starting a workout stay directly reachable on
  the screen surface (TASK-0022).
- The user can reorder plans. Reordering is an explicit action (e.g. via a
  dedicated edit/reorder mode), not free drag-and-drop, so plans cannot be
  reordered accidentally.
- The user can delete a plan. Deletion requires confirmation. Deletion is soft
  (see [domain-glossary.md](domain-glossary.md)).

### Managing exercises within a plan

- The plan's exercises are listed in order. Each entry shows a compact
  summary — the exercise name and its set count (e.g. "Bench press · 3
  sets"); the tracking kind and per-set values stay in the set editor
  (TASK-0014).
- The user can add an exercise via a button at the bottom of the exercise list:
  they pick a previously defined **exercise** (see
  [domain-glossary.md](domain-glossary.md)) or create a custom one (name,
  description, tracking kind, optional metadata such as trained muscle or
  color), which can then be reused in other plans.
- A newly added planned exercise starts with exactly one planned set
  carrying default values, and its set editor opens right away so the
  defaults can be adjusted (TASK-0015). The default values are **last
  performed values** (TASK-0016): the most recent session — by
  `started_at`, any status (running, completed, ended), non-deleted — that
  contains a **done** performed set of the exercise contributes that
  session's done set that comes last in performed order; its actual values
  are used, falling back to that set's planned values where nothing was
  logged. Skipped and pending sets never qualify, so a newer session whose
  sets were all skipped does not shadow an older session's done sets.
  Exercises with no such history fall back to the fixed defaults (8 reps @
  0 kg / 60 s / 1000 m, TASK-0015). The user sees and can edit the
  pre-filled values before saving.
- The same last-performed default applies when adding a set inside the set
  editor (TASK-0023): the editor's "Add set" stages the new set pre-filled
  from the same history-aware default of the exercise being edited — one
  source of new-set values, not one for the add-exercise flow and another
  for the editor.
- The user can edit an exercise: number of sets, reps or duration, weight, and
  similar per-exercise configuration.
- The user can delete an exercise; deletion requires confirmation and is soft.
- The user can reorder exercises via an explicit reorder mode toggled by a
  button next to the add-exercise button (both reorder entries share the same
  reorder icon, TASK-0017); drag-to-reorder is only active inside that mode to
  avoid accidental changes.

## Domain Rules & Constraints

- A plan's name is required and must be non-empty. Duplicate plan names are
  allowed for now.
- A plan may contain zero exercises; an empty plan is valid.
- Deleting a plan does not delete or alter past sessions (sessions are
  self-contained snapshots).
- Starting a session snapshots the plan; later edits to the plan never affect
  running or past sessions.
- Soft delete applies to plans, planned exercises, and exercises.
- Exercises are immutable: they are never edited in place (any change is
  copy-based), and removing one from the library never affects plans or
  sessions referencing it.