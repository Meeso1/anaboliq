import 'package:anaboliq/data/repositories/sessions_repository.dart'
    show LastPerformedSetValues;
import 'package:anaboliq/data/tables/exercises.dart';
import 'package:anaboliq/features/plans/models/planned_set_defaults.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pure unit tests for the new-set default derivation (TASK-0015 fixed
/// defaults, TASK-0016 last-performed mapping) — no database involved; the
/// repository lookup feeding [LastPerformedSetValues] is covered by the
/// seeded-session tests in `test/data/sessions_repository_test.dart`.
void main() {
  group('defaultPlannedSetInput (fixed fallback, TASK-0015)', () {
    test('reps + weight → 8 reps @ 0 kg', () {
      final input = defaultPlannedSetInput(TrackingKind.repsWeight);
      expect(input.reps, 8);
      expect(input.weight, 0);
      expect(input.durationSeconds, isNull);
      expect(input.distance, isNull);
    });

    test('time → 60 s', () {
      final input = defaultPlannedSetInput(TrackingKind.time);
      expect(input.durationSeconds, 60);
      expect(input.reps, isNull);
      expect(input.weight, isNull);
      expect(input.distance, isNull);
    });

    test('distance → 1000 m', () {
      final input = defaultPlannedSetInput(TrackingKind.distance);
      expect(input.distance, 1000);
      expect(input.reps, isNull);
      expect(input.weight, isNull);
      expect(input.durationSeconds, isNull);
    });
  });

  group('defaultPlannedSetInputFromHistory (TASK-0016)', () {
    test('no history (null) falls back to the fixed defaults', () {
      final repsInput = defaultPlannedSetInputFromHistory(
        TrackingKind.repsWeight,
        null,
      );
      expect(repsInput.reps, 8);
      expect(repsInput.weight, 0);
      expect(repsInput.durationSeconds, isNull);
      expect(repsInput.distance, isNull);

      final timeInput = defaultPlannedSetInputFromHistory(
        TrackingKind.time,
        null,
      );
      expect(timeInput.durationSeconds, 60);

      final distanceInput = defaultPlannedSetInputFromHistory(
        TrackingKind.distance,
        null,
      );
      expect(distanceInput.distance, 1000);
    });

    test('reps + weight maps only reps and weight', () {
      const history = LastPerformedSetValues(
        reps: 12,
        durationSeconds: 90,
        distance: 2000,
        weight: 72.5,
      );
      final input =
          defaultPlannedSetInputFromHistory(TrackingKind.repsWeight, history);
      expect(input.reps, 12);
      expect(input.weight, 72.5);
      expect(input.durationSeconds, isNull, reason: 'not part of the kind');
      expect(input.distance, isNull, reason: 'not part of the kind');
    });

    test('time maps only the duration', () {
      const history = LastPerformedSetValues(
        reps: 12,
        durationSeconds: 90,
        distance: 2000,
        weight: 72.5,
      );
      final input =
          defaultPlannedSetInputFromHistory(TrackingKind.time, history);
      expect(input.durationSeconds, 90);
      expect(input.reps, isNull);
      expect(input.weight, isNull);
      expect(input.distance, isNull);
    });

    test('distance maps only the distance', () {
      const history = LastPerformedSetValues(
        reps: 12,
        durationSeconds: 90,
        distance: 2000,
        weight: 72.5,
      );
      final input =
          defaultPlannedSetInputFromHistory(TrackingKind.distance, history);
      expect(input.distance, 2000);
      expect(input.reps, isNull);
      expect(input.weight, isNull);
      expect(input.durationSeconds, isNull);
    });
  });
}
