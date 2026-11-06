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

/// The last performed values of an exercise (TASK-0016), resolved by
/// [SessionsRepository.getLatestPerformedValues]: each value is the chosen
/// done performed set's **actual** value, falling back to that set's
/// **planned** value where nothing was logged (the same fallback the
/// save-back on completion applies).
///
/// Plain data class (not a drift row type) so it can cross into the feature
/// layer without exposing drift part-file types (TASK-0010 convention).
class LastPerformedSetValues {
  const LastPerformedSetValues({
    required this.reps,
    required this.durationSeconds,
    required this.distance,
    required this.weight,
  });

  final int? reps;
  final int? durationSeconds;
  final double? distance;
  final double? weight;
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

  /// Live history overview (docs/specs/session-history.md): every
  /// non-deleted session in every status, newest first, each with its
  /// ordered performed exercises and their ordered performed sets —
  /// everything the history calendar/list/day views render, derived purely
  /// from the session snapshot (unaffected by later plan edits/deletion).
  ///
  /// The joined query reads `sessions`, `performed_exercises`, `exercises`
  /// and `performed_sets`, so the stream re-emits on any change to a session
  /// or its performed rows — including in-session edits of a running
  /// session. Exercise definitions resolve even when soft-deleted from the
  /// library (sessions keep referencing them, ADR-0002).
  Stream<List<SessionDetail>> watchSessionHistory() {
    return _allSessionDetailRows().watch().map(_sessionDetailsFromRows);
  }

