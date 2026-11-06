import 'package:flutter/material.dart';

import '../../../data/tables/exercises.dart' show TrackingKind;
import '../../../data/tables/performed_sets.dart' show PerformedSetStatus;
import '../../exercises/widgets/tracking_kind_label.dart';
import '../../session/models/session_models.dart';

/// Read-only rendering of one performed exercise inside the history session
/// detail: its name and tracking kind, and every set with its planned vs
/// actual values and done/skipped/pending status
/// (docs/specs/session-history.md).
///
/// History is read-only — no edit/done/skip/add actions here; a running
/// session is worked on in the in-workout screen (`/session/:id`). The
/// value formatting mirrors the in-workout card so both views read the same.
class SessionDetailExerciseCard extends StatelessWidget {
  const SessionDetailExerciseCard({super.key, required this.exercise});

  final PerformedExerciseSummary exercise;

  @override
  Widget build(BuildContext context) {
    final kind = exercise.exercise.trackingKind;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(exercise.exercise.name),
              subtitle: Text(
                '${trackingKindLabel(kind)} · '
                '${exercise.sets.length} set(s)',
              ),
            ),
            ...exercise.sets.map(
              (set) => _ReadOnlySetTile(set: set, kind: kind),
            ),
          ],
        ),
      ),
    );
  }
}

/// One set row of the read-only detail: position, status chip, and the
/// planned/actual value label.
class _ReadOnlySetTile extends StatelessWidget {
  const _ReadOnlySetTile({required this.set, required this.kind});

  final PerformedSetSummary set;
  final TrackingKind kind;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('historyDetailSet-${set.id}'),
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
            ],
          ),
          Text(
            _valuesLabel(),
            style: Theme.of(context).textTheme.bodySmall,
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
  /// e.g. `planned 8 @ 60 kg · logged 7 @ 62.5 kg`.
  String _valuesLabel() {
    final planned = _plannedLabel();
    final actual = _actualLabel();
    return actual == null ? planned : '$planned · logged $actual';
  }

  String _plannedLabel() {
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

  String? _actualLabel() {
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
      value == value.roundToDouble()
          ? value.toStringAsFixed(0)
          : value.toString();
}
