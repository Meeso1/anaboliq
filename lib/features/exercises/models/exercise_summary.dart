import '../../../data/database.dart';
import '../../../data/tables/exercises.dart';

/// UI-facing representation of an immutable exercise definition.
///
/// This mirrors the drift row type ([Exercise]) but lives in a normal
/// (non-part) library: the drift-generated `Exercise` data class is declared
/// inside `data/database.g.dart`, a `part` file, which `riverpod_generator`
/// cannot emit imports for (`InvalidTypeException`). Provider/widget
/// signatures therefore use this class, and the feature layer maps drift rows
/// with [fromRow]. See `docs/tasks/TASK-0005-exercise-library.md`.
class ExerciseSummary {
  const ExerciseSummary({
    required this.id,
    required this.name,
    required this.trackingKind,
    this.description,
    this.muscleArea,
    this.color,
  });

  /// Maps a drift row to the UI-facing representation.
  factory ExerciseSummary.fromRow(Exercise row) => ExerciseSummary(
        id: row.id,
        name: row.name,
        description: row.description,
        trackingKind: row.trackingKind,
        muscleArea: row.muscleArea,
        color: row.color,
      );

  /// UUIDv4 primary key; plans and sessions reference exercises by this id.
  final String id;

  /// Required, non-empty name (validated at creation time).
  final String name;

  final String? description;

  /// How the sets of this exercise are tracked (reps + weight / time /
  /// distance).
  final TrackingKind trackingKind;

  /// Optional trained muscle/area free-text metadata.
  final String? muscleArea;

  /// Optional color metadata as an ARGB int; `null` means "no color".
  final int? color;
}
