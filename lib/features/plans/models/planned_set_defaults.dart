import '../../../data/repositories/plans_repository.dart' show PlannedSetInput;
import '../../../data/tables/exercises.dart';

/// Default target values a **newly created** planned set starts with, per
/// tracking kind (TASK-0015 minor decision):
///
/// - reps + weight → 8 reps @ 0 kg (0 kg = bodyweight / not yet specified)
/// - time → 60 s
/// - distance → 1000 m
///
/// **Single source of new-set defaults (TASK-0016 prep):** this function is
/// the one place where defaults for a new planned set are computed. TASK-0016
/// ("derive defaults from past sessions") will replace its body with a
/// last-performed-values lookup — callers keep the same signature.
PlannedSetInput defaultPlannedSetInput(TrackingKind trackingKind) {
  return switch (trackingKind) {
    TrackingKind.repsWeight => const PlannedSetInput(reps: 8, weight: 0),
    TrackingKind.time => const PlannedSetInput(durationSeconds: 60),
    TrackingKind.distance => const PlannedSetInput(distance: 1000),
  };
}
