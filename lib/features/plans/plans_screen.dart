import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../exercises/widgets/exercise_picker.dart';
import '../session/models/session_models.dart';
import '../session/providers/session_providers.dart';
import '../session/session_routes.dart' show sessionNewRoute, sessionPath;
import 'models/plan_detail.dart';
import 'models/plan_summary.dart';
import 'providers/plans_providers.dart';
import 'widgets/confirm_delete_dialog.dart';
import 'widgets/plan_carousel.dart';
import 'widgets/plan_name_dialog.dart';
import 'widgets/planned_exercise_reorder_list.dart';
import 'widgets/planned_exercise_tile.dart';
import 'widgets/set_editor_sheet.dart';

/// The Plans tab (TASK-0001): a plan carousel below the app bar, the selected
/// plan's exercise list below it, and all plan/exercise management actions —
/// create, rename, reorder (explicit mode), delete (confirmed, soft) for
/// plans; add (via the exercise picker), edit sets, reorder (explicit mode)
/// and delete (confirmed, soft) for planned exercises. The "Start workout"
/// button pushes the session route outside the shell (ADR-0005); session
/// behavior itself is TASK-0002.
///
/// Dumb widget per ADR-0004: it renders the plans/plan-detail streams and
/// forwards intents to [PlansController]; the repository is the only place
/// that touches the DB.
class PlansScreen extends ConsumerStatefulWidget {
  const PlansScreen({super.key});

  @override
  ConsumerState<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends ConsumerState<PlansScreen> {
  /// Explicit plan reorder mode (docs/specs/workout-plans.md): while active,
  /// the carousel is replaced by a vertical drag-reorder list of the plans so
  /// reordering cannot happen by accident.
  bool _planReorderMode = false;

  /// Explicit exercise reorder mode (docs/specs/workout-plans.md): while
  /// active, the exercise list turns into a drag-reorder list and the
  /// per-exercise edit/delete actions are hidden.
  bool _exerciseReorderMode = false;

  @override
  Widget build(BuildContext context) {
    final plansAsync = ref.watch(plansListProvider);
    final selectedId = ref.watch(selectedPlanIdProvider);
    final runningSession = ref.watch(runningSessionProvider).value;
    final detailAsync = selectedId == null
        ? null
        : ref.watch(planDetailProvider(selectedId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plans'),
        actions: _buildActions(plansAsync, detailAsync),
      ),
      body: plansAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text('Failed to load plans: $error')),
        data: (plans) {
          if (plans.isEmpty) {
            return _NoPlansView(onCreate: _createPlan);
          }
          return Column(
            children: [
              // Re-entry point for a running session (ADR-0005): while a
              // workout is running, the plans home offers to continue it.
              if (runningSession != null)
                _RunningSessionBanner(session: runningSession),
              if (_planReorderMode)
                PlanReorderList(
                  plans: plans,
                  onReorder: (orderedIds) => ref
                      .read(plansControllerProvider)
                      .reorderPlans(orderedIds),
                )
              else
                PlanCarousel(
                  plans: plans,
                  selectedId: selectedId,
                  onSelect: (planId) => ref
                      .read(selectedPlanIdProvider.notifier)
                      .select(planId),
                  onRename: _renamePlan,
                  onDelete: _confirmDeletePlan,
                ),
              const Divider(height: 1),
              Expanded(child: _buildPlanBody(detailAsync)),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildActions(
    AsyncValue<List<PlanSummary>> plansAsync,
    AsyncValue<PlanDetailSummary?>? detailAsync,
  ) {
    final plans = plansAsync.value ?? const <PlanSummary>[];
    final exercises =
        detailAsync?.value?.exercises ?? const <PlannedExerciseSummary>[];
    return [
      IconButton(
        key: const Key('createPlanButton'),
        icon: const Icon(Icons.add),
        tooltip: 'Create plan',
        onPressed: _createPlan,
      ),
      if (_planReorderMode)
        IconButton(
          key: const Key('plansReorderDone'),
          icon: const Icon(Icons.check),
          tooltip: 'Done reordering plans',
          onPressed: () => setState(() => _planReorderMode = false),
        )
      else if (plans.length > 1)
        IconButton(
          key: const Key('plansReorderToggle'),
          icon: const Icon(Icons.swap_vert),
          tooltip: 'Reorder plans',
          onPressed: () => setState(() => _planReorderMode = true),
        ),
      if (_exerciseReorderMode)
        IconButton(
          key: const Key('exercisesReorderDone'),
          icon: const Icon(Icons.check),
          tooltip: 'Done reordering exercises',
          onPressed: () => setState(() => _exerciseReorderMode = false),
        )
      else if (exercises.length > 1)
        IconButton(
          key: const Key('exercisesReorderToggle'),
          icon: const Icon(Icons.reorder),
          tooltip: 'Reorder exercises',
          onPressed: () => setState(() => _exerciseReorderMode = true),
        ),
    ];
  }

  /// The exercise list of the selected plan (below the carousel).
  Widget _buildPlanBody(AsyncValue<PlanDetailSummary?>? detailAsync) {
    if (detailAsync == null) {
      // No plan selected yet — only before the plans stream emits its first
      // list; the selection provider picks the first plan automatically.
      return const Center(child: CircularProgressIndicator());
    }
    return detailAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) =>
          Center(child: Text('Failed to load plan: $error')),
      data: (detail) {
        if (detail == null) {
          // The selected plan was deleted — the selection provider falls back
          // to the next plan; this is a transient frame.
          return const Center(child: Text('This plan is no longer available.'));
        }
        return Column(
          children: [
            Expanded(child: _buildExerciseList(detail)),
            _PlanActionBar(
              onStartWorkout: () => context.push(
                '$sessionNewRoute?planId=${detail.plan.id}',
              ),
              onAddExercise: _addExercise,
            ),
          ],
        );
      },
    );
  }

  Widget _buildExerciseList(PlanDetailSummary detail) {
    final exercises = detail.exercises;
    if (exercises.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No exercises in "${detail.plan.name}" yet.\n'
            'Add your first exercise below.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (_exerciseReorderMode && exercises.length > 1) {
      return PlannedExerciseReorderList(
        exercises: exercises,
        onReorder: (orderedIds) => ref
            .read(plansControllerProvider)
            .reorderPlannedExercises(detail.plan.id, orderedIds),
      );
    }
    return ListView.builder(
      key: const Key('plannedExerciseList'),
      itemCount: exercises.length,
      itemBuilder: (context, index) {
        final item = exercises[index];
        return PlannedExerciseTile(
          item: item,
          onEdit: () => showSetEditor(context, item),
          onDelete: () => _confirmDeletePlannedExercise(item),
        );
      },
    );
  }

  // -- intents (all mutations go through [PlansController], ADR-0004) --------

  Future<void> _createPlan() async {
    final name = await showPlanNameDialog(
      context,
      title: 'New plan',
      confirmLabel: 'Create',
    );
    if (name == null || !mounted) return;
    final plan = await ref.read(plansControllerProvider).createPlan(name);
    if (!mounted) return;
    // A newly created plan becomes the selected one right away.
    ref.read(selectedPlanIdProvider.notifier).select(plan.id);
  }

  Future<void> _renamePlan(PlanSummary plan) async {
    final name = await showPlanNameDialog(
      context,
      title: 'Rename plan',
      confirmLabel: 'Save',
      initialName: plan.name,
    );
    if (name == null || !mounted) return;
    await ref.read(plansControllerProvider).renamePlan(plan.id, name);
  }

  Future<void> _confirmDeletePlan(PlanSummary plan) async {
    final confirmed = await showDeleteConfirmDialog(
      context,
      title: 'Delete "${plan.name}"?',
      content: 'The plan and its planned exercises will be removed. Past '
          'sessions are not affected.',
      confirmButtonKey: const Key('deletePlanConfirmButton'),
    );
    if (!confirmed || !mounted) return;
    await ref.read(plansControllerProvider).deletePlan(plan.id);
  }

  Future<void> _addExercise() async {
    final exercise = await showExercisePicker(context);
    if (exercise == null || !mounted) return;
    final planId = ref.read(selectedPlanIdProvider);
    if (planId == null) return;
    await ref
        .read(plansControllerProvider)
        .addPlannedExercise(planId, exercise);
  }

  Future<void> _confirmDeletePlannedExercise(PlannedExerciseSummary item) async {
    final confirmed = await showDeleteConfirmDialog(
      context,
      title: 'Remove "${item.exercise.name}" from the plan?',
      content: 'The exercise and its planned sets will be removed from this '
          'plan. The exercise stays in your library.',
      confirmLabel: 'Remove',
      confirmButtonKey: const Key('plannedExerciseDeleteConfirmButton'),
    );
    if (!confirmed || !mounted) return;
    await ref
        .read(plansControllerProvider)
        .deletePlannedExercise(item.plannedExerciseId);
  }
}

/// Empty state when there are no plans at all.
class _NoPlansView extends StatelessWidget {
  const _NoPlansView({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'No plans yet.\nCreate your first plan to get started.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('createPlanEmptyButton'),
            onPressed: onCreate,
            icon: const Icon(Icons.add),
            label: const Text('Create plan'),
          ),
        ],
      ),
    );
  }
}

