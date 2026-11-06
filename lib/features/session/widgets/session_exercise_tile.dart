import 'package:flutter/material.dart';

import '../../../data/tables/exercises.dart';
import '../../exercises/widgets/tracking_kind_label.dart';

/// A simple exercise row shared by the session screens (pre-start list):
/// name, tracking-kind label and a one-line set summary, plus optional
/// leading/trailing widgets (drag handle in reorder mode, remove button in
/// normal mode).
class SessionExerciseTile extends StatelessWidget {
  const SessionExerciseTile({
    super.key,
    required this.exerciseName,
    required this.trackingKind,
    required this.setSummary,
    this.leading,
    this.trailing,
  });

  final String exerciseName;
  final TrackingKind trackingKind;
  final String setSummary;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: leading ??
          Icon(
            Icons.fitness_center,
            color: Theme.of(context).colorScheme.primary,
          ),
      title: Text(exerciseName),
      subtitle: Text('${trackingKindLabel(trackingKind)} · $setSummary'),
      trailing: trailing,
    );
  }
}
