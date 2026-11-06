import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/tables/exercises.dart';
import '../../../data/tables/performed_sets.dart';
import '../../exercises/widgets/tracking_kind_label.dart';
import '../../shared/widgets/performed_set_label.dart';
import '../models/session_models.dart';

/// One page of the in-workout pager (TASK-0020): a single performed exercise
/// with its ordered set rows and an "Add set" action. Each set row carries
/// **inline editable** actual-value fields for the exercise's tracking kind —
/// the separate edit bottom sheet
/// (`performed_set_edit_sheet.dart`) was removed with the pager redesign;
/// values are edited directly on the row, before and after the set is marked
/// done (docs/specs/workout-session.md).
///
/// Dumb renderer per ADR-0004: state is rendered, intents are forwarded to
/// the callbacks the session screen provides. The countdown display for
/// time-based sets is recomputed from the set's persisted timer timestamps
/// against [nowMillis] on every rebuild (ADR-0003).
class PerformedExercisePage extends StatelessWidget {
  const PerformedExercisePage({
    super.key,
    required this.exercise,
    required this.nowMillis,
    required this.enabled,
    this.onAddSet,
    this.onStartTimer,
    this.onClearTimer,
    this.onUpdateSetValues,
  });

  final PerformedExerciseSummary exercise;

  /// `DateTime.now().millisecondsSinceEpoch` of the frame — countdowns are
  /// recomputed from the persisted timestamps against it (ADR-0003).
  final int nowMillis;

  /// False while the session is finished (read-only) or in reorder mode.
  final bool enabled;

  final void Function(String performedExerciseId)? onAddSet;
  final void Function(
    PerformedExerciseSummary exercise,
    PerformedSetSummary set,
  )?
  onStartTimer;
  final void Function(String setId)? onClearTimer;

  /// Inline value edit: writes one dimension of a set's actual values. The
  /// caller passes exactly one named argument (the edited field); `null`
  /// arguments are simply not forwarded (the controller treats them as
  /// "leave unchanged").
  final Future<void> Function(
    String setId, {
    int? actualReps,
    int? actualDurationSeconds,
    double? actualDistance,
    double? actualWeight,
  })?
  onUpdateSetValues;

  @override
  Widget build(BuildContext context) {
    final firstPending = exercise.firstPendingSet;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      children: [
        _PageHeader(exercise: exercise),
        ...exercise.sets.map(
          (set) => _PerformedSetRow(
            key: Key('performedSetRow-${set.id}'),
            exercise: exercise,
            set: set,
            isFirstPending: set.id == firstPending?.id,
            nowMillis: nowMillis,
            enabled: enabled,
            onStartTimer: onStartTimer,
            onClearTimer: onClearTimer,
            onUpdateSetValues: onUpdateSetValues,
          ),
        ),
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
    );
  }
}

/// Title row of one exercise page: name, tracking kind and set count, with a
/// done checkmark once every set is resolved.
class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.exercise});

  final PerformedExerciseSummary exercise;

  @override
  Widget build(BuildContext context) {
    final kind = exercise.exercise.trackingKind;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(
        exercise.exercise.name,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      subtitle: Text(
        '${trackingKindLabel(kind)} · ${exercise.sets.length} set(s)',
      ),
      trailing: exercise.isResolved
          ? Icon(
              Icons.check_circle,
              key: Key('exerciseResolvedIcon-${exercise.performedExerciseId}'),
              color: Colors.green,
            )
          : null,
    );
  }
}

/// One performed set row of the in-workout page: planned target values (the
/// shared planned/actual rendering, TASK-0013), a status chip, and the set's
/// actual values as **inline input fields** (editable before and after the
/// set is done), plus the countdown controls for time-based exercises.
///
/// Stateful because the text editing controllers must survive the per-second
/// ticker and stream re-emissions without being re-seeded — every keystroke
/// is persisted immediately, so the stored values stay in sync with what the
/// user sees.
class _PerformedSetRow extends StatefulWidget {
  const _PerformedSetRow({
    super.key,
    required this.exercise,
    required this.set,
    required this.isFirstPending,
    required this.nowMillis,
    required this.enabled,
    required this.onStartTimer,
    required this.onClearTimer,
    required this.onUpdateSetValues,
  });

  final PerformedExerciseSummary exercise;
  final PerformedSetSummary set;

  /// True for the exercise's first pending set — the only row that offers
  /// the countdown start (one-by-one ordering rule).
  final bool isFirstPending;
  final int nowMillis;
  final bool enabled;
  final void Function(
    PerformedExerciseSummary exercise,
    PerformedSetSummary set,
  )?
  onStartTimer;
  final void Function(String setId)? onClearTimer;
  final Future<void> Function(
    String setId, {
    int? actualReps,
    int? actualDurationSeconds,
    double? actualDistance,
    double? actualWeight,
  })?
  onUpdateSetValues;

  @override
  State<_PerformedSetRow> createState() => _PerformedSetRowState();
}

