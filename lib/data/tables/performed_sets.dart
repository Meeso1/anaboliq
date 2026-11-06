import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'performed_exercises.dart';
import 'planned_sets.dart';

/// Status of a set as performed within a session.
///
/// [pending] is a TASK-0004 decision: sets are copied from the plan when the
/// session starts and are neither done nor skipped yet. It is modeled as a
/// third enum value instead of a nullable status so the column stays
/// non-nullable and queries/UI never deal with a null status. When a session
/// is ended early, all still-pending sets are marked [skipped]
/// (docs/specs/workout-session.md).
enum PerformedSetStatus { pending, done, skipped }

/// A set as performed within a session — a self-contained copy of the planned
/// set it came from, plus the actual values the user logged (ADR-0002).
///
/// Planned and actual values are kept side by side so the plan can be updated
/// on completion ("performed values are written over the planned values")
/// while the session itself still shows what was originally planned.
@DataClassName('PerformedSet')
@TableIndex(
  name: 'idx_performed_sets_performed_exercise',
  columns: {#performedExerciseId},
)
class PerformedSets extends Table {
  @override
  Set<Column> get primaryKey => {id};

  /// UUIDv4 primary key (ADR-0002 rule 1).
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  /// The owning performed exercise.
  TextColumn get performedExerciseId =>
      text().references(PerformedExercises, #id, onDelete: KeyAction.cascade)();

  /// TASK-0004 addition to ADR-0002's column list: origin link to the planned
  /// set this row was copied from at session start, so completing the session
  /// can write performed values onto exactly that planned set.
  /// `null` for sets added during the session. `setNull` keeps history intact
  /// if a planned set is ever physically removed.
  TextColumn get plannedSetId =>
      text().nullable().references(PlannedSets, #id, onDelete: KeyAction.setNull)();

  /// Explicit ordering within the performed exercise.
  IntColumn get position => integer()();

  // Planned values, copied from the planned set at snapshot time.
  IntColumn get plannedReps => integer().nullable()();
  IntColumn get plannedDurationSeconds => integer().nullable()();
  RealColumn get plannedDistance => real().nullable()();
  RealColumn get plannedWeight => real().nullable()();

  // Actual values logged by the user during the session.
  IntColumn get actualReps => integer().nullable()();
  IntColumn get actualDurationSeconds => integer().nullable()();
  RealColumn get actualDistance => real().nullable()();
  RealColumn get actualWeight => real().nullable()();

  /// `pending` until the user marks the set done or skips it
  /// ([PerformedSetStatus]).
  IntColumn get status => intEnum<PerformedSetStatus>()();

  // Timer bookkeeping for time-based exercises (TASK-0002 / ADR-0003).
  // Both are wall-clock epoch milliseconds; both stay `null` until the user
  // starts a countdown for this set. They are the **source of truth** for the
  // remaining time — the UI always recomputes from them (correct state after
  // app restarts), and the native foreground-service end signal is only an
  // alert, never authoritative (ADR-0003).
  IntColumn get timerStartedAt => integer().nullable()();
  IntColumn get timerEndsAt => integer().nullable()();
}
