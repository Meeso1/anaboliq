import '../../../data/tables/exercises.dart';

/// Human-readable label for a [TrackingKind], shared by the create form, the
/// picker and (later) the plan and session screens (domain-glossary.md).
String trackingKindLabel(TrackingKind kind) {
  switch (kind) {
    case TrackingKind.repsWeight:
      return 'Reps + weight';
    case TrackingKind.time:
      return 'Time';
    case TrackingKind.distance:
      return 'Distance';
  }
}
