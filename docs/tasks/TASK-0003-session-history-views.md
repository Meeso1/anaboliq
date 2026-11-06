---
id: TASK-0003
title: Session history views (calendar + list)
query: status:done type:feature priority:medium
created: 2026-10-17
updated: 2026-11-06
specs:
  - docs/specs/session-history.md
  - docs/specs/domain-glossary.md
adrs:
  - docs/adr/0001-sqlite-persistence-drift.md
  - docs/adr/0002-data-model-and-snapshots.md
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
spec_commit: ec081ea3f895d9395c6517634d2e5b925dfd6307
entry_points:
  - lib/features/history/history_screen.dart
  - lib/features/history/day_sessions_screen.dart
  - lib/features/history/session_detail_screen.dart
  - lib/features/history/history_routes.dart
  - lib/features/history/providers/history_providers.dart
  - lib/features/history/models/history_models.dart
  - lib/features/history/widgets/
  - lib/data/repositories/sessions_repository.dart
---

# TASK-0003: Session history views (calendar + list)

## Context / Description

Implements the third core capability: viewing past sessions. Explicitly
minimal for now (lower priority than plan management and session tracking);
trend analysis will build on this later. Behavior is specified in
`docs/specs/session-history.md`.

## Scope & Acceptance Criteria

- [x] Calendar view marking days on which sessions occurred (including days with running sessions).
- [x] Selecting a calendar day navigates to that day's sessions (day-level navigation, not directly to a single session).
- [x] List view showing sessions chronologically with date, source plan name, performed exercises in performed order (including session reordering), and total time.
- [x] Session detail view: date, source plan, performed exercises with sets, total time.
- [x] Running sessions visible in history (marked as in progress) with actions to continue (resume) or end them (end records not-done work as skipped, plan untouched).
- [x] History renders from session snapshots (unaffected by plan edits/deletion).
- [x] Widget tests for calendar day marking, navigation to a day's sessions, and running-session continue/end actions.

## Notes / Resolution

- Depends on TASK-0004 (persistence); benefits from TASK-0002 producing real
  sessions but can be developed against seeded test data.
- History is read-only for completed/ended sessions per the spec; running
  sessions can be continued or ended from here.

## Resolution (2026-11-06)

Implemented in full, all acceptance criteria met. Verification:
`dart run build_runner build` clean, `flutter analyze` clean, `flutter test`
68/68 passing (57 pre-existing + 9 new history widget tests + 2 new
repository tests, with the shell smoke test updated off the placeholder), and
`flutter build apk --debug` succeeds.

### Structure & routing

- `lib/features/history/history_screen.dart` — the History tab
  (`/history`, replaces the shell placeholder): month calendar on top,
  chronological session list below (both fed by the same overview stream).
- `lib/features/history/day_sessions_screen.dart` — `/history/day/:date`
  (`:date` = `yyyy-MM-dd` local day key): the day's sessions, newest first.
- `lib/features/history/session_detail_screen.dart` —
  `/history/session/:id`: date, plan-name snapshot, performed exercises with
  their sets (planned vs actual values, done/skipped/pending chips), total
  time. Read-only; a running session gets a Continue/End action bar.
- `lib/features/history/history_routes.dart` — route path constants and the
  day-key encode/parse helpers (`DateTime.parse` is avoided for date-only
  strings because it would parse them as UTC).
- Day and detail routes are pushed OUTSIDE the shell (ADR-0005), so back
  returns to the history tab; `/history` stays a shell tab.
- `lib/app.dart` — day/detail routes registered; `_HistoryPlaceholder`
  replaced by `HistoryScreen`; malformed `:date` renders an error page.

### Decisions

- **Hand-rolled calendar** (`widgets/history_calendar.dart`) instead of the
  `table_calendar` package: the marker model is a plain `Set<DateTime>` of
  local day keys, trivially testable, no new dependency. Month navigation
  via chevrons; markers/selection/today-outline derive from inputs only.
- **DTO reuse over duplication**: history reuses the session feature's
  `SessionDetailSummary`/`SessionSummary` DTOs (TASK-0010 convention — no
  drift rows cross the layer boundary). `models/history_models.dart` adds
  only history-specific helpers: local-day keys, day grouping, elapsed
  formatting. One repository stream (`watchSessionHistory()` →
  `historyOverviewProvider`) drives calendar, list, and day view.
- **Repository**: new `watchSessionHistory()` joins sessions ⟕
  performed_exercises ⟕ exercises ⟕ performed_sets (soft-delete filtered),
  newest-first with an id tiebreaker to keep each session's rows contiguous,
  grouped into the existing `SessionDetail` aggregate. It re-emits on any
  session/performed-row change, so in-session edits of a running session
  stay live in history. Soft-deleted exercise definitions still resolve.
- **Continue/End reuse the session feature's `SessionController`**: Continue
  pushes the existing `/session/:id` route (which re-arms the foreground
  service, ADR-0005); End calls `endSession` (pending→skipped, plan
  untouched) **and stops the native foreground service** — ending from
  history must not leave the notification running. The confirmed
  End flow lives once in `widgets/session_actions.dart`
  (`confirmEndSession`) and is shared by the list, the day view, and the
  detail screen (extracted during post-implementation review).
- **Running-session elapsed-so-far**: total time is
  `finished_at − started_at`, or `now − started_at` while running
  (ADR-0002 rule 4); history screens run a one-second display ticker
  (same pattern as the session screen; tests use bounded pumping instead of
  `pumpAndSettle`).
- List ordering is newest-first (chronological, most recent at top),
  matching the repository's `watchSessions()` convention; within a day,
  newest first as well.

### Bug found & fixed (affects TASK-0002 scope)

- `SessionsRepository.endSession` marked **every** pending set in the
  `performed_sets` table as skipped instead of only the ended session's own
  sets — ending session B silently rewrote pending sets of other sessions
  (e.g. a completed session whose sets the user never resolved). The new
  repository test caught it; the update is now scoped to the session's
  performed exercises (`performed_exercises.session_id = :id`). The
  existing TASK-0002 tests still pass; recommend a short regression test
  addition to TASK-0002's suite or acceptance of the coverage in
  TASK-0003's tests (already covers two sessions).

### Tests

- `test/data/sessions_repository_test.dart` — history overview group:
  newest-first grouping with performed order incl. reordering, soft-deleted
  exercise resolution, live re-emission, soft-deleted session hidden.
- `test/features/history/history_screen_test.dart` — calendar day marking
  (completed + running, unmarked day negative), day selection navigation →
  day view → detail, month navigation to another month's markers, list
  content/order (plan name, performed order after session reorder, total
  time), running-session End flow with DB assertions (skipped marking, plan
  untouched, actions disappear), Continue into the in-workout screen,
  snapshot stability under later plan rename/delete.
- `test/features/history/session_detail_screen_test.dart` — snapshot
  rendering (planned vs actual values, statuses, date, total time),
  read-only assertions, running-session detail actions.
- `test/widget_test.dart` — shell smoke test now asserts the real history
  screen instead of the placeholder.
