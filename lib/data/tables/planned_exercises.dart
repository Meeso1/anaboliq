import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'exercises.dart';
import 'plans.dart';

/// A single entry within a plan: a reference to an immutable [Exercises] row
/// plus the plan-own ordering position (domain-glossary.md).
///
/// Deleting a planned exercise is a soft delete; its [planned_sets] rows stay
/// in the database but are hidden together with their parent.
@DataClassName('PlannedExercise')
@TableIndex(name: 'idx_planned_exercises_plan', columns: {#planId})
class PlannedExercises extends Table {
  @override
  Set<Column> get primaryKey => {id};

  /// UUIDv4 primary key (ADR-0002 rule 1).
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  /// The owning plan. Cascade is only relevant for a physical purge, which
  /// the app avoids in favor of soft deletes.
  TextColumn get planId =>
      text().references(Plans, #id, onDelete: KeyAction.cascade)();

  /// Reference to the immutable exercise definition.
  TextColumn get exerciseId => text().references(Exercises, #id)();

  /// Explicit ordering within the plan; rewritten on reorder (ADR-0002).
  IntColumn get position => integer()();

  /// Soft delete marker; epoch milliseconds since Unix epoch.
  IntColumn get deletedAt => integer().nullable()();
}