class _PerformedSetRowState extends State<_PerformedSetRow> {
  late final TextEditingController _reps;
  late final TextEditingController _weight;
  late final TextEditingController _duration;
  late final TextEditingController _distance;

  @override
  void initState() {
    super.initState();
    // Seeded once from the logged actual values, falling back to the set's
    // planned target when nothing was logged yet. Deliberately NOT re-synced
    // on every stream emission: each keystroke persists immediately, so
    // re-seeding would clobber in-progress typing and jump the cursor.
    final set = widget.set;
    _reps = TextEditingController(
      text: _intText(set.actualReps ?? set.plannedReps),
    );
    _weight = TextEditingController(
      text: _doubleText(set.actualWeight ?? set.plannedWeight),
    );
    _duration = TextEditingController(
      text: _intText(set.actualDurationSeconds ?? set.plannedDurationSeconds),
    );
    _distance = TextEditingController(
      text: _doubleText(set.actualDistance ?? set.plannedDistance),
    );
  }

  @override
  void dispose() {
    _reps.dispose();
    _weight.dispose();
    _duration.dispose();
    _distance.dispose();
    super.dispose();
  }

  // -- inline edit intents (one field writes one dimension) ------------------

  void _onRepsChanged(String text) {
    final parsed = _parseInt(text);
    if (parsed == null) return; // empty/partial input keeps the stored value
    widget.onUpdateSetValues?.call(widget.set.id, actualReps: parsed);
  }

  void _onWeightChanged(String text) {
    final parsed = _parseDouble(text);
    if (parsed == null) return;
    widget.onUpdateSetValues?.call(widget.set.id, actualWeight: parsed);
  }

  void _onDurationChanged(String text) {
    final parsed = _parseInt(text);
    if (parsed == null) return;
    widget.onUpdateSetValues?.call(
      widget.set.id,
      actualDurationSeconds: parsed,
    );
  }

  void _onDistanceChanged(String text) {
    final parsed = _parseDouble(text);
    if (parsed == null) return;
    widget.onUpdateSetValues?.call(widget.set.id, actualDistance: parsed);
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.exercise.exercise.trackingKind;
    final set = widget.set;
    final runningTimer =
        set.isTimerRunning(widget.nowMillis) &&
        set.status == PerformedSetStatus.pending;
    final expired =
        set.timerEndsAt != null &&
        set.timerEndsAt! <= widget.nowMillis &&
        set.status == PerformedSetStatus.pending;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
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
              PerformedSetStatusChip(status: set.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            performedSetValueLabel(set, kind),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          switch (kind) {
            TrackingKind.repsWeight => Row(
              children: [
                Expanded(
                  child: TextField(
                    key: Key('setRepsField-${set.id}'),
                    controller: _reps,
                    enabled: widget.enabled,
                    decoration: const InputDecoration(
                      labelText: 'Reps',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(),
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: _onRepsChanged,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: Key('setWeightField-${set.id}'),
                    controller: _weight,
                    enabled: widget.enabled,
                    decoration: const InputDecoration(
                      labelText: 'Weight (kg)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    onChanged: _onWeightChanged,
                  ),
                ),
              ],
            ),
            TrackingKind.time => TextField(
              key: Key('setDurationField-${set.id}'),
              controller: _duration,
              enabled: widget.enabled,
              decoration: const InputDecoration(
                labelText: 'Duration (s)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              keyboardType: const TextInputType.numberWithOptions(),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: _onDurationChanged,
            ),
            TrackingKind.distance => TextField(
              key: Key('setDistanceField-${set.id}'),
              controller: _distance,
              enabled: widget.enabled,
              decoration: const InputDecoration(
                labelText: 'Distance (m)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              onChanged: _onDistanceChanged,
            ),
          },
          if (runningTimer || expired)
            Padding(
              padding: const EdgeInsets.only(top: 8),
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
                        : '${_formatCountdown(set.remainingMillis(widget.nowMillis)!)} remaining',
                    key: Key('setCountdown-${set.id}'),
                    style: TextStyle(
                      color: expired ? Colors.orange : Colors.blue,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    key: Key('setClearTimerButton-${set.id}'),
                    onPressed: widget.enabled
                        ? () => widget.onClearTimer?.call(set.id)
                        : null,
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          if (widget.enabled &&
              widget.isFirstPending &&
              kind == TrackingKind.time &&
              set.plannedDurationSeconds != null &&
              !runningTimer)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.tonalIcon(
                key: Key('setStartTimerButton-${set.id}'),
                onPressed: () =>
                    widget.onStartTimer?.call(widget.exercise, set),
                icon: const Icon(Icons.timer_outlined),
                label: Text('Start timer (${set.plannedDurationSeconds}s)'),
              ),
            ),
        ],
      ),
    );
  }

  String _formatCountdown(int millis) {
    final totalSeconds = (millis / 1000).ceil();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

String _intText(int? value) => value?.toString() ?? '';

String _doubleText(double? value) {
  if (value == null) return '';
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();
}

int? _parseInt(String text) => int.tryParse(text.trim());

double? _parseDouble(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));
