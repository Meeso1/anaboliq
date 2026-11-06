import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'plans.dart';

/// Lifecycle state of a workout session (domain-glossary.md).
enum SessionStatus {
  /// In progress; the record is persisted continuously and survives restarts.
  running,

  /// Finished normally; performed values were saved back to the plan.
  completed,

  /// Finished early without completing; not-done work is recorded as skipped
  /// and the plan is not updated.
  ended,
}

/// One instance of executing a plan (or a modified subset of it).
///
/// A session keeps a link to its source plan plus a name snapshot
/// ([Sessions.planNameSnapshot]) so history stays intact even after the plan
/// is renamed, edited, or soft-deleted. The actual snapshot content lives in
/// [performed_exercises]/[performed_sets] (ADR-0002 rule 2).
@DataClassName('Session')
@TableIndex(name: 'idx_sessions_plan', columns: {#planId})
class Sessions extends Table {
  @override
  Set<Column> get primaryKey => {id};

  /// UUIDv4 primary key (ADR-0002 rule 1).
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  /// Link to the source plan. Deliberately **no cascade**: sessions must
  /// survive even a physical purge of the plan they were started from
  /// (ADR-0002: "link is kept even if the plan is later soft deleted").
  TextColumn get planId => text().references(Plans, #id)();

  /// Display name of the plan when the session started.
  TextColumn get planNameSnapshot => text()();
  IntColumn get status => intEnum<SessionStatus>()();

  /// Epoch milliseconds since Unix epoch.
  IntColumn get startedAt => integer()();

  /// Epoch milliseconds since Unix epoch; `null` while running.
  IntColumn get finishedAt => integer().nullable()();

  /// Soft delete marker; epoch milliseconds since Unix epoch.
  IntColumn get deletedAt => integer().nullable()();
}
