import 'package:flutter/material.dart';

import '../../../data/tables/exercises.dart' show TrackingKind;
import '../../../data/tables/performed_sets.dart' show PerformedSetStatus;
import '../../session/models/session_models.dart';

/// Shared rendering of one performed set's planned/actual value label and
/// resolution-status chip (TASK-0013): consumed identically by the
/// interactive in-workout card
/// (`features/session/widgets/performed_exercise_card.dart`) and the
/// read-only history detail card
/// (`features/history/widgets/session_detail_exercise_card.dart`) so the
/// two views cannot drift apart when the value format changes (e.g. units).
///
/// Pure, dumb rendering per ADR-0004 — no state, no providers, no database
/// access. The interactive vs read-only differences (tap handlers, Done and
/// Skip buttons, countdown controls) stay in the feature cards themselves.

/// The set's resolution status as a compact chip: Done (green check),
/// Skipped, or Pending (grey).
class PerformedSetStatusChip extends StatelessWidget {
  const PerformedSetStatusChip({super.key, required this.status});

  final PerformedSetStatus status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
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
}

/// Planned target values plus the logged actual values once edited, e.g.
/// `planned 8 @ 60 kg · logged 7 @ 62.5 kg` (`… s` for time-based,
/// `… m` for distance-based sets).
String performedSetValueLabel(PerformedSetSummary set, TrackingKind kind) {
  final planned = _plannedLabel(set, kind);
  final actual = _actualLabel(set, kind);
  return actual == null ? planned : '$planned · logged $actual';
}

String _plannedLabel(PerformedSetSummary set, TrackingKind kind) {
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

String? _actualLabel(PerformedSetSummary set, TrackingKind kind) {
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

/// `60`, `62.5` — no trailing `.0` for whole kilograms/metres.
String _fmt(double value) =>
    value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toString();
