import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database.dart';
import '../tables/performed_sets.dart';
import '../tables/sessions.dart';

/// A performed exercise within a session, together with the referenced
/// (immutable) exercise definition and its ordered performed sets.
class PerformedExerciseDetail {
  const PerformedExerciseDetail({
    required this.performedExercise,
    required this.exercise,
    required this.sets,
  });

  final PerformedExercise performedExercise;
  final Exercise exercise;
  final List<PerformedSet> sets;
}

/// A session with its performed exercises (ordered by performed position),
/// each with its ordered performed sets.
class SessionDetail {
  const SessionDetail({required this.session, required this.exercises});

  final Session session;
  final List<PerformedExerciseDetail> exercises;
}

/// Repository for workout sessions: snapshot creation at session start,
/// in-progress mutations (state is persisted continuously), and the
/// lifecycle transitions complete/end.
///
/// All database access for sessions lives here (ADR-0004 layering rule);
/// the session UI flow itself is owned by TASK-0002, including when to call
/// [completeSession]'s save-back.
class SessionsRepository {
  /// Creates the repository. [_now] is injectable so tests can produce
  /// deterministic, distinct timestamps.
  SessionsRepository(this._db, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;
  static const _uuid = Uuid();

  /// Live list of all non-deleted sessions in every status, newest first —
  /// drives the history list (docs/specs/session-history.md).
  Stream<List<Session>> watchSessions() {
    return (_db.select(_db.sessions)
          ..where((s) => s.deletedAt.isNull())
          ..orderBy([(s) => OrderingTerm.desc(s.startedAt)]))
        .watch();
  }

  /// The most recent running session, if any — used to re-offer a workout in
  /// progress after an app restart (ADR-0005 re-entry point).
  Future<Session?> getRunningSession() async {
    final rows = await (_db.select(_db.sessions)
          ..where(
            (s) =>
                s.status.equalsValue(SessionStatus.running) &
                s.deletedAt.isNull(),
          )
          ..orderBy([(s) => OrderingTerm.desc(s.startedAt)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first;
  }

  /// A single session by id, including soft-deleted ones.
  Future<Session?> getSession(String id) {
    return (_db.select(_db.sessions)..where((s) => s.id.equals(id)))
        .getSingleOrNull();
  }

  /// Live detail of one session (session + ordered performed exercises +
  /// ordered performed sets). Emits `null` if the session does not exist or
  /// is soft-deleted.
  ///
  /// The joined query reads `sessions`, `performed_exercises`, `exercises`
  /// and `performed_sets`, so the stream re-emits on edits to any of them.
  Stream<SessionDetail?> watchSessionDetail(String sessionId) {
    return _sessionDetailRows(sessionId).watch().asyncMap((rows) async {
      if (rows.isEmpty) return null;
      return _sessionDetailFromRows(rows);
    });
  }

  /// One-shot variant of [watchSessionDetail].
  Future<SessionDetail?> getSessionDetail(String sessionId) async {
    final rows = await _sessionDetailRows(sessionId).get();
    if (rows.isEmpty) return null;
    return _sessionDetailFromRows(rows);
  }

  /// Starts a session from a plan: copies the plan link, the plan name and
  /// all of the plan's non-deleted planned exercises/sets into the
  /// session-owned `performed_*` tables (ADR-0002 rule 2). The session is
  /// self-contained — later plan edits or deletion never affect it.
  ///
  /// Copied performed sets start with status `pending`: neither done nor
  /// skipped yet (see [PerformedSetStatus]).
  Future<Session> startSession({required String planId}) {
    return _db.transaction(() async {
      final plan = await (_db.select(_db.plans)
            ..where((p) => p.id.equals(planId) & p.deletedAt.isNull()))
          .getSingleOrNull();
      if (plan == null) {
        throw StateError(
          'Cannot start session: plan $planId does not exist or is deleted.',
        );
      }

      final sessionId = _uuid.v4();
      final startedAt = _now().millisecondsSinceEpoch;
      await _db.into(_db.sessions).insert(
            SessionsCompanion(
              id: Value(sessionId),
              planId: Value(planId),
              planNameSnapshot: Value(plan.name),
              status: const Value(SessionStatus.running),
              startedAt: Value(startedAt),
            ),
          );

      final plannedExercises = await (_db.select(_db.plannedExercises)
            ..where((pe) => pe.planId.equals(planId) & pe.deletedAt.isNull())
            ..orderBy([(pe) => OrderingTerm.asc(pe.position)]))
          .get();

      // Fetch all planned sets of the snapshot in one query and group them by
      // their planned exercise, preserving the per-exercise order.
      final plannedExerciseIds = plannedExercises.map((pe) => pe.id).toList();
      final plannedSetsByExercise = <String, List<PlannedSet>>{};
      if (plannedExerciseIds.isNotEmpty) {
        final plannedSets = await (_db.select(_db.plannedSets)
              ..where((s) => s.plannedExerciseId.isIn(plannedExerciseIds))
              ..orderBy([(s) => OrderingTerm.asc(s.position)]))
            .get();
        for (final set in plannedSets) {
          (plannedSetsByExercise[set.plannedExerciseId] ??= []).add(set);
        }
      }

      await _db.batch((batch) {
        for (final pe in plannedExercises) {
          final performedExerciseId = _uuid.v4();
          batch.insert(
            _db.performedExercises,
            PerformedExercisesCompanion(
              id: Value(performedExerciseId),
              sessionId: Value(sessionId),
              plannedExerciseId: Value(pe.id),
              exerciseId: Value(pe.exerciseId),
              position: Value(pe.position),
            ),
          );
          for (final plannedSet
              in plannedSetsByExercise[pe.id] ?? const <PlannedSet>[]) {
            batch.insert(
              _db.performedSets,
              PerformedSetsCompanion(
                id: Value(_uuid.v4()),
                performedExerciseId: Value(performedExerciseId),
                plannedSetId: Value(plannedSet.id),
                position: Value(plannedSet.position),
                plannedReps: Value(plannedSet.reps),
                plannedDurationSeconds: Value(plannedSet.durationSeconds),
                plannedDistance: Value(plannedSet.distance),
                plannedWeight: Value(plannedSet.weight),
                status: const Value(PerformedSetStatus.pending),
              ),
            );
          }
        }
      });

      return Session(
        id: sessionId,
        planId: planId,
        planNameSnapshot: plan.name,
        status: SessionStatus.running,
        startedAt: startedAt,
        finishedAt: null,
        deletedAt: null,
      );
    });
  }

  /// Completes a running session: writes the performed values back to the
  /// source plan (see [_saveBackToPlan]) and marks the session `completed`
  /// with `finished_at` set. Total session time is computed from
  /// `started_at`/`finished_at`, never stored separately (ADR-0002 rule 4).
  ///
  /// The UI flow decides when to call this (TASK-0002); sets the user never
  /// resolved stay `pending` — the completing UI is expected to resolve them.
  Future<void> completeSession(String sessionId) {
    return _db.transaction(() async {
      final session = await _requireRunning(sessionId, 'completed');
      await _saveBackToPlan(session);
      await (_db.update(_db.sessions)..where((s) => s.id.equals(sessionId)))
          .write(
        SessionsCompanion(
          status: const Value(SessionStatus.completed),
          finishedAt: Value(_now().millisecondsSinceEpoch),
        ),
      );
    });
  }

  /// Ends a running session without completing: marks all still-`pending`
  /// sets as `skipped` ("all not-done exercises/sets are marked as skipped",
  /// docs/specs/workout-session.md), sets `finished_at`, and does **not**
  /// update the plan.
  Future<void> endSession(String sessionId) {
    return _db.transaction(() async {
      await _requireRunning(sessionId, 'ended');
      await (_db.update(_db.performedSets)
            ..where((s) => s.status.equalsValue(PerformedSetStatus.pending)))
          .write(const PerformedSetsCompanion(
        status: Value(PerformedSetStatus.skipped),
      ));
      await (_db.update(_db.sessions)..where((s) => s.id.equals(sessionId)))
          .write(
        SessionsCompanion(
          status: const Value(SessionStatus.ended),
          finishedAt: Value(_now().millisecondsSinceEpoch),
        ),
      );
    });
  }

  /// Soft-deletes a session (glossary default). Rows remain in the database.
  Future<void> softDeleteSession(String sessionId) {
    return (_db.update(_db.sessions)
          ..where((s) => s.id.equals(sessionId) & s.deletedAt.isNull()))
        .write(
          SessionsCompanion(
            deletedAt: Value(_now().millisecondsSinceEpoch),
          ),
        );
  }

  /// Updates one performed set's logged (actual) values and/or its status.
  /// `null` parameters leave the corresponding column unchanged.
  Future<void> updatePerformedSet(
    String setId, {
    int? actualReps,
    int? actualDurationSeconds,
    double? actualDistance,
    double? actualWeight,
    PerformedSetStatus? status,
  }) {
    return (_db.update(_db.performedSets)..where((s) => s.id.equals(setId)))
        .write(PerformedSetsCompanion(
      actualReps:
          actualReps == null ? const Value.absent() : Value(actualReps),
      actualDurationSeconds: actualDurationSeconds == null
          ? const Value.absent()
          : Value(actualDurationSeconds),
      actualDistance: actualDistance == null
          ? const Value.absent()
          : Value(actualDistance),
      actualWeight: actualWeight == null
          ? const Value.absent()
          : Value(actualWeight),
      status: status == null ? const Value.absent() : Value(status),
    ));
  }

  /// Adds a set to a performed exercise during the session. The set has no
  /// origin in the plan ([PerformedSets.plannedSetId] stays `null`); the
  /// values the user enters are stored as the set's target (`planned_*`
  /// columns) and start `pending` like any other set.
  Future<PerformedSet> addPerformedSet(
    String performedExerciseId, {
    int? reps,
    int? durationSeconds,
    double? distance,
    double? weight,
  }) async {
    final position = await _maxPerformedSetPosition(performedExerciseId) + 1;
    final id = _uuid.v4();
    await _db.into(_db.performedSets).insert(
          PerformedSetsCompanion(
            id: Value(id),
            performedExerciseId: Value(performedExerciseId),
            plannedSetId: const Value.absent(),
            position: Value(position),
            plannedReps: Value(reps),
            plannedDurationSeconds: Value(durationSeconds),
            plannedDistance: Value(distance),
            plannedWeight: Value(weight),
            status: const Value(PerformedSetStatus.pending),
          ),
        );
    return PerformedSet(
      id: id,
      performedExerciseId: performedExerciseId,
      plannedSetId: null,
      position: position,
      plannedReps: reps,
      plannedDurationSeconds: durationSeconds,
      plannedDistance: distance,
      plannedWeight: weight,
      actualReps: null,
      actualDurationSeconds: null,
      actualDistance: null,
      actualWeight: null,
      status: PerformedSetStatus.pending,
    );
  }

  /// Removes an exercise from the session (a pre-start adjustment or a
  /// during-session change). Performed exercises are session-owned scratch
  /// data, so this is a physical delete; the soft-delete convention applies
  /// to user-facing records only (domain-glossary.md). The performed sets
  /// cascade away with their parent.
  Future<void> removePerformedExercise(String performedExerciseId) {
    return (_db.delete(_db.performedExercises)
          ..where((pe) => pe.id.equals(performedExerciseId)))
        .go();
  }

  /// Reorders a session's exercises: [orderedIds] is rewritten to performed
  /// positions `0..n`.
  Future<void> reorderPerformedExercises(
    String sessionId,
    List<String> orderedIds,
  ) {
    return _db.batch((batch) {
      for (final (index, performedExerciseId) in orderedIds.indexed) {
        batch.update(
          _db.performedExercises,
          PerformedExercisesCompanion(position: Value(index)),
          where: (pe) =>
              pe.id.equals(performedExerciseId) &
              pe.sessionId.equals(sessionId),
        );
      }
    });
  }

  // -- internals ------------------------------------------------------------

  /// Guards that [sessionId] exists and is still `running`.
  Future<Session> _requireRunning(String sessionId, String transition) async {
    final session = await (_db.select(_db.sessions)
          ..where((s) => s.id.equals(sessionId)))
        .getSingleOrNull();
    if (session == null) {
      throw StateError('Session $sessionId does not exist.');
    }
    if (session.status != SessionStatus.running) {
      throw StateError(
        'Session $sessionId is ${session.status.name}; only running sessions '
        'can be $transition.',
      );
    }
    return session;
  }

  /// Save-back on completion (docs/specs/workout-session.md): for every
  /// performed exercise that maps to a still-existing, non-deleted planned
  /// exercise and has at least one done set —
  /// - done sets are written over the planned values of their mapped planned
  ///   set ([PerformedSets.plannedSetId]),
  /// - sets added during the session (no mapping) are appended to the plan's
  ///   exercise with their performed values,
  /// - skipped/pending sets leave the plan unchanged,
  /// - and the plan's exercise order is never modified.
  Future<void> _saveBackToPlan(Session session) async {
    final performedExercises = await (_db.select(_db.performedExercises)
          ..where((pe) => pe.sessionId.equals(session.id))
          ..orderBy([(pe) => OrderingTerm.asc(pe.position)]))
        .get();

    for (final pe in performedExercises) {
      final plannedExerciseId = pe.plannedExerciseId;
      if (plannedExerciseId == null) continue; // added during the session
      final plannedExercise = await (_db.select(_db.plannedExercises)
            ..where((t) => t.id.equals(plannedExerciseId)))
          .getSingleOrNull();
      if (plannedExercise == null || plannedExercise.deletedAt != null) {
        continue; // plan entry is gone or soft-deleted
      }

      final performedSets = await (_db.select(_db.performedSets)
            ..where((s) => s.performedExerciseId.equals(pe.id))
            ..orderBy([(s) => OrderingTerm.asc(s.position)]))
          .get();
      if (!performedSets
          .any((s) => s.status == PerformedSetStatus.done)) {
        continue; // exercise was not done — plan stays unchanged
      }

      var appendPosition =
          await _maxPlannedSetPosition(plannedExerciseId) + 1;
      for (final set in performedSets) {
        if (set.status != PerformedSetStatus.done) continue;
        // Performed value = what the user logged, falling back to the set's
        // target when nothing was logged (added sets store the entered
        // values as their target). For mapped sets, falling back writes the
        // planned value over itself — i.e. "leave unchanged".
        final reps = set.actualReps ?? set.plannedReps;
        final durationSeconds =
            set.actualDurationSeconds ?? set.plannedDurationSeconds;
        final distance = set.actualDistance ?? set.plannedDistance;
        final weight = set.actualWeight ?? set.plannedWeight;
        final mappedPlannedSetId = set.plannedSetId;
        if (mappedPlannedSetId != null) {
          // Performed values are written over the planned values.
          await (_db.update(_db.plannedSets)
                ..where((t) => t.id.equals(mappedPlannedSetId)))
              .write(PlannedSetsCompanion(
            reps: Value(reps),
            durationSeconds: Value(durationSeconds),
            distance: Value(distance),
            weight: Value(weight),
          ));
        } else {
          // Set added during the session — persist it to the plan's exercise.
          await _db.into(_db.plannedSets).insert(
                PlannedSetsCompanion(
                  id: Value(_uuid.v4()),
                  plannedExerciseId: Value(plannedExerciseId),
                  position: Value(appendPosition++),
                  reps: Value(reps),
                  durationSeconds: Value(durationSeconds),
                  distance: Value(distance),
                  weight: Value(weight),
                ),
              );
        }
      }
    }
  }

  Future<int> _maxPerformedSetPosition(String performedExerciseId) async {
    final maxColumn = _db.performedSets.position.max();
    final query = _db.selectOnly(_db.performedSets)
      ..addColumns([maxColumn])
      ..where(
        _db.performedSets.performedExerciseId.equals(performedExerciseId),
      );
    return (await query.getSingle()).read(maxColumn) ?? -1;
  }

  /// Highest position of the planned sets of [plannedExerciseId], or -1 when
  /// none exist — used by save-back to append session-added sets to the plan.
  Future<int> _maxPlannedSetPosition(String plannedExerciseId) async {
    final maxColumn = _db.plannedSets.position.max();
    final query = _db.selectOnly(_db.plannedSets)
      ..addColumns([maxColumn])
      ..where(_db.plannedSets.plannedExerciseId.equals(plannedExerciseId));
    return (await query.getSingle()).read(maxColumn) ?? -1;
  }

  JoinedSelectStatement _sessionDetailRows(String sessionId) {
    // All joins are left-outer so an empty session still yields one row (the
    // session itself) and empty sessions can be told apart from missing ones.
    return _db.select(_db.sessions).join([
      leftOuterJoin(
        _db.performedExercises,
        _db.performedExercises.sessionId.equalsExp(_db.sessions.id),
      ),
      leftOuterJoin(
        _db.exercises,
        _db.exercises.id.equalsExp(_db.performedExercises.exerciseId),
      ),
      leftOuterJoin(
        _db.performedSets,
        _db.performedSets.performedExerciseId
            .equalsExp(_db.performedExercises.id),
      ),
    ])
      ..where(
        _db.sessions.id.equals(sessionId) & _db.sessions.deletedAt.isNull(),
      )
      ..orderBy([
        OrderingTerm.asc(_db.performedExercises.position),
        OrderingTerm.asc(_db.performedSets.position),
      ]);
  }

  SessionDetail _sessionDetailFromRows(List<TypedResult> rows) {
    final session = rows.first.readTable(_db.sessions);
    final exerciseDetails = <PerformedExerciseDetail>[];
    PerformedExerciseDetail? current;

    for (final row in rows) {
      final pe = row.readTableOrNull(_db.performedExercises);
      if (pe == null) continue; // empty session (the unmatched left-join row)

      if (current == null || current.performedExercise.id != pe.id) {
        // The FK guarantees the exercise row exists; resolve it even when the
        // exercise itself was soft-deleted (sessions keep referencing it).
        final exercise = row.readTableOrNull(_db.exercises);
        if (exercise == null) continue; // defensive: corrupt reference
        current = PerformedExerciseDetail(
          performedExercise: pe,
          exercise: exercise,
          sets: [],
        );
        exerciseDetails.add(current);
      }
      final set = row.readTableOrNull(_db.performedSets);
      if (set != null) current.sets.add(set);
    }

    return SessionDetail(session: session, exercises: exerciseDetails);
  }
}
