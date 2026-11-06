import 'package:flutter/material.dart';

import '../../../data/tables/exercises.dart';
import '../../../data/tables/performed_sets.dart';
import '../../exercises/widgets/tracking_kind_label.dart';
import '../models/session_models.dart';

/// One performed exercise in the in-workout screen: its title (with a done
/// checkmark once every set is resolved), its ordered set tiles and an
/// "Add set" action. The card is intentionally dumb — all intents are
/// forwarded to the callbacks the session screen provides.
class PerformedExerciseCard extends StatelessWidget {
  const PerformedExerciseCard({
    super.key,
    required this.exercise,
    required this.nowMillis,
    required this.enabled,
    this.leading,
    this.onMarkDone,
    this.onSkip,
    this.onEdit,
    this.onAddSet,
    this.onStartTimer,
    this.onClearTimer,
  });

  final PerformedExerciseSummary exercise;

  /// `DateTime.now().millisecondsSinceEpoch` of the frame — countdowns are
  /// recomputed from the persisted timestamps against it (ADR-0003).
  final int nowMillis;

  /// False while the session is finished (read-only) or in reorder mode.
  final bool enabled;

  /// Drag handle in reorder mode.
  final Widget? leading;

  /// Marks a set done — the session screen only wires this for the
  /// exercise's first pending set (one-by-one ordering rule).
  final void Function(String setId)? onMarkDone;
  final void Function(String setId)? onSkip;
  final void Function(PerformedExerciseSummary exercise, PerformedSetSummary set)?
      onEdit;
  final void Function(String performedExerciseId)? onAddSet;
  final void Function(PerformedExerciseSummary exercise, PerformedSetSummary set)?
      onStartTimer;
  final void Function(String setId)? onClearTimer;

  @override
  Widget build(BuildContext context) {
    final firstPending = exercise.firstPendingSet;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (leading != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: leading!,
                  ),
                Expanded(
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(exercise.exercise.name),
                    subtitle: Text(
                      '${trackingKindLabel(exercise.exercise.trackingKind)} · '
                      '${exercise.sets.length} set(s)',
                    ),
                  ),
                ),
                if (exercise.isResolved)
                  Icon(
                    Icons.check_circle,
                    key: Key(
                      'exerciseResolvedIcon-${exercise.performedExerciseId}',
                    ),
                    color: Colors.green,
                  )
                else
                  Text('${_doneCount()}/${exercise.sets.length} done'),
              ],
            ),
            ...exercise.sets.map((set) => _PerformedSetTile(
                  exercise: exercise,
                  set: set,
                  isFirstPending: set.id == firstPending?.id,
                  nowMillis: nowMillis,
                  enabled: enabled,
                  onMarkDone: onMarkDone,
                  onSkip: onSkip,
                  onEdit: onEdit,
                  onStartTimer: onStartTimer,
                  onClearTimer: onClearTimer,
                )),
            if (enabled)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: Key('addSetButton-${exercise.performedExerciseId}'),
                  onPressed: () => onAddSet?.call(exercise.performedExerciseId),
                  icon: const Icon(Icons.add),
                  label: const Text('Add set'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  int _doneCount() =>
      exercise.sets.where((s) => s.status == PerformedSetStatus.done).length;
}

/// One performed set row: planned target values, the logged actual values
/// (once edited), a status chip, and the per-set actions — mark done (only
/// wired for the first pending set), skip, edit, and the countdown controls
/// for time-based exercises.
class _PerformedSetTile extends StatelessWidget {
  const _PerformedSetTile({
    required this.exercise,
    required this.set,
    required this.isFirstPending,
    required this.nowMillis,
    required this.enabled,
    required this.onMarkDone,
    required this.onSkip,
    required this.onEdit,
    required this.onStartTimer,
    required this.onClearTimer,
  });

  final PerformedExerciseSummary exercise;
  final PerformedSetSummary set;
  final bool isFirstPending;
  final int nowMillis;
  final bool enabled;
  final void Function(String setId)? onMarkDone;
  final void Function(String setId)? onSkip;
  final void Function(PerformedExerciseSummary exercise, PerformedSetSummary set)?
      onEdit;
  final void Function(PerformedExerciseSummary exercise, PerformedSetSummary set)?
      onStartTimer;
  final void Function(String setId)? onClearTimer;

