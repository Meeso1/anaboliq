import '../../../data/repositories/plans_repository.dart' show PlannedSetInput;
import '../../../data/repositories/sessions_repository.dart'
    show LastPerformedSetValues;
import '../../../data/tables/exercises.dart';

/// Fixed default target values a **newly created** planned set starts with,
/// per tracking kind (TASK-0015 minor decision):
///
/// - reps + weight → 8 reps @ 0 kg (0 kg = bodyweight / not yet specified)
/// - time → 60 s
/// - distance → 1000 m
///
/// Pure and synchronous; used directly when an exercise has no history and
/// as the fallback inside [defaultPlannedSetInputFromHistory] (TASK-0016).
PlannedSetInput defaultPlannedSetInput(TrackingKind trackingKind) {
  return switch (trackingKind) {
    TrackingKind.repsWeight => const PlannedSetInput(reps: 8, weight: 0),
    TrackingKind.time => const PlannedSetInput(durationSeconds: 60),
    TrackingKind.distance => const PlannedSetInput(distance: 1000),
  };
}

/// History-aware default values for a new planned set (TASK-0016): maps the
/// last performed values of the exercise — resolved by the sessions
/// repository's `getLatestPerformedValues`, passed in as [lastPerformed] —
/// onto the [PlannedSetInput] fields of [trackingKind]. Only the columns of
/// the tracking kind are carried over, mirroring [defaultPlannedSetInput].
///
/// `lastPerformed == null` (no session with a done set of the exercise yet)
/// falls back to the fixed TASK-0015 defaults. Pure and synchronous so tests
/// can exercise the mapping without a database; the repository lookup itself
/// is wired up by `PlansController.defaultPlannedSetInputFor`.
PlannedSetInput defaultPlannedSetInputFromHistory(
  TrackingKind trackingKind,
  LastPerformedSetValues? lastPerformed,
) {
  if (lastPerformed == null) return defaultPlannedSetInput(trackingKind);
  return switch (trackingKind) {
    TrackingKind.repsWeight => PlannedSetInput(
        reps: lastPerformed.reps,
        weight: lastPerformed.weight,
      ),
    TrackingKind.time => PlannedSetInput(
        durationSeconds: lastPerformed.durationSeconds,
      ),
    TrackingKind.distance => PlannedSetInput(distance: lastPerformed.distance),
  };
}
