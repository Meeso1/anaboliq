import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../data/providers.dart';
import '../../../data/repositories/plans_repository.dart'
    show PlannedSetInput, PlansRepository;
import '../../exercises/models/exercise_summary.dart';
import '../models/plan_detail.dart';
import '../models/plan_summary.dart';
import '../models/planned_set_defaults.dart';

part 'plans_providers.g.dart';

/// Reactive list of non-deleted plans, ordered by position — drives the plan
/// carousel. Backed by the repository's drift `watch()` stream (ADR-0001).
///
/// Returns [PlanSummary] DTOs, not drift row types: feature-layer DTO
/// convention (TASK-0010) — `riverpod_generator` cannot emit code for types
/// declared in a drift `part` file, so providers map drift rows to plain
/// feature models before exposing them.
@riverpod
Stream<List<PlanSummary>> plansList(Ref ref) {
  return ref
      .watch(plansRepositoryProvider)
      .watchPlans()
      .map((rows) => rows.map(PlanSummary.fromRow).toList());
}

/// The plan currently selected in the carousel (drives the exercise list
/// below it). Kept in memory only — not persisted; the first plan (position
/// 0) is selected by default.
///
/// The selection self-heals as the plans list changes: when the selected plan
/// disappears (deleted) or the list becomes non-empty for the first time, the
/// selection falls back to the first plan; with no plans at all it is `null`.
@riverpod
class SelectedPlanId extends _$SelectedPlanId {
  @override
  String? build() {
    ref.listen(plansListProvider, (previous, next) {
      final plans = next.value ?? const <PlanSummary>[];
      if (plans.isEmpty) {
        if (state != null) state = null;
        return;
      }
      final current = state;
      if (current == null || plans.every((p) => p.id != current)) {
        state = plans.first.id;
      }
    });
    return null;
  }

  /// Selects the plan shown in the carousel / exercise list.
  void select(String planId) {
    state = planId;
  }
}

/// Live detail of the plan with id [planId] — the plan plus its ordered
/// planned exercises, each with its ordered planned sets, as
/// [PlanDetailSummary] DTOs (feature-layer DTO convention, TASK-0010).
///
/// Emits `null` if the plan does not exist or is soft-deleted. The underlying
/// joined query watches `plans`, `planned_exercises`, `exercises` and
/// `planned_sets`, so the stream re-emits on any edit.
@riverpod
Stream<PlanDetailSummary?> planDetail(Ref ref, String planId) {
  return ref
      .watch(plansRepositoryProvider)
      .watchPlanDetail(planId)
      .map(
        (detail) =>
            detail == null ? null : PlanDetailSummary.fromRepository(detail),
      );
}

/// Intent-forwarding layer for plan mutations (ADR-0004 layering rule):
/// widgets are dumb and call this controller; the controller calls the
/// [PlansRepository], which is the only place that touches the DB.
@riverpod
PlansController plansController(Ref ref) {
  return PlansController(ref.watch(plansRepositoryProvider));
}

/// Plan and planned-exercise/set mutations available to the UI.
class PlansController {
  PlansController(this._repository);

  final PlansRepository _repository;

  /// Creates a new (empty) plan and returns its [PlanSummary].
  ///
  /// Throws [ArgumentError] when [name] is empty — a plan name is required
  /// (docs/specs/workout-plans.md); the name dialog validates first.
  Future<PlanSummary> createPlan(String name) async {
    final plan = await _repository.createPlan(name);
    return PlanSummary.fromRow(plan);
  }

  /// Renames a plan. Throws [ArgumentError] when [name] is empty.
  Future<void> renamePlan(String planId, String name) =>
      _repository.renamePlan(planId, name);

  /// Soft-deletes a plan (and its planned exercises). Past sessions are
  /// untouched — they render from their own snapshot (workout-plans.md).
  Future<void> deletePlan(String planId) => _repository.deletePlan(planId);

  /// Persists the new plan order ([planIdsInOrder] rewritten to positions
  /// `0..n`). Reordering is an explicit UI action, never drag-and-drop
  /// outside the reorder mode (workout-plans.md, ADR-0002 rule 1).
  Future<void> reorderPlans(List<String> planIdsInOrder) =>
      _repository.reorderPlans(planIdsInOrder);

  /// One-shot read of a plan's detail as [PlanDetailSummary] DTOs — used by
  /// the UI e.g. to resolve a freshly added planned exercise for its set
  /// editor (TASK-0015) without waiting for the watch stream to re-emit.
  Future<PlanDetailSummary?> getPlanDetail(String planId) async {
    final detail = await _repository.getPlanDetail(planId);
    return detail == null ? null : PlanDetailSummary.fromRepository(detail);
  }

  /// Adds [exercise] to the plan, appended at the end of the plan's exercise
  /// order, with exactly one planned set carrying the default values for the
  /// exercise's tracking kind ([defaultPlannedSetInput], TASK-0015) — never
  /// zero sets. Returns the new planned exercise's id so the UI can open its
  /// set editor right away (TASK-0015).
  Future<String> addPlannedExercise(
    String planId,
    ExerciseSummary exercise,
  ) async {
    final created = await _repository.addPlannedExercise(
      planId,
      exercise.id,
      sets: [defaultPlannedSetInput(exercise.trackingKind)],
    );
    return created.id;
  }

  /// Soft-deletes a planned exercise (with confirmation in the UI). Its
  /// planned sets stay in the database but are hidden via the parent.
  Future<void> deletePlannedExercise(String plannedExerciseId) =>
      _repository.deletePlannedExercise(plannedExerciseId);

  /// Persists the new exercise order within the plan (explicit reorder mode).
  Future<void> reorderPlannedExercises(
    String planId,
    List<String> orderedIds,
  ) =>
      _repository.reorderPlannedExercises(planId, orderedIds);

  /// Appends one planned set to a planned exercise (used by the set editor's
  /// "add set" action).
  Future<void> addPlannedSet(
    String plannedExerciseId,
    PlannedSetInput input,
  ) =>
      _repository.addPlannedSet(plannedExerciseId, input);

  /// Updates the target values of a planned set. `null` parameters leave the
  /// column unchanged — the set editor therefore cannot clear a value, only
  /// overwrite it (documented limitation).
  ///
  /// A call where every parameter is `null` is a no-op: the underlying drift
  /// update would otherwise try to write an empty companion.
  Future<void> updatePlannedSet(
    String setId, {
    int? reps,
    int? durationSeconds,
    double? distance,
    double? weight,
  }) {
    if (reps == null &&
        durationSeconds == null &&
        distance == null &&
        weight == null) {
      return Future<void>.value();
    }
    return _repository.updatePlannedSet(
      setId,
      reps: reps,
      durationSeconds: durationSeconds,
      distance: distance,
      weight: weight,
    );
  }

  /// Removes a planned set (used by the set editor's per-set delete action).
  Future<void> deletePlannedSet(String setId) =>
      _repository.deletePlannedSet(setId);
}
