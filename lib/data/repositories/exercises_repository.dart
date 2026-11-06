import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database.dart';
import '../tables/exercises.dart';

/// Repository for the exercise library (immutable exercise definitions).
///
/// Exercises are never edited in place (changes are copy-based), so this
/// repository only creates, reads and soft-deletes them. All database access
/// for exercises lives here — widgets and providers never touch the DB
/// (ADR-0004 layering rule).
class ExercisesRepository {
  ExercisesRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  /// Live list of non-deleted exercises, ordered by name — for pickers and
  /// library lists.
  Stream<List<Exercise>> watchExercises() {
    return (_db.select(_db.exercises)
          ..where((e) => e.deletedAt.isNull())
          ..orderBy([(e) => OrderingTerm.asc(e.name)]))
        .watch();
  }

  /// A single exercise by id, including soft-deleted ones: plans and sessions
  /// keep referencing deleted exercises, so lookups by id must still resolve.
  Future<Exercise?> getExercise(String id) {
    return (_db.select(_db.exercises)..where((e) => e.id.equals(id)))
        .getSingleOrNull();
  }

  /// Creates a new (immutable) exercise definition.
  ///
  /// Throws [ArgumentError] if [name] is empty or only whitespace — an
  /// exercise name is required (domain-glossary.md). There is intentionally
  /// no update method: exercises are immutable, any change is copy-based
  /// (create a new exercise) per domain-glossary.md and ADR-0002.
  Future<Exercise> createExercise({
    required String name,
    required TrackingKind trackingKind,
    String? description,
    String? muscleArea,
    int? color,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must be non-empty');
    }
    name = trimmed;
    final id = _uuid.v4();
    await _db.into(_db.exercises).insert(
          ExercisesCompanion(
            id: Value(id),
            name: Value(trimmed),
            description: Value(description),
            trackingKind: Value(trackingKind),
            muscleArea: Value(muscleArea),
            color: Value(color),
          ),
        );
    return Exercise(
      id: id,
      name: trimmed,
      description: description,
      trackingKind: trackingKind,
      muscleArea: muscleArea,
      color: color,
      deletedAt: null,
    );
  }

  /// Soft delete (domain-glossary.md default): marks [Exercises.deletedAt] so
  /// the exercise disappears from pickers/lists while the row stays in the
  /// database and keeps resolving for plans and sessions.
  Future<void> softDeleteExercise(String id) {
    return (_db.update(_db.exercises)
          ..where((e) => e.id.equals(id) & e.deletedAt.isNull()))
        .write(
          ExercisesCompanion(
            deletedAt: Value(DateTime.now().millisecondsSinceEpoch),
          ),
        );
  }
}