  /// Live stream of the newest running session, or `null` while none is
  /// running — drives the "Workout in progress — Continue" banner on the
  /// plans home and the cold-start redirect (ADR-0005 re-entry points).
  Stream<Session?> watchRunningSession() {
    return (_db.select(_db.sessions)
          ..where(
            (s) =>
                s.status.equalsValue(SessionStatus.running) &
                s.deletedAt.isNull(),
          )
          ..orderBy([(s) => OrderingTerm.desc(s.startedAt)])
          ..limit(1))
        .watch()
        .map((rows) => rows.isEmpty ? null : rows.first);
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

  /// The last performed values for [exerciseId] (TASK-0016): the most recent
  /// session — by `started_at`, any status (running, completed, ended),
  /// non-deleted only — that contains a **done** performed set of the
  /// exercise, taking that session's done set that comes last in performed
  /// order. Skipped and pending sets never qualify, so a newer session whose
  /// sets were all skipped does not shadow an older session's done sets.
  ///
  /// Returns the set's actual values, falling back to the set's planned
  /// values where nothing was logged; `null` when the exercise has no done
  /// set in any session (the caller falls back to the fixed defaults,
  /// TASK-0015). The per-tracking-kind mapping onto the plans feature's
  /// `PlannedSetInput` happens in the feature layer — the DB stays
  /// kind-agnostic here.
  Future<LastPerformedSetValues?> getLatestPerformedValues(
    String exerciseId,
  ) async {
    final query = _db.select(_db.performedSets).join([
      innerJoin(
        _db.performedExercises,
        _db.performedExercises.id
            .equalsExp(_db.performedSets.performedExerciseId),
      ),
      innerJoin(
        _db.sessions,
        _db.sessions.id.equalsExp(_db.performedExercises.sessionId),
      ),
    ])
      ..where(
        _db.performedExercises.exerciseId.equals(exerciseId) &
            _db.performedSets.status.equalsValue(PerformedSetStatus.done) &
            _db.sessions.deletedAt.isNull(),
      )
      // Newest session first; the id tiebreaker keeps two sessions started
      // in the same millisecond deterministic (same rule as
      // _allSessionDetailRows). Within the session, the done set latest in
      // performed order wins (performed exercise position, then set
      // position — the same order the session UI shows).
      ..orderBy([
        OrderingTerm.desc(_db.sessions.startedAt),
        OrderingTerm.desc(_db.sessions.id),
        OrderingTerm.desc(_db.performedExercises.position),
        OrderingTerm.desc(_db.performedSets.position),
      ])
      ..limit(1);
    final rows = await query.get();
    if (rows.isEmpty) return null;
    final set = rows.single.readTable(_db.performedSets);
    return LastPerformedSetValues(
      reps: set.actualReps ?? set.plannedReps,
      durationSeconds: set.actualDurationSeconds ?? set.plannedDurationSeconds,
      distance: set.actualDistance ?? set.plannedDistance,
      weight: set.actualWeight ?? set.plannedWeight,
    );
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
  /// Pre-start adjustments (docs/specs/workout-session.md) apply to this
  /// session only and never touch the plan:
  /// - [removedPlannedExerciseIds] excludes planned exercises from the
  ///   snapshot,
  /// - [orderedPlannedExerciseIds] gives the performed order; entries missing
  ///   from the list keep their plan order after the listed ones.
  ///
  /// Copied performed sets start with status `pending`: neither done nor
  /// skipped yet (see [PerformedSetStatus]).
  Future<Session> startSession({
    required String planId,
    Set<String> removedPlannedExerciseIds = const {},
    List<String>? orderedPlannedExerciseIds,
  }) {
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

      // Apply the session-only adjustments, then renumber the performed
      // positions 0..n in display order (the plan's positions are never
      // modified).
      var entries = plannedExercises
          .where((pe) => !removedPlannedExerciseIds.contains(pe.id))
          .toList();
      if (orderedPlannedExerciseIds != null) {
        final rank = {
          for (final (i, id) in orderedPlannedExerciseIds.indexed) id: i,
        };
        entries.sort((a, b) {
          final ra = rank[a.id];
          final rb = rank[b.id];
          if (ra != null && rb != null) return ra.compareTo(rb);
          if (ra != null) return -1;
          if (rb != null) return 1;
          return a.position.compareTo(b.position);
        });
      }

      // Fetch all planned sets of the snapshot in one query and group them by
      // their planned exercise, preserving the per-exercise order.
      final plannedExerciseIds = entries.map((pe) => pe.id).toList();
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
        for (final (index, pe) in entries.indexed) {
          final performedExerciseId = _uuid.v4();
          batch.insert(
            _db.performedExercises,
            PerformedExercisesCompanion(
              id: Value(performedExerciseId),
              sessionId: Value(sessionId),
              plannedExerciseId: Value(pe.id),
              exerciseId: Value(pe.exerciseId),
              position: Value(index),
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
  /// sets **of this session** as `skipped` ("all not-done exercises/sets are
  /// marked as skipped", docs/specs/workout-session.md), sets
  /// `finished_at`, and does **not** update the plan.
  ///
  /// The pending→skipped update is scoped to the session's own performed
  /// sets: other sessions (e.g. a completed one with sets the user never
  /// resolved) must not be touched (session changes stay local,
  /// docs/specs/domain-glossary.md).
  Future<void> endSession(String sessionId) {
    return _db.transaction(() async {
      await _requireRunning(sessionId, 'ended');
      final performedExerciseIds = await (_db.select(_db.performedExercises)
            ..where((pe) => pe.sessionId.equals(sessionId)))
          .get()
          .then((rows) => rows.map((row) => row.id).toList());
      if (performedExerciseIds.isNotEmpty) {
        await (_db.update(_db.performedSets)
              ..where((s) =>
                  s.status.equalsValue(PerformedSetStatus.pending) &
                  s.performedExerciseId.isIn(performedExerciseIds)))
            .write(const PerformedSetsCompanion(
          status: Value(PerformedSetStatus.skipped),
        ));
      }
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
  /// `null` parameters leave the corresponding column unchanged; timer
  /// timestamps are managed through [startSetTimer] and
  /// [clearPerformedSetTimer] instead.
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

  /// Marks a performed set done, enforcing the in-workout ordering rule
  /// (docs/specs/workout-session.md): within an exercise, sets are marked
  /// done one-by-one in order — only the exercise's **first pending set**
  /// (by position) may be marked done. Already-resolved sets cannot be
  /// re-marked.
  ///
  /// Returns `true` when this resolved a set whose countdown was still
  /// running (`timer_ends_at` in the future); the caller should then disarm
  /// the native timer ([WorkoutTimerService.clearTimer], ADR-0003).
  Future<bool> markSetDone(String setId) {
    return _db.transaction(() async {
      final set = await _requirePending(setId, 'marked done');
      final earlierPending = await (_db.select(_db.performedSets)
            ..where((s) =>
                s.performedExerciseId.equals(set.performedExerciseId) &
                s.status.equalsValue(PerformedSetStatus.pending) &
                s.position.isSmallerThanValue(set.position)))
          .get();
      if (earlierPending.isNotEmpty) {
        throw StateError(
          'Set ${set.id} cannot be marked done: an earlier pending set of '
          'the same exercise must be resolved first (one-by-one in order).',
        );
      }
      final cleared = await _clearRunningTimer(set);
      await updatePerformedSet(setId, status: PerformedSetStatus.done);
      return cleared;
    });
  }

  /// Skips a performed set ("marked as not done",
  /// docs/specs/workout-session.md). Any pending set may be skipped, in any
  /// position; already-resolved sets cannot be re-skipped.
  ///
  /// Returns `true` when this cleared a still-running countdown (see
  /// [markSetDone]).
  Future<bool> skipPerformedSet(String setId) {
    return _db.transaction(() async {
      final set = await _requirePending(setId, 'skipped');
      final cleared = await _clearRunningTimer(set);
      await updatePerformedSet(setId, status: PerformedSetStatus.skipped);
      return cleared;
    });
  }

  /// Starts the countdown for a performed set (time-based exercises):
  /// persists the wall-clock start/end timestamps on the set — the source of
  /// truth for the remaining time (ADR-0003) — and clears any other
  /// still-running countdown in the same session (one timer at a time).
  ///
  /// Returns the end epoch-millis that the caller passes to the native
  /// foreground service ([WorkoutTimerService.showTimer]).
  Future<int> startSetTimer(String setId, {required int durationMillis}) {
    return _db.transaction(() async {
      final set = await _requirePending(setId, 'started a timer for');
      final now = _now().millisecondsSinceEpoch;
      final endsAt = now + durationMillis;

      // Resolve the owning session through the performed exercise, then
      // clear every other set's still-running countdown so the DB matches
      // the single armed native timer.
      final performedExercise = await (_db.select(_db.performedExercises)
            ..where((pe) => pe.id.equals(set.performedExerciseId)))
          .getSingle();
      final otherArmed = await (_db.select(_db.performedSets).join([
        innerJoin(
          _db.performedExercises,
          _db.performedExercises.id
              .equalsExp(_db.performedSets.performedExerciseId),
        ),
      ])
            ..where(
              _db.performedExercises.sessionId
                      .equals(performedExercise.sessionId) &
                  _db.performedSets.timerEndsAt.isBiggerThanValue(now),
            ))
          .get();
      for (final row in otherArmed) {
        final other = row.readTable(_db.performedSets);
        if (other.id == setId) continue; // the set being armed
        await _clearRunningTimer(other);
      }

      // Write the timer timestamps directly (updatePerformedSet does not
      // manage them — see its doc comment).
      await (_db.update(_db.performedSets)..where((s) => s.id.equals(setId)))
          .write(PerformedSetsCompanion(
        timerStartedAt: Value(now),
        timerEndsAt: Value(endsAt),
      ));
      return endsAt;
    });
  }

  /// Clears a set's timer timestamps (countdown cancelled without resolving
  /// the set). No-op for unknown sets or sets without timestamps.
  Future<void> clearPerformedSetTimer(String setId) async {
    final set = await (_db.select(_db.performedSets)
          ..where((s) => s.id.equals(setId)))
        .getSingleOrNull();
    if (set == null) return;
    await _clearRunningTimer(set);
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

  /// Loads one performed set or throws if it does not exist or is already
  /// resolved (only pending sets accept state changes).
  Future<PerformedSet> _requirePending(String setId, String action) async {
    final rows = await (_db.select(_db.performedSets)
          ..where((s) => s.id.equals(setId)))
        .get();
    if (rows.isEmpty) {
      throw StateError('Performed set $setId does not exist.');
    }
    final set = rows.single;
    if (set.status != PerformedSetStatus.pending) {
      throw StateError(
        'Set $setId is ${set.status.name}; only pending sets can be $action.',
      );
    }
    return set;
  }

  /// Nulls a set's timer timestamps when its countdown is still running
  /// (ends in the future) and reports whether that happened. Past timestamps
  /// stay as history.
  Future<bool> _clearRunningTimer(PerformedSet set) async {
    final endsAt = set.timerEndsAt;
    if (endsAt == null || endsAt <= _now().millisecondsSinceEpoch) {
      return false;
    }
    await (_db.update(_db.performedSets)..where((s) => s.id.equals(set.id)))
        .write(const PerformedSetsCompanion(
      timerStartedAt: Value(null),
      timerEndsAt: Value(null),
    ));
    return true;
  }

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

  /// Flat joined rows over **all** non-deleted sessions, ordered so that
  /// each session's rows are contiguous (started_at, then id, descending —
  /// the id tiebreaker keeps two sessions started in the same millisecond
  /// from interleaving) and each session's performed exercises and sets are
  /// in performed order. All joins are left-outer so empty sessions still
  /// yield their own row.
  JoinedSelectStatement _allSessionDetailRows() {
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
      ..where(_db.sessions.deletedAt.isNull())
      ..orderBy([
        OrderingTerm.desc(_db.sessions.startedAt),
        OrderingTerm.desc(_db.sessions.id),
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

  /// Groups the flat rows of [_allSessionDetailRows] into one
  /// [SessionDetail] per session. Unlike [_sessionDetailFromRows] (single
  /// session, filtered query), these rows span several sessions; the query
  /// ordering keeps each session's rows contiguous.
  List<SessionDetail> _sessionDetailsFromRows(List<TypedResult> rows) {
    final result = <SessionDetail>[];
    SessionDetail? current;
    PerformedExerciseDetail? currentExercise;

    for (final row in rows) {
      final session = row.readTable(_db.sessions);
      if (current == null || session.id != current.session.id) {
        current = SessionDetail(session: session, exercises: []);
        result.add(current);
        currentExercise = null;
      }
      final pe = row.readTableOrNull(_db.performedExercises);
      if (pe == null) continue; // session with no performed exercises

      if (currentExercise == null ||
          currentExercise.performedExercise.id != pe.id) {
        // The FK guarantees the exercise row exists; resolve it even when the
        // exercise itself was soft-deleted (sessions keep referencing it).
        final exercise = row.readTableOrNull(_db.exercises);
        if (exercise == null) continue; // defensive: corrupt reference
        currentExercise = PerformedExerciseDetail(
          performedExercise: pe,
          exercise: exercise,
          sets: [],
        );
        current.exercises.add(currentExercise);
      }
      final set = row.readTableOrNull(_db.performedSets);
      if (set != null) currentExercise.sets.add(set);
    }

    return result;
  }
}
