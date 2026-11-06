import 'package:flutter/material.dart';

import '../models/plan_detail.dart';
import 'planned_exercise_tile.dart';

/// Vertical drag-reorder list of a plan's exercises, shown while the exercise
/// reorder mode is active (explicit mode — docs/specs/workout-plans.md).
/// Outside this mode the exercise list is a plain, non-reorderable list.
class PlannedExerciseReorderList extends StatelessWidget {
  const PlannedExerciseReorderList({
    super.key,
    required this.exercises,
    required this.onReorder,
  });

  final List<PlannedExerciseSummary> exercises;
  final ValueChanged<List<String>> onReorder;

  void _handleReorder(int oldIndex, int newIndex) {
    // ReorderableListView's [newIndex] is the insertion slot *after* the
    // moved item when dragging down — convert it to the actual target index
    // (standard correction).
    if (newIndex > oldIndex) newIndex -= 1;
    final ids = exercises.map((e) => e.plannedExerciseId).toList();
    final id = ids.removeAt(oldIndex);
    ids.insert(newIndex, id);
    onReorder(ids);
  }

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: exercises.length,
      // `onReorderItem` (the replacement for the deprecated `onReorder`)
      // never fires for drags started from a custom
      // [ReorderableDragStartListener] handle in this Flutter version —
      // verified by an isolation test, so the deprecated callback is the
      // working API here.
      // ignore: deprecated_member_use
      onReorder: _handleReorder,
      itemBuilder: (context, index) {
        final item = exercises[index];
        return PlannedExerciseTile(
          key: Key('plannedExerciseReorderItem-${item.plannedExerciseId}'),
          item: item,
          leading: ReorderableDragStartListener(
            key: Key('plannedExerciseReorderHandle-${item.plannedExerciseId}'),
            index: index,
            child: const Icon(Icons.drag_handle),
          ),
        );
      },
    );
  }
}
