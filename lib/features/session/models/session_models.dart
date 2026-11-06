import '../../../data/database.dart';
import '../../../data/repositories/sessions_repository.dart'
    show PerformedExerciseDetail, SessionDetail;
import '../../../data/tables/performed_sets.dart' show PerformedSetStatus;
import '../../../data/tables/sessions.dart';
import '../../exercises/models/exercise_summary.dart';

/// UI-facing representation of one performed set: the planned target values
/// (copied at session start), the actual values the user logged, the set's
/// resolution status and the timer bookkeeping.
///
/// Feature-layer DTO convention (TASK-0010): plain Dart class mapped from the
/// drift row; drift-generated types never appear in provider signatures.
class PerformedSetSummary {
  const PerformedSetSummary({
    required this.id,
    required this.position,
    required this.status,
    this.plannedSetId,
    this.plannedReps,
    this.plannedDurationSeconds,
    this.plannedDistance,
    this.plannedWeight,
    this.actualReps,
    this.actualDurationSeconds,
    this.actualDistance,
    this.actualWeight,
    this.timerStartedAt,
    this.timerEndsAt,
  });

  /// Maps a drift row to the UI-facing representation.
  factory PerformedSetSummary.fromRow(PerformedSet row) => PerformedSetSummary(
    id: row.id,
    position: row.position,
    status: row.status,
    plannedSetId: row.plannedSetId,
    plannedReps: row.plannedReps,
    plannedDurationSeconds: row.plannedDurationSeconds,
    plannedDistance: row.plannedDistance,
    plannedWeight: row.plannedWeight,
    actualReps: row.actualReps,
    actualDurationSeconds: row.actualDurationSeconds,
    actualDistance: row.actualDistance,
    actualWeight: row.actualWeight,
    timerStartedAt: row.timerStartedAt,
    timerEndsAt: row.timerEndsAt,
  );

  /// UUIDv4 primary key of the `performed_sets` row.
  final String id;

  /// Origin in the plan; `null` for sets added during the session.
  final String? plannedSetId;

  /// Explicit ordering within the performed exercise.
  final int position;

  final int? plannedReps;
  final int? plannedDurationSeconds;
  final double? plannedDistance;
  final double? plannedWeight;

  final int? actualReps;
  final int? actualDurationSeconds;
  final double? actualDistance;
  final double? actualWeight;

  /// Resolution of the set within the session ([PerformedSetStatus]).
  final PerformedSetStatus status;

  /// Timer bookkeeping (ADR-0003): wall-clock epoch millis of the countdown
  /// start/end, `null` until a timer was started for this set. The source of
  /// truth for the remaining time — the UI recomputes from these.
  final int? timerStartedAt;
  final int? timerEndsAt;

  /// Whether the countdown for this set is still running at [nowMillis]
  /// (persisted timestamps, recomputed on every read — ADR-0003).
  bool isTimerRunning(int nowMillis) =>
      timerEndsAt != null && timerEndsAt! > nowMillis;

  /// Milliseconds of remaining countdown at [nowMillis]; negative once the
  /// end has passed (the UI renders that as "Time's up").
  int? remainingMillis(int nowMillis) =>
      timerEndsAt == null ? null : timerEndsAt! - nowMillis;
}

/// UI-facing representation of one performed exercise: the referenced
/// immutable exercise definition, the performed order and the ordered
/// performed sets. `plannedExerciseId` is `null` for exercises added during
/// the session (no counterpart in the plan).
class PerformedExerciseSummary {
  const PerformedExerciseSummary({
    required this.performedExerciseId,
    required this.position,
    required this.exercise,
    required this.sets,
    this.plannedExerciseId,
  });

  /// Maps a repository detail (drift rows) to the UI-facing representation.
  factory PerformedExerciseSummary.fromDetail(PerformedExerciseDetail detail) =>
      PerformedExerciseSummary(
        performedExerciseId: detail.performedExercise.id,
        plannedExerciseId: detail.performedExercise.plannedExerciseId,
        position: detail.performedExercise.position,
        exercise: ExerciseSummary.fromRow(detail.exercise),
        sets: detail.sets.map(PerformedSetSummary.fromRow).toList(),
      );

