import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../plans/models/plan_detail.dart';
import '../plans/providers/plans_providers.dart';
import 'providers/session_providers.dart';
import 'session_routes.dart';
import 'widgets/session_exercise_tile.dart';

/// The pre-start screen (`/session/new?planId=...`): shows the selected
/// plan's exercises so the user can adjust **this run only** — reorder
/// (explicit mode, entered via the same reorder icon as the plan screen per
/// TASK-0017) and remove entries. The plan is never modified: the
/// adjustments become part of the session snapshot that the controller
/// creates on "Start session" (docs/specs/workout-session.md).
class SessionStartScreen extends ConsumerStatefulWidget {
  const SessionStartScreen({super.key, required this.planId});

  /// The plan the session is started from (`/session/new?planId=...`).
  final String planId;

  @override
  ConsumerState<SessionStartScreen> createState() => _SessionStartScreenState();
}

class _SessionStartScreenState extends ConsumerState<SessionStartScreen> {
  /// Explicit reorder mode — while active the list becomes drag-reorderable
  /// and the per-exercise remove buttons are hidden.
  bool _reorderMode = false;

  /// Planned exercises removed for this run only (local selection).
  final Set<String> _removed = {};

  /// Chosen order for the session (list of planned-exercise ids); `null`
  /// until the user reorders.
  List<String>? _order;

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(planDetailProvider(widget.planId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Start workout'),
        actions: detailAsync.value != null &&
                detailAsync.value!.exercises.length > 1
            ? [
                IconButton(
                  key: Key(
                    _reorderMode ? 'preStartReorderDone' : 'preStartReorderToggle',
                  ),
                  tooltip:
                      _reorderMode ? 'Done reordering' : 'Reorder exercises',
                  // Same reorder icon as the plan screen's reorder entries
                  // (TASK-0017 convention, TASK-0018).
                  icon: Icon(_reorderMode ? Icons.check : Icons.reorder),
                  onPressed: () => setState(() => _reorderMode = !_reorderMode),
                ),
              ]
            : null,
      ),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text('Failed to load plan: $error')),
        data: (detail) {
          if (detail == null) {
            return const Center(
              child: Text('This plan is no longer available.'),
            );
          }
          final exercises = _visibleExercises(detail);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'Adjust this workout for this session only — the plan '
                  '"${detail.plan.name}" is not changed.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              Expanded(
                child: exercises.isEmpty
                    ? const Center(
                        child: Text('No exercises selected for this workout.'),
                      )
                    : _buildList(exercises),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton.icon(
                    key: const Key('startSessionButton'),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start session'),
                    onPressed: exercises.isEmpty ? null : _startSession,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The session-visible exercise list: the plan's exercises, minus the
  /// removed ones, optionally reordered by the user's explicit choice.
  List<PlannedExerciseSummary> _visibleExercises(PlanDetailSummary detail) {
    final base =
        detail.exercises.where((e) => !_removed.contains(e.plannedExerciseId));
    final order = _order;
    if (order == null) return base.toList();
    final byId = {
      for (final e in base) e.plannedExerciseId: e,
    };
    final ordered = <PlannedExerciseSummary>[];
    final remainingIds = byId.keys.toSet();
    for (final id in order) {
      final entry = byId[id];
      if (entry != null) {
        ordered.add(entry);
        remainingIds.remove(id);
      }
    }
    // Entries not explicitly ordered keep their plan order afterwards.
    ordered.addAll(
      detail.exercises.where((e) => remainingIds.contains(e.plannedExerciseId)),
    );
    return ordered;
  }

  Widget _buildList(List<PlannedExerciseSummary> exercises) {
    if (_reorderMode && exercises.length > 1) {
      return ReorderableListView.builder(
        buildDefaultDragHandles: false,
        itemCount: exercises.length,
        // onReorderItem never fires for custom ReorderableDragStartListener
        // handles in the leading slot (see docs/tasks/TASK-0012) — the
        // deprecated onReorder callback is the documented project workaround.
        // ignore: deprecated_member_use
        onReorder: _handleReorder,
        itemBuilder: (context, index) {
          final item = exercises[index];
          return SessionExerciseTile(
            key: Key('preStartReorderItem-${item.plannedExerciseId}'),
            exerciseName: item.exercise.name,
            trackingKind: item.exercise.trackingKind,
            setSummary: _setSummary(item),
            leading: ReorderableDragStartListener(
              key: Key('preStartReorderHandle-${item.plannedExerciseId}'),
              index: index,
              child: const Icon(Icons.drag_handle),
            ),
          );
        },
      );
    }
    return ListView.builder(
      key: const Key('preStartExerciseList'),
      itemCount: exercises.length,
      itemBuilder: (context, index) {
        final item = exercises[index];
        return SessionExerciseTile(
          key: Key('preStartItem-${item.plannedExerciseId}'),
          exerciseName: item.exercise.name,
          trackingKind: item.exercise.trackingKind,
          setSummary: _setSummary(item),
          trailing: IconButton(
            key: Key('preStartRemoveButton-${item.plannedExerciseId}'),
            tooltip: 'Remove for this workout',
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: () => _remove(item.plannedExerciseId),
          ),
        );
      },
    );
  }

  void _remove(String plannedExerciseId) {
    setState(() {
      _removed.add(plannedExerciseId);
      _order?.remove(plannedExerciseId);
    });
  }

  void _handleReorder(int oldIndex, int newIndex) {
    // ReorderableListView's [newIndex] is the insertion slot *after* the
    // moved item when dragging down — the standard correction.
    if (newIndex > oldIndex) newIndex -= 1;
    final ids = _currentOrderIds();
    final id = ids.removeAt(oldIndex);
    ids.insert(newIndex, id);
    setState(() => _order = ids);
  }

  List<String> _currentOrderIds() {
    final detail = ref.read(planDetailProvider(widget.planId)).value;
    if (detail == null) return const [];
    return _visibleExercises(detail)
        .map((e) => e.plannedExerciseId)
        .toList();
  }

  String _setSummary(PlannedExerciseSummary item) =>
      '${item.sets.length} set(s)';

  Future<void> _startSession() async {
    final controller = ref.read(sessionControllerProvider);
    final session = await controller.startSession(
      planId: widget.planId,
      removedPlannedExerciseIds: _removed,
      orderedPlannedExerciseIds: _order,
    );
    if (!mounted) return;
    // Replace this route so back from the in-workout screen does not return
    // to the (now obsolete) pre-start screen (ADR-0005).
    context.pushReplacement(sessionPath(session.id));
  }
}
