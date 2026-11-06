import 'package:anaboliq/data/tables/exercises.dart';
import 'package:anaboliq/data/tables/performed_sets.dart';
import 'package:anaboliq/data/tables/sessions.dart';
import 'package:anaboliq/features/exercises/models/exercise_summary.dart';
import 'package:anaboliq/features/session/models/session_models.dart';
import 'package:anaboliq/features/session/providers/workout_notification_sync.dart';
import 'package:anaboliq/services/workout_timer_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Unit tests for [WorkoutNotificationSync] (TASK-0019): the content pushed
/// to the native foreground-service notification — total elapsed time,
/// done/total exercises, the current exercise, and the countdown
/// substitution while a set timer is armed — plus the dedup/throttle
/// behavior and the native re-arm from the persisted timestamps.
void main() {
  const startedAt = 1_000_000_000;
  late FakeWorkoutTimerService timer;
  late WorkoutNotificationSync sync;

  setUp(() {
    timer = FakeWorkoutTimerService();
    sync = WorkoutNotificationSync(workoutTimer: timer);
  });

  /// A pending/resolved set; optional timer bookkeeping for armed tests.
  PerformedSetSummary setRow(
    String id, {
    PerformedSetStatus status = PerformedSetStatus.pending,
    int? timerStartedAt,
    int? timerEndsAt,
    int position = 0,
  }) => PerformedSetSummary(
    id: id,
    position: position,
    status: status,
    timerStartedAt: timerStartedAt,
    timerEndsAt: timerEndsAt,
  );

  PerformedExerciseSummary exercise(
    String name, {
    required List<PerformedSetSummary> sets,
  }) => PerformedExerciseSummary(
    performedExerciseId: 'pe-$name',
    position: 0,
    exercise: ExerciseSummary(
      id: 'ex-$name',
      name: name,
      trackingKind: TrackingKind.repsWeight,
    ),
    sets: sets,
  );

  SessionDetailSummary session(
    List<PerformedExerciseSummary> exercises, {
    SessionStatus status = SessionStatus.running,
  }) => SessionDetailSummary(
    session: SessionSummary(
      id: 's1',
      planId: 'p1',
      planName: 'Push day',
      status: status,
      startedAt: startedAt,
    ),
    exercises: exercises,
  );

  /// One fully done exercise and two pending ones (3 exercises total).
  SessionDetailSummary threeExerciseSession() => session([
    exercise('Bench press', sets: [
      setRow('b1', status: PerformedSetStatus.done),
      setRow('b2', status: PerformedSetStatus.done, position: 1),
    ]),
    exercise('Row', sets: [setRow('r1')]),
    exercise('Squat', sets: [setRow('s1')]),
  ]);

  test('first update pushes elapsed, done/total and the current page '
      'exercise', () {
    sync.update(threeExerciseSession(), page: 1, nowMillis: startedAt + 90000);

    expect(timer.updates, hasLength(1));
    final update = timer.lastUpdate!;
    expect(update.elapsedMillis, 90000);
    expect(update.doneExercises, 1); // the fully done bench press
    expect(update.totalExercises, 3);
    expect(update.currentExercise, 'Row'); // the current pager page
    expect(update.timerArmed, isFalse);
    expect(update.timerRemainingMillis, 0);
    expect(timer.calls, hasLength(1));
    expect(timer.calls.single, contains('updateSession('));
  });

  test('identical content is not re-pushed; an advancing second is', () {
    final detail = threeExerciseSession();
    sync.update(detail, page: 0, nowMillis: startedAt + 5000);
    sync.update(detail, page: 0, nowMillis: startedAt + 5000);
    expect(timer.updates, hasLength(1)); // deduped (~1/s throttle)

    sync.update(detail, page: 0, nowMillis: startedAt + 6000);
    expect(timer.updates, hasLength(2));
    expect(timer.lastUpdate!.elapsedMillis, 6000);
  });

  test('a page change updates the current exercise', () {
    final detail = threeExerciseSession();
    sync.update(detail, page: 0, nowMillis: startedAt + 5000);
    sync.update(detail, page: 2, nowMillis: startedAt + 5100);

    expect(timer.updates, hasLength(2));
    expect(timer.lastUpdate!.currentExercise, 'Squat');
  });

  test('out-of-range page falls back to the first unresolved exercise', () {
    sync.update(threeExerciseSession(), page: 7, nowMillis: startedAt + 5000);
    expect(timer.lastUpdate!.currentExercise, 'Row'); // first unresolved

    // Everything resolved: falls back to the first exercise.
    final allResolved = session([
      exercise('Bench press', sets: [
        setRow('b1', status: PerformedSetStatus.done),
        setRow('b2', status: PerformedSetStatus.skipped, position: 1),
      ]),
      exercise('Row', sets: [setRow('r1', status: PerformedSetStatus.done)]),
    ]);
    sync.update(allResolved, page: 7, nowMillis: startedAt + 5100);
    expect(timer.lastUpdate!.currentExercise, 'Bench press');
    expect(timer.lastUpdate!.doneExercises, 2);
    expect(timer.lastUpdate!.totalExercises, 2);
  });

  test('a session without exercises pushes 0/0 done and no current '
      'exercise', () {
    sync.update(session(const []), page: 0, nowMillis: startedAt + 5000);

    expect(timer.lastUpdate!.doneExercises, 0);
    expect(timer.lastUpdate!.totalExercises, 0);
    expect(timer.lastUpdate!.currentExercise, '');
  });

  test('armed countdown re-arms the native timer and substitutes the '
      'countdown for the elapsed segment', () {
    final endsAt = startedAt + 60000;
    final detail = session([
      exercise('Plank', sets: [
        setRow(
          'p1',
          timerStartedAt: endsAt - 15000,
          timerEndsAt: endsAt,
        ),
      ]),
      exercise('Row', sets: [setRow('r1')]),
    ]);

    sync.update(detail, page: 1, nowMillis: startedAt + 45000);

    final update = timer.lastUpdate!;
    expect(update.timerArmed, isTrue);
    expect(update.timerRemainingMillis, 15000);
    // Re-armed from the persisted end timestamp (the beep stays armed after
    // a re-entry reset, ADR-0003).
    expect(timer.calls, contains('showTimer(Plank, $endsAt)'));

    // The next second: fresh remaining, but no second re-arm for the same
    // armed set.
    sync.update(detail, page: 1, nowMillis: startedAt + 46000);
    expect(timer.lastUpdate!.timerRemainingMillis, 14000);
    expect(
      timer.calls.where((c) => c.startsWith('showTimer(')),
      hasLength(1),
    );
  });

  test('a countdown whose end has passed is not armed', () {
    final detail = session([
      exercise(
        'Plank',
        sets: [setRow('p1', timerEndsAt: startedAt - 1)],
      ),
    ]);

    sync.update(detail, page: 0, nowMillis: startedAt + 5000);

    expect(timer.lastUpdate!.timerArmed, isFalse);
    expect(timer.lastUpdate!.timerRemainingMillis, 0);
    expect(timer.calls, isNot(contains(startsWith('showTimer('))));
  });

  test('no push for a session that is not running anymore', () {
    sync.update(
      session(threeExerciseSession().exercises, status: SessionStatus.ended),
      page: 0,
      nowMillis: startedAt + 5000,
    );
    expect(timer.calls, isEmpty);
  });

  test('stop() clears the dedup state so the next update pushes again', () {
    final detail = threeExerciseSession();
    sync.update(detail, page: 0, nowMillis: startedAt + 5000);
    sync.update(detail, page: 0, nowMillis: startedAt + 5000); // deduped
    expect(timer.updates, hasLength(1));

    sync.stop();
    sync.update(detail, page: 0, nowMillis: startedAt + 5000);
    expect(timer.updates, hasLength(2));
  });
}
