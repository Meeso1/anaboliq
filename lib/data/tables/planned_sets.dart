import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'planned_exercises.dart';

/// A planned set of a planned exercise — a first-class row (not a JSON blob)
/// because the session flow needs per-set state (ADR-0002).
///
/// Which value columns are used follows the exercise's [TrackingKind]:
/// `repsWeight` → [reps]/[weight], `time` → [durationSeconds],
/// `distance` → [distance].
///
/// Planned sets have no `deleted_at` column: removing a set removes the row
/// physically; the soft-delete convention applies to the parent planned
/// exercise, which hides its sets (ADR-0002 rule 3 / domain-glossary.md).
@DataClassName('PlannedSet')
@TableIndex(
  name: 'idx_planned_sets_planned_exercise',
  columns: {#plannedExerciseId},
)
class PlannedSets extends Table {
  @override
  Set<Column> get primaryKey => {id};

  /// UUIDv4 primary key (ADR-0002 rule 1).
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  /// The owning planned exercise.
  TextColumn get plannedExerciseId =>
      text().references(PlannedExercises, #id, onDelete: KeyAction.cascade)();

  /// Explicit ordering within the planned exercise; rewritten on reorder
  /// (ADR-0002 rule 1).
  IntColumn get position => integer()();

  // Planned target values. Nullable so every tracking kind can share one row
  // shape; unused columns stay null.
  IntColumn get reps => integer().nullable()();
  IntColumn get durationSeconds => integer().nullable()();
  RealColumn get distance => real().nullable()();
  RealColumn get weight => real().nullable()();
}
