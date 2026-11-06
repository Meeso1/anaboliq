import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database.dart';

/// The target values of a single planned set. Which fields are used follows
/// the exercise's `TrackingKind` (`reps_weight` → [reps]/[weight], `time` →
/// [durationSeconds], `distance` → [distance]).
class PlannedSetInput {
  const PlannedSetInput({this.reps, this.durationSeconds, this.distance, this.weight});

  final int? reps;
  final int? durationSeconds;
  final double? distance;
  final double? weight;
}

/// A plan's exercise together with the referenced (immutable) exercise
/// definition and its ordered planned sets.
class PlannedExerciseDetail {
  const PlannedExerciseDetail({
    required this.plannedExercise,
    required this.exercise,
    required this.sets,
  });

  final PlannedExercise plannedExercise;
  final Exercise exercise;
  final List<PlannedSet> sets;
}

/// A plan with its planned exercises (ordered by position), each with its
/// ordered planned sets.
class PlanDetail {
  const PlanDetail({required this.plan, required this.exercises});

  final Plan plan;
  final List<PlannedExerciseDetail> exercises;
}

/// Repository for workout plans and their planned exercises/sets.
///
/// Delete behavior is soft-delete-by-default (domain-glossary.md): queries
/// filter out deleted rows, but the rows stay in the database. All database
/// access for plans lives here (ADR-0004 layering rule).
class PlansRepository {
  PlansRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  /// Live list of non-deleted plans, ordered by position — drives the plan
  /// carousel.
  Stream<List<Plan>> watchPlans() {
    return (_db.select(_db.plans)
          ..where((p) => p.deletedAt.isNull())
          ..orderBy([(p) => OrderingTerm.asc(p.position)]))
        .watch();
  }

  /// Live detail of one plan (plan + ordered planned exercises + ordered
  /// planned sets). Emits `null` if the plan does not exist or is deleted.
  ///
  /// The joined query reads `plans`, `planned_exercises`, `exercises` and
  /// `planned_sets`, so the stream re-emits on edits to any of them.
  Stream<PlanDetail?> watchPlanDetail(String planId) {
    return _planDetailRows(planId).watch().asyncMap((rows) async {
      if (rows.isEmpty) return null;
      return _planDetailFromRows(rows);
    });
  }

  /// One-shot variant of [watchPlanDetail], e.g. for tests and save flows.
  Future<PlanDetail?> getPlanDetail(String planId) async {
    final rows = await _planDetailRows(planId).get();
    if (rows.isEmpty) return null;
    return _planDetailFromRows(rows);
  }