/// "Workout in progress — Continue" banner at the top of the plans home:
/// the tap navigates straight into the running session's in-workout screen
/// (ADR-0005 re-entry point 2).
class _RunningSessionBanner extends StatelessWidget {
  const _RunningSessionBanner({required this.session});

  final SessionSummary session;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: InkWell(
        key: const Key('runningSessionBanner'),
        onTap: () => context.push(sessionPath(session.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(
                Icons.fitness_center,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Workout in progress',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onPrimaryContainer,
                          ),
                    ),
                    Text(
                      session.planName,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                          ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonal(
                key: const Key('continueSessionButton'),
                onPressed: () => context.push(sessionPath(session.id)),
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom action bar of the plan screen: the "Start workout" entry point for
/// the selected plan (pushes the session route outside the shell) and the
/// add-exercise button at the bottom of the exercise list
/// (docs/specs/workout-plans.md).
class _PlanActionBar extends StatelessWidget {
  const _PlanActionBar({
    required this.onStartWorkout,
    required this.onAddExercise,
  });

  final VoidCallback onStartWorkout;
  final VoidCallback onAddExercise;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const Key('startWorkoutButton'),
                onPressed: onStartWorkout,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start workout'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              key: const Key('addExerciseButton'),
              onPressed: onAddExercise,
              icon: const Icon(Icons.add),
              label: const Text('Add exercise'),
            ),
          ],
        ),
      ),
    );
  }
}
