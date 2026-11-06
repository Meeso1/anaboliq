import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:uuid/uuid.dart';
import 'package:path_provider/path_provider.dart';

import 'tables/exercises.dart';
import 'tables/performed_exercises.dart';
import 'tables/performed_sets.dart';
import 'tables/planned_exercises.dart';
import 'tables/planned_sets.dart';
import 'tables/plans.dart';
import 'tables/sessions.dart';

part 'database.g.dart';

/// The local-first SQLite database (ADR-0001/ADR-0002).
///
/// The production connection opens `anaboliq.sqlite` in the app documents
/// directory through [NativeDatabase.createInBackground], so continuous
/// writes of a running session never block the UI thread.
///
/// All access to this database goes through the repositories in
/// `lib/data/repositories/` (ADR-0004 layering rule).
@DriftDatabase(tables: [
  Exercises,
  Plans,
  PlannedExercises,
  PlannedSets,
  Sessions,
  PerformedExercises,
  PerformedSets,
])
class AppDatabase extends _$AppDatabase {
  /// Opens the production database (background isolate, documents directory).
  AppDatabase() : super(_openConnection());

  /// Constructor for tests and dependency injection; pass e.g.
  /// `NativeDatabase.memory()` from `package:drift/native.dart`, which works
  /// on the Linux host in `flutter test` without a device.
  AppDatabase.test(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          // v2 (TASK-0002 / ADR-0003): nullable timer bookkeeping columns on
          // `performed_sets` (timer_started_at / timer_ends_at, epoch
          // millis). Purely additive — ALTER TABLE, no data migration.
          if (from < 2) {
            await m.addColumn(performedSets, performedSets.timerStartedAt);
            await m.addColumn(performedSets, performedSets.timerEndsAt);
          }
        },
        beforeOpen: (details) async {
          // Enforce the declared foreign keys (cascades, history-protecting
          // references) instead of relying on SQLite's default `OFF`.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  static LazyDatabase _openConnection() {
    return LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(
        '${dir.path}${Platform.pathSeparator}anaboliq.sqlite',
      );
      return NativeDatabase.createInBackground(file);
    });
  }
}
