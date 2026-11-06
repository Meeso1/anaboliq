import 'package:flutter/material.dart';

import '../models/plan_detail.dart';

/// One planned-exercise row in the selected plan's exercise list.
///
/// Per TASK-0014 the tile is a compact summary: only the exercise name and
/// the number of planned sets (e.g. "Bench press · 3 sets") — no
/// tracking-kind label and no per-set values. The full set configuration
/// stays one tap away in the set editor sheet.
///
/// Tapping the row (or the edit button) opens the set editor; the delete
/// button asks for confirmation. In the explicit exercise reorder mode the
/// tile shows a drag handle ([leading]) instead of the action buttons, so
/// reordering cannot be mixed up with editing or deleting.
class PlannedExerciseTile extends StatelessWidget {
  const PlannedExerciseTile({
    super.key,
    required this.item,
    this.onEdit,
    this.onDelete,
    this.leading,
  });

  final PlannedExerciseSummary item;

  /// Opens the set editor. Null in reorder mode (actions hidden there).
  final VoidCallback? onEdit;

  /// Asks for confirmation, then soft-deletes. Null in reorder mode.
  final VoidCallback? onDelete;

  /// Optional leading widget — the drag handle in reorder mode.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final showActions = onEdit != null || onDelete != null;
    return ListTile(
      key: Key('plannedExerciseTile-${item.plannedExerciseId}'),
      onTap: onEdit,
      leading: leading ??
          (item.exercise.color == null
              ? const Icon(Icons.fitness_center)
              : CircleAvatar(
                  radius: 14,
                  backgroundColor: Color(item.exercise.color!),
                )),
      title: Text(item.exercise.name),
      subtitle: Text(_setCountLabel()),
      trailing: showActions
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onEdit != null)
                  IconButton(
                    key: Key('plannedExerciseEditButton-'
                        '${item.plannedExerciseId}'),
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit sets',
                    onPressed: onEdit,
                  ),
                if (onDelete != null)
                  IconButton(
                    key: Key('plannedExerciseDeleteButton-'
                        '${item.plannedExerciseId}'),
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Remove from plan',
                    onPressed: onDelete,
                  ),
              ],
            )
          : null,
    );
  }

  /// `"3 sets"` / `"1 set"` — the tile's only set information (TASK-0014).
  /// The per-set target values live in the set editor sheet.
  String _setCountLabel() {
    final count = item.sets.length;
    return '$count ${count == 1 ? 'set' : 'sets'}';
  }
}
