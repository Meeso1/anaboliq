import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'exercises.dart';
import 'planned_exercises.dart';
import 'sessions.dart';

/// An entry as actually executed within a session: a reference to the
/// immutable [Exercises] definition plus the performed position, which may
/// differ from the plan's order after session reordering (ADR-0002).
@DataClassName('PerformedExercise')
@TableIndex(
  name: 'idx_performed_exercises_session',
  columns: {#sessionId},
)
class PerformedExercises extends Table {
  @override
  Set<Column> get primaryKey => {id};

  /// UUIDv4 primary key (ADR-0002 rule 1).
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  /// The owning session.
  TextColumn get sessionId =>
      text().references(Sessions, #id, onDelete: KeyAction.cascade)();

  /// Origin in the plan, used for save-back when the session completes.
  /// `null` for exercises that were added during the session and have no
  /// counterpart in the plan (ADR-0002).
  TextColumn get plannedExerciseId =>
      text().nullable().references(PlannedExercises, #id)();

  /// Immutable reference to the exercise definition — no name copy needed
  /// because exercises are never edited in place (ADR-0002).
  TextColumn get exerciseId => text().references(Exercises, #id)();

  /// Performed order, including reordering done during the session.
  IntColumn get position => integer()();
}
