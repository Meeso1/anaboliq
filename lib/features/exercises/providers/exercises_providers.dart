import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../data/providers.dart';
import '../../../data/repositories/exercises_repository.dart';
import '../../../data/tables/exercises.dart';
import '../models/exercise_summary.dart';

part 'exercises_providers.g.dart';

/// Reactive list of non-deleted exercises (the library), ordered by name.
///
/// Backed by the repository's drift `watch()` stream (ADR-0001); consumed by
/// the exercise picker and the library list. Soft-deleted exercises are
/// filtered out by the repository (domain-glossary.md soft-delete default) —
/// plans and sessions keep referencing them by id.
///
/// Returns [ExerciseSummary] (not the drift row type) because
/// `riverpod_generator` cannot emit code for types declared in drift's
/// generated `part` file; see `docs/tasks/TASK-0005-exercise-library.md`.
@riverpod
Stream<List<ExerciseSummary>> activeExercises(Ref ref) {
  return ref
      .watch(exercisesRepositoryProvider)
      .watchExercises()
      .map((rows) => rows.map(ExerciseSummary.fromRow).toList());
}

/// Intent-forwarding layer for exercise-library mutations (ADR-0004 layering
/// rule): widgets are dumb and call this controller; the controller calls the
/// repository, which is the only place that touches the DB.
///
/// Exercises are immutable — there is intentionally no "edit" action here.
/// Any change is copy-based: the user creates a new exercise definition
/// (domain-glossary.md, ADR-0002).
@riverpod
ExerciseLibraryController exerciseLibraryController(Ref ref) {
  return ExerciseLibraryController(ref.watch(exercisesRepositoryProvider));
}

/// Exercise-library mutations available to the UI.
class ExerciseLibraryController {
  ExerciseLibraryController(this._repository);

  final ExercisesRepository _repository;

  /// Creates a new immutable custom exercise definition and returns its
  /// [ExerciseSummary].
  ///
  /// Throws [ArgumentError] when [name] is empty (the create form validates
  /// this first; the repository enforces it as the last line of defense).
  /// The tracking kind is required; [description], [muscleArea] and [color]
  /// (an ARGB int) are optional metadata.
  Future<ExerciseSummary> createCustomExercise({
    required String name,
    required TrackingKind trackingKind,
    String? description,
    String? muscleArea,
    int? color,
  }) async {
    final exercise = await _repository.createExercise(
      name: name,
      trackingKind: trackingKind,
      description: description,
      muscleArea: muscleArea,
      color: color,
    );
    return ExerciseSummary.fromRow(exercise);
  }

  /// Soft-deletes the exercise from the library: it disappears from pickers
  /// and library lists, but the row stays in the database and plans and
  /// sessions that reference it keep resolving it (domain-glossary.md).
  Future<void> softDelete(String exerciseId) {
    return _repository.softDeleteExercise(exerciseId);
  }
}