  /// UUIDv4 primary key of the `performed_exercises` row.
  final String performedExerciseId;

  /// Origin in the plan; `null` when the exercise was added during the
  /// session.
  final String? plannedExerciseId;

  /// Performed order (session-owned, may differ from the plan after
  /// reordering).
  final int position;

  /// The immutable exercise definition this entry refers to (resolves even
  /// when the exercise itself was soft-deleted from the library).
  final ExerciseSummary exercise;

  /// The session's ordered performed sets for this exercise.
  final List<PerformedSetSummary> sets;

  /// The first pending set by position — the only set that can be marked
  /// done next (one-by-one ordering rule, docs/specs/workout-session.md).
  PerformedSetSummary? get firstPendingSet {
    for (final set in sets) {
      if (set.status == PerformedSetStatus.pending) return set;
    }
    return null;
  }

  /// True when every set was resolved (done or skipped).
  bool get isResolved =>
      sets.isNotEmpty &&
      sets.every((s) => s.status != PerformedSetStatus.pending);

  /// True when every set is marked done.
  bool get isDone =>
      sets.isNotEmpty && sets.every((s) => s.status == PerformedSetStatus.done);

  /// Number of done sets (for the card subtitle).
  int get doneCount =>
      sets.where((s) => s.status == PerformedSetStatus.done).length;
}

/// UI-facing representation of a session with its performed exercises
/// (ordered by performed position), each with its ordered performed sets.
class SessionDetailSummary {
  const SessionDetailSummary({required this.session, required this.exercises});

  /// Maps a repository detail (drift rows) to the UI-facing representation.
  factory SessionDetailSummary.fromRepository(SessionDetail detail) =>
      SessionDetailSummary(
        session: SessionSummary.fromRow(detail.session),
        exercises: detail.exercises
            .map(PerformedExerciseSummary.fromDetail)
            .toList(growable: false),
      );

  final SessionSummary session;

  /// The performed exercises in performed order.
  final List<PerformedExerciseSummary> exercises;

  /// Total performed sets across all exercises.
  int get totalSetCount =>
      exercises.fold(0, (count, e) => count + e.sets.length);

  /// Still-pending sets across all exercises — the workout's remaining work.
  int get pendingSetCount => exercises.fold(
    0,
    (count, e) =>
        count +
        e.sets.where((s) => s.status == PerformedSetStatus.pending).length,
  );

  /// True when nothing is pending anymore — the workout's Finish stage
  /// (TASK-0020): every set is resolved as done or skipped.
  bool get allSetsResolved => pendingSetCount == 0;

  /// Number of fully resolved exercises (done/skipped throughout) — drives
  /// the top progress indicator of the in-workout pager.
  int get resolvedExerciseCount => exercises.where((e) => e.isResolved).length;
}

/// UI-facing representation of a session's lifecycle record (ADR-0002):
/// the plan link plus the name snapshot so history stays intact even after
/// the plan is renamed or deleted.
class SessionSummary {
  const SessionSummary({
    required this.id,
    required this.planId,
    required this.planName,
    required this.status,
    required this.startedAt,
    this.finishedAt,
  });

  /// Maps a drift row to the UI-facing representation.
  factory SessionSummary.fromRow(Session row) => SessionSummary(
    id: row.id,
    planId: row.planId,
    planName: row.planNameSnapshot,
    status: row.status,
    startedAt: row.startedAt,
    finishedAt: row.finishedAt,
  );

  final String id;

  /// The source plan (kept even if the plan is later soft-deleted).
  final String planId;

  /// Display name of the plan when the session started.
  final String planName;

  final SessionStatus status;

  /// Epoch milliseconds; the total session time is elapsed wall-clock time
  /// from this timestamp (never stored separately — ADR-0002 rule 4).
  final int startedAt;
  final int? finishedAt;
}