  /// Creates an empty plan. The name is required and non-empty
  /// (docs/specs/workout-plans.md); duplicates are allowed.
  Future<Plan> createPlan(String name) async {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'Plan name must be non-empty.');
    }
    final id = _uuid.v4();
    final position = await _maxPlanPosition() + 1;
    await _db.into(_db.plans).insert(
          PlansCompanion(
            id: Value(id),
            name: Value(name),
            position: Value(position),
          ),
        );
    return Plan(id: id, name: name, position: position, deletedAt: null);
  }

  /// Renames a plan.
  Future<void> renamePlan(String planId, String name) async {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'Plan name must be non-empty.');
    }
    await (_db.update(_db.plans)..where((p) => p.id.equals(planId)))
        .write(PlansCompanion(name: Value(name)));
  }

  /// Explicitly reorders plans: [planIdsInOrder] is rewritten to positions
  /// `0..n` (ADR-0002 rule 1). Reordering is an explicit UI action, never
  /// free drag-and-drop (docs/specs/workout-plans.md).
  Future<void> reorderPlans(List<String> planIdsInOrder) {
    return _db.batch((batch) {
      for (final (index, planId) in planIdsInOrder.indexed) {
        batch.update(
          _db.plans,
          PlansCompanion(position: Value(index)),
          where: (p) => p.id.equals(planId),
        );
      }
    });
  }

  /// Soft-deletes a plan and, with it, its planned exercises (their planned
  /// sets are hidden through their parent — planned sets have no soft-delete
  /// column). Past sessions are untouched: they render from their own
  /// snapshot (docs/specs/workout-plans.md).
  Future<void> deletePlan(String planId) {
    return _db.transaction(() async {
      final deletedAt = DateTime.now().millisecondsSinceEpoch;
      await (_db.update(_db.plans)
            ..where((p) => p.id.equals(planId) & p.deletedAt.isNull()))
          .write(PlansCompanion(deletedAt: Value(deletedAt)));
      await (_db.update(_db.plannedExercises)
            ..where((pe) => pe.planId.equals(planId) & pe.deletedAt.isNull()))
          .write(PlannedExercisesCompanion(deletedAt: Value(deletedAt)));
    });
  }

  /// Adds an exercise (pick existing or custom) to a plan, optionally with
  /// its planned sets, appended at the end of the plan's exercise order.
  Future<PlannedExercise> addPlannedExercise(
    String planId,
    String exerciseId, {
    List<PlannedSetInput> sets = const [],
  }) {
    return _db.transaction(() async {
      final id = _uuid.v4();
      final position = await _maxPlannedExercisePosition(planId) + 1;
      await _db.into(_db.plannedExercises).insert(
            PlannedExercisesCompanion(
              id: Value(id),
              planId: Value(planId),
              exerciseId: Value(exerciseId),
              position: Value(position),
            ),
          );
      await _insertPlannedSets(id, sets, startPosition: 0);
      return PlannedExercise(
        id: id,
        planId: planId,
        exerciseId: exerciseId,
        position: position,
        deletedAt: null,
      );
    });
  }

  /// Reorders a plan's exercises: [orderedIds] is rewritten to positions
  /// `0..n` (ADR-0002 rule 1).
  Future<void> reorderPlannedExercises(
    String planId,
    List<String> orderedIds,
  ) {
    return _db.batch((batch) {
      for (final (index, plannedExerciseId) in orderedIds.indexed) {
        batch.update(
          _db.plannedExercises,
          PlannedExercisesCompanion(position: Value(index)),
          where: (pe) =>
              pe.id.equals(plannedExerciseId) & pe.planId.equals(planId),
        );
      }
    });
  }

  /// Soft-deletes a single planned exercise (with confirmation in the UI).
  /// Its planned sets stay in the database but are hidden via the parent.
  Future<void> deletePlannedExercise(String plannedExerciseId) {
    return (_db.update(_db.plannedExercises)
          ..where(
            (pe) => pe.id.equals(plannedExerciseId) & pe.deletedAt.isNull(),
          ))
        .write(
          PlannedExercisesCompanion(
            deletedAt: Value(DateTime.now().millisecondsSinceEpoch),
          ),
        );
  }

  /// Appends one planned set to a planned exercise.
  Future<PlannedSet> addPlannedSet(
    String plannedExerciseId,
    PlannedSetInput input,
  ) async {
    final position = await _maxPlannedSetPosition(plannedExerciseId) + 1;
    final id = _uuid.v4();
    await _db.into(_db.plannedSets).insert(_plannedSetCompanion(
      id: id,
      plannedExerciseId: plannedExerciseId,
      position: position,
      reps: input.reps,
      durationSeconds: input.durationSeconds,
      distance: input.distance,
      weight: input.weight,
    ));
    return PlannedSet(
      id: id,
      plannedExerciseId: plannedExerciseId,
      position: position,
      reps: input.reps,
      durationSeconds: input.durationSeconds,
      distance: input.distance,
      weight: input.weight,
    );
  }

  /// Updates the target values of a planned set. `null` parameters leave the
  /// column unchanged; to clear a value, delete the set and recreate it.
  Future<void> updatePlannedSet(
    String setId, {
    int? reps,
    int? durationSeconds,
    double? distance,
    double? weight,
  }) {
    return (_db.update(_db.plannedSets)..where((s) => s.id.equals(setId)))
        .write(PlannedSetsCompanion(
      reps: reps == null ? const Value.absent() : Value(reps),
      durationSeconds: durationSeconds == null
          ? const Value.absent()
          : Value(durationSeconds),
      distance:
          distance == null ? const Value.absent() : Value(distance),
      weight: weight == null ? const Value.absent() : Value(weight),
    ));
  }

  /// Removes a planned set physically (planned sets carry no soft-delete
  /// column per ADR-0002) and closes the position gap of the remaining sets.
  Future<void> deletePlannedSet(String setId) {
    return _db.transaction(() async {
      final target = await (_db.select(_db.plannedSets)
            ..where((s) => s.id.equals(setId)))
          .getSingleOrNull();
      if (target == null) return;

      await (_db.delete(_db.plannedSets)..where((s) => s.id.equals(setId)))
          .go();

      final remaining = await (_db.select(_db.plannedSets)
            ..where(
              (s) =>
                  s.plannedExerciseId.equals(target.plannedExerciseId) &
                  s.position.isBiggerThanValue(target.position),
            )
            ..orderBy([(s) => OrderingTerm.asc(s.position)]))
          .get();
      await _db.batch((batch) {
        for (final (index, row) in remaining.indexed) {
          batch.update(
            _db.plannedSets,
            PlannedSetsCompanion(position: Value(target.position + index)),
            where: (s) => s.id.equals(row.id),
          );
        }
      });
    });
  }

  // -- internals ------------------------------------------------------------

  /// Inserts [inputs] as planned sets of [plannedExerciseId], positioned
  /// consecutively starting at [startPosition].
  Future<void> _insertPlannedSets(
    String plannedExerciseId,
    List<PlannedSetInput> inputs, {
    required int startPosition,
  }) {
    return _db.batch((batch) {
      for (final (index, input) in inputs.indexed) {
        batch.insert(
          _db.plannedSets,
          _plannedSetCompanion(
            id: _uuid.v4(),
            plannedExerciseId: plannedExerciseId,
            position: startPosition + index,
            reps: input.reps,
            durationSeconds: input.durationSeconds,
            distance: input.distance,
            weight: input.weight,
          ),
        );
      }
    });
  }

  JoinedSelectStatement _planDetailRows(String planId) {
    // All joins are left-outer so an empty plan still yields one row (the
    // plan itself) and empty plans can be told apart from missing ones.
    // The soft-delete filter lives in the join condition, not the WHERE
    // clause: otherwise deleting the plan's only exercise would filter out
    // the plan row entirely and make the detail look like a missing plan.
    return _db.select(_db.plans).join([
      leftOuterJoin(
        _db.plannedExercises,
        _db.plannedExercises.planId.equalsExp(_db.plans.id) &
            _db.plannedExercises.deletedAt.isNull(),
      ),
      leftOuterJoin(
        _db.exercises,
        _db.exercises.id.equalsExp(_db.plannedExercises.exerciseId),
      ),
      leftOuterJoin(
        _db.plannedSets,
        _db.plannedSets.plannedExerciseId.equalsExp(_db.plannedExercises.id),
      ),
    ])
      ..where(_db.plans.id.equals(planId) & _db.plans.deletedAt.isNull())
      ..orderBy([
        OrderingTerm.asc(_db.plannedExercises.position),
        OrderingTerm.asc(_db.plannedSets.position),
      ]);
  }

  PlanDetail _planDetailFromRows(List<TypedResult> rows) {
    final plan = rows.first.readTable(_db.plans);
    final exerciseDetails = <PlannedExerciseDetail>[];
    PlannedExerciseDetail? current;

    for (final row in rows) {
      final pe = row.readTableOrNull(_db.plannedExercises);
      if (pe == null) continue; // empty plan (the unmatched left-join row)

      if (current == null || current.plannedExercise.id != pe.id) {
        // The FK guarantees the exercise row exists; resolve it even when the
        // exercise itself was soft-deleted (plans keep referencing it).
        final exercise = row.readTableOrNull(_db.exercises);
        if (exercise == null) continue; // defensive: corrupt reference
        current = PlannedExerciseDetail(
          plannedExercise: pe,
          exercise: exercise,
          sets: [],
        );
        exerciseDetails.add(current);
      }
      final set = row.readTableOrNull(_db.plannedSets);
      if (set != null) current.sets.add(set);
    }

    return PlanDetail(plan: plan, exercises: exerciseDetails);
  }

  Future<int> _maxPlanPosition() async {
    final maxColumn = _db.plans.position.max();
    final query = _db.selectOnly(_db.plans)..addColumns([maxColumn]);
    return (await query.getSingle()).read(maxColumn) ?? -1;
  }

  Future<int> _maxPlannedExercisePosition(String planId) async {
    final maxColumn = _db.plannedExercises.position.max();
    final query = _db.selectOnly(_db.plannedExercises)
      ..addColumns([maxColumn])
      ..where(_db.plannedExercises.planId.equals(planId));
    return (await query.getSingle()).read(maxColumn) ?? -1;
  }

  Future<int> _maxPlannedSetPosition(String plannedExerciseId) async {
    final maxColumn = _db.plannedSets.position.max();
    final query = _db.selectOnly(_db.plannedSets)
      ..addColumns([maxColumn])
      ..where(_db.plannedSets.plannedExerciseId.equals(plannedExerciseId));
    return (await query.getSingle()).read(maxColumn) ?? -1;
  }

  /// Builds a planned-set companion for inserts; `null` value columns are
  /// written as explicit NULLs (unused columns of other tracking kinds).
  PlannedSetsCompanion _plannedSetCompanion({
    String? id,
    String? plannedExerciseId,
    int? position,
    int? reps,
    int? durationSeconds,
    double? distance,
    double? weight,
  }) {
    return PlannedSetsCompanion(
      id: id == null ? const Value.absent() : Value(id),
      plannedExerciseId: plannedExerciseId == null
          ? const Value.absent()
          : Value(plannedExerciseId),
      position: position == null ? const Value.absent() : Value(position),
      reps: Value(reps),
      durationSeconds: Value(durationSeconds),
      distance: Value(distance),
      weight: Value(weight),
    );
  }
}
