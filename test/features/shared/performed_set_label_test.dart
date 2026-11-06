import 'package:anaboliq/data/tables/exercises.dart';
import 'package:anaboliq/data/tables/performed_sets.dart';
import 'package:anaboliq/features/session/models/session_models.dart';
import 'package:anaboliq/features/shared/widgets/performed_set_label.dart';
import 'package:flutter_test/flutter_test.dart';

/// Unit tests for the shared performed-set value label (TASK-0013) — the
/// single source of truth for how the in-workout card and the read-only
/// history detail card render a set's planned/actual values, so the two
/// views cannot drift apart. The status chip itself stays covered by the
/// session and history card widget tests.
void main() {
  PerformedSetSummary summary({
    int? plannedReps,
    double? plannedWeight,
    int? plannedDurationSeconds,
    double? plannedDistance,
    int? actualReps,
    double? actualWeight,
    int? actualDurationSeconds,
    double? actualDistance,
  }) =>
      PerformedSetSummary(
        id: 'set',
        position: 0,
        status: PerformedSetStatus.done,
        plannedReps: plannedReps,
        plannedWeight: plannedWeight,
        plannedDurationSeconds: plannedDurationSeconds,
        plannedDistance: plannedDistance,
        actualReps: actualReps,
        actualWeight: actualWeight,
        actualDurationSeconds: actualDurationSeconds,
        actualDistance: actualDistance,
      );

  test('repsWeight renders planned and logged values', () {
    expect(
      performedSetValueLabel(
        summary(
          plannedReps: 8,
          plannedWeight: 60,
          actualReps: 7,
          actualWeight: 62.5,
        ),
        TrackingKind.repsWeight,
      ),
      'planned 8 @ 60 kg · logged 7 @ 62.5 kg',
    );
  });

  test('repsWeight omits the logged part when nothing was logged', () {
    expect(
      performedSetValueLabel(
        summary(plannedReps: 8, plannedWeight: 60),
        TrackingKind.repsWeight,
      ),
      'planned 8 @ 60 kg',
    );
  });

  test('repsWeight renders missing values as an en dash', () {
    expect(
      performedSetValueLabel(
        summary(plannedWeight: 60),
        TrackingKind.repsWeight,
      ),
      'planned – @ 60 kg',
    );
    expect(
      performedSetValueLabel(
        summary(plannedReps: 8),
        TrackingKind.repsWeight,
      ),
      'planned 8',
    );
  });

  test('time renders seconds', () {
    expect(
      performedSetValueLabel(
        summary(plannedDurationSeconds: 60),
        TrackingKind.time,
      ),
      'planned 60 s',
    );
    expect(
      performedSetValueLabel(
        summary(
          plannedDurationSeconds: 60,
          actualDurationSeconds: 45,
        ),
        TrackingKind.time,
      ),
      'planned 60 s · logged 45 s',
    );
  });

  test('distance renders metres, whole numbers without decimals', () {
    expect(
      performedSetValueLabel(
        summary(plannedDistance: 5.2),
        TrackingKind.distance,
      ),
      'planned 5.2 m',
    );
    expect(
      performedSetValueLabel(
        summary(plannedDistance: 5, actualDistance: 4.8),
        TrackingKind.distance,
      ),
      'planned 5 m · logged 4.8 m',
    );
    expect(
      performedSetValueLabel(summary(), TrackingKind.distance),
      'planned –',
    );
  });
}
