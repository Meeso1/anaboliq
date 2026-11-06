import 'package:flutter/material.dart';

import '../../../data/tables/exercises.dart' show TrackingKind;
import '../../exercises/widgets/tracking_kind_label.dart';
import '../../session/models/session_models.dart';
import '../../shared/widgets/performed_set_label.dart';

/// Read-only rendering of one performed exercise inside the history session
/// detail: its name and tracking kind, and every set with its planned vs
/// actual values and done/skipped/pending status
/// (docs/specs/session-history.md).
///
/// History is read-only — no edit/done/skip/add actions here; a running
/// session is worked on in the in-workout screen (`/session/:id`). The
/// value formatting is the shared performed-set rendering
/// (`features/shared/widgets/performed_set_label.dart`, TASK-0013) so both
/// views read the same.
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
              PerformedSetStatusChip(status: set.status),
            ],
          ),
          Text(
            performedSetValueLabel(set, kind),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