  @override
  Widget build(BuildContext context) {
    final kind = exercise.exercise.trackingKind;
    final runningTimer =
        set.isTimerRunning(nowMillis) && set.status == PerformedSetStatus.pending;
    final expired = set.timerEndsAt != null &&
        set.timerEndsAt! <= nowMillis &&
        set.status == PerformedSetStatus.pending;

    return Container(
      key: Key('performedSetRow-${set.id}'),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Set ${set.position + 1}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const Spacer(),
              _statusChip(context),
              IconButton(
                key: Key('setEditButton-${set.id}'),
                tooltip: 'Edit actual values',
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: enabled ? () => onEdit?.call(exercise, set) : null,
              ),
              if (enabled && set.status == PerformedSetStatus.pending)
                IconButton(
                  key: Key('setSkipButton-${set.id}'),
                  tooltip: 'Skip set',
                  icon: const Icon(Icons.block_outlined, size: 20),
                  onPressed: () => onSkip?.call(set.id),
                ),
            ],
          ),
          Text(
            _valuesLabel(kind),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (runningTimer || expired)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 16,
                    color: expired ? Colors.orange : Colors.blue,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    expired
                        ? "Time's up"
                        : '${_formatCountdown(set.remainingMillis(nowMillis)!)} remaining',
                    key: Key('setCountdown-${set.id}'),
                    style: TextStyle(
                      color: expired ? Colors.orange : Colors.blue,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    key: Key('setClearTimerButton-${set.id}'),
                    onPressed: enabled ? () => onClearTimer?.call(set.id) : null,
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          if (enabled &&
              isFirstPending &&
              kind == TrackingKind.time &&
              set.plannedDurationSeconds != null &&
              !runningTimer)
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                key: Key('setStartTimerButton-${set.id}'),
                onPressed: () => onStartTimer?.call(exercise, set),
                icon: const Icon(Icons.timer_outlined),
                label: Text('Start timer (${set.plannedDurationSeconds}s)'),
              ),
            ),
          if (enabled && isFirstPending)
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                key: Key('setDoneButton-${set.id}'),
                onPressed: () => onMarkDone?.call(set.id),
                child: const Text('Done'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _statusChip(BuildContext context) {
    return switch (set.status) {
      PerformedSetStatus.done => const Chip(
          label: Text('Done'),
          avatar: Icon(Icons.check_circle, size: 16, color: Colors.green),
          visualDensity: VisualDensity.compact,
        ),
      PerformedSetStatus.skipped => Chip(
          label: const Text('Skipped'),
          visualDensity: VisualDensity.compact,
          backgroundColor:
              Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      PerformedSetStatus.pending => Chip(
          label: const Text('Pending'),
          visualDensity: VisualDensity.compact,
          backgroundColor:
              Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
    };
  }

  /// Planned target values plus the logged actual values once edited,
  /// e.g. `planned 8 @ 60 kg · done 7 @ 62.5 kg`.
  String _valuesLabel(TrackingKind kind) {
    final planned = _plannedLabel(kind);
    final actual = _actualLabel(kind);
    return actual == null ? planned : '$planned · logged $actual';
  }

  String _plannedLabel(TrackingKind kind) {
    switch (kind) {
      case TrackingKind.repsWeight:
        final reps = set.plannedReps;
        final weight = set.plannedWeight;
        return 'planned ${reps ?? '–'}${weight != null ? ' @ ${_fmt(weight)} kg' : ''}';
      case TrackingKind.time:
        return 'planned ${set.plannedDurationSeconds ?? '–'} s';
      case TrackingKind.distance:
        return 'planned ${set.plannedDistance != null ? '${_fmt(set.plannedDistance!)} m' : '–'}';
    }
  }

  String? _actualLabel(TrackingKind kind) {
    switch (kind) {
      case TrackingKind.repsWeight:
        final reps = set.actualReps;
        final weight = set.actualWeight;
        if (reps == null && weight == null) return null;
        return '${reps ?? '–'}${weight != null ? ' @ ${_fmt(weight)} kg' : ''}';
      case TrackingKind.time:
        return set.actualDurationSeconds == null
            ? null
            : '${set.actualDurationSeconds} s';
      case TrackingKind.distance:
        return set.actualDistance == null
            ? null
            : '${_fmt(set.actualDistance!)} m';
    }
  }

  String _fmt(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toString();

  String _formatCountdown(int millis) {
    final totalSeconds = (millis / 1000).ceil();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}
