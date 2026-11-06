import 'package:flutter/material.dart';

import '../../../data/tables/exercises.dart';
import '../../exercises/widgets/tracking_kind_label.dart';
import '../models/plan_detail.dart';

/// One planned-exercise row in the selected plan's exercise list.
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
      subtitle: Text(
        '${trackingKindLabel(item.exercise.trackingKind)} · ${_setSummary()}',
      ),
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

  /// Short one-line summary of the planned sets, e.g. `3 sets · 10 reps @ 60`
  /// (reps + weight), `2 sets · 45 s` (time) or `1 set · 5 m` (distance).
  /// Units are fixed for now (kg/m); a proper unit system comes with the
  /// session/history work.
  String _setSummary() {
    final count = item.sets.length;
    final countLabel = '$count ${count == 1 ? 'set' : 'sets'}';
    if (item.sets.isEmpty) return countLabel;
    final first = item.sets.first;
    final detail = switch (item.exercise.trackingKind) {
      TrackingKind.repsWeight => [
          if (first.reps != null) '${first.reps} reps',
          if (first.weight != null) '${_formatValue(first.weight!)} kg',
        ].join(' @ '),
      TrackingKind.time => first.durationSeconds == null
          ? ''
          : '${first.durationSeconds} s',
      TrackingKind.distance =>
        first.distance == null ? '' : '${_formatValue(first.distance!)} m',
    };
    return detail.isEmpty ? countLabel : '$countLabel · $detail';
  }

  String _formatValue(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';
}
