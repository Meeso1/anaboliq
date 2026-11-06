import '../../../data/database.dart';
import '../../../data/repositories/plans_repository.dart'
    show PlanDetail, PlannedExerciseDetail;
import '../../exercises/models/exercise_summary.dart';
import 'plan_summary.dart';

/// UI-facing representation of one planned set — the target values of a set
/// within a plan. Which fields carry meaning follows the exercise's tracking
/// kind (`repsWeight` → [reps]/[weight], `time` → [durationSeconds],
/// `distance` → [distance]).
///
/// Feature-layer DTO convention (TASK-0010): plain Dart class mapped from the
/// drift row; drift-generated types never appear in provider signatures.
class PlannedSetSummary {
  const PlannedSetSummary({
    required this.id,
    required this.position,
    this.reps,
    this.durationSeconds,
    this.distance,
    this.weight,
  });

  /// Maps a drift row to the UI-facing representation.
  factory PlannedSetSummary.fromRow(PlannedSet row) => PlannedSetSummary(
        id: row.id,
        position: row.position,
        reps: row.reps,
        durationSeconds: row.durationSeconds,
        distance: row.distance,
        weight: row.weight,
      );

  /// UUIDv4 primary key of the `planned_sets` row.
  final String id;

  /// Explicit ordering within the planned exercise (ADR-0002 rule 1).
  final int position;

  final int? reps;
  final int? durationSeconds;
  final double? distance;
  final double? weight;
}

/// UI-facing representation of a planned exercise: the referenced immutable
/// exercise definition plus the plan's ordering and the ordered planned sets.
///
/// Feature-layer DTO convention (TASK-0010); see [PlanSummary].
class PlannedExerciseSummary {
  const PlannedExerciseSummary({
    required this.plannedExerciseId,
    required this.position,
    required this.exercise,
    required this.sets,
  });

  /// Maps a repository detail (drift rows) to the UI-facing representation.
  factory PlannedExerciseSummary.fromDetail(PlannedExerciseDetail detail) =>
      PlannedExerciseSummary(
        plannedExerciseId: detail.plannedExercise.id,
        position: detail.plannedExercise.position,
        exercise: ExerciseSummary.fromRow(detail.exercise),
        sets: detail.sets.map(PlannedSetSummary.fromRow).toList(),
      );

  /// UUIDv4 primary key of the `planned_exercises` row; sessions reference
  /// planned exercises by this id (save-back mapping, ADR-0002).
  final String plannedExerciseId;

  /// Explicit ordering within the plan (ADR-0002 rule 1).
  final int position;

  /// The immutable exercise definition this entry refers to. Resolves even
  /// when the exercise was soft-deleted from the library.
  final ExerciseSummary exercise;

  /// The plan's ordered planned sets for this exercise.
  final List<PlannedSetSummary> sets;
}

/// UI-facing representation of a plan with its ordered planned exercises
/// (each with its ordered planned sets).
///
/// Feature-layer DTO convention (TASK-0010); see [PlanSummary].
class PlanDetailSummary {
  const PlanDetailSummary({required this.plan, required this.exercises});

  /// Maps a repository detail (drift rows) to the UI-facing representation.
  factory PlanDetailSummary.fromRepository(PlanDetail detail) =>
      PlanDetailSummary(
        plan: PlanSummary.fromRow(detail.plan),
        exercises: detail.exercises
            .map(PlannedExerciseSummary.fromDetail)
            .toList(growable: false),
      );

  final PlanSummary plan;

  /// The plan's exercises, ordered by position.
  final List<PlannedExerciseSummary> exercises;
}
