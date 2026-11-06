import 'package:anaboliq/app.dart';
import 'package:anaboliq/data/database.dart';
import 'package:anaboliq/data/providers.dart';
import 'package:anaboliq/data/repositories/exercises_repository.dart';
import 'package:anaboliq/data/repositories/plans_repository.dart';
import 'package:anaboliq/data/repositories/sessions_repository.dart';
import 'package:anaboliq/data/tables/exercises.dart';
import 'package:anaboliq/data/tables/performed_sets.dart';
import 'package:anaboliq/data/tables/sessions.dart';
import 'package:anaboliq/services/providers.dart';
import 'package:anaboliq/services/workout_timer_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Widget tests for the in-workout session screen (TASK-0002,
/// docs/specs/workout-session.md): snapshot rendering, the one-by-one
/// set-done ordering, skip/add-set, the complete/end lifecycle (with the
/// ADR-0005 re-entry points — cold-start redirect and the plans banner)
/// and the foreground-service lifecycle around them.
void main() {
  late AppDatabase db;
  late ExercisesRepository exercises;
  late PlansRepository plans;
  late SessionsRepository sessions;
  late FakeWorkoutTimerService timer;

  setUp(() {
    db = createTestDatabase();
    exercises = ExercisesRepository(db);
    plans = PlansRepository(db);
    sessions = SessionsRepository(db);
    timer = FakeWorkoutTimerService();
  });

  tearDown(() => db.close());

  /// Standard fixture: plan "Push day" with a reps+weight exercise (2 sets)
  /// and a time-based exercise (1 set, 60 s). Returns the started session
  /// and its detail so tests can resolve performed-set ids.
  Future<(Session, SessionDetail)> seedRunningSession() async {
    final bench = await exercises.createExercise(
      name: 'Bench press',
      trackingKind: TrackingKind.repsWeight,
    );
    final plank = await exercises.createExercise(
      name: 'Plank',
      trackingKind: TrackingKind.time,
    );
    final plan = await plans.createPlan('Push day');
    await plans.addPlannedExercise(
      plan.id,
      bench.id,
      sets: const [
        PlannedSetInput(reps: 8, weight: 60),
        PlannedSetInput(reps: 10, weight: 60),
      ],
    );
    await plans.addPlannedExercise(
      plan.id,
      plank.id,
      sets: const [PlannedSetInput(durationSeconds: 60)],
    );
    final session = await sessions.startSession(planId: plan.id);
    final detail = (await sessions.getSessionDetail(session.id))!;
    return (session, detail);
  }

  /// Pumps a few frames with short durations — enough for async navigation
  /// and DB round-trips, without waiting on the session screen's periodic
  /// display ticker (which would make `pumpAndSettle` hang).
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Pumps the real app (shell + router + session flow) against the
  /// in-memory test database with the fake timer service. Never uses
  /// `pumpAndSettle`: the session screen runs a one-second display ticker
  /// that would keep scheduling frames forever.
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          workoutTimerServiceProvider.overrideWithValue(timer),
        ],
        child: const AnaboliqApp(),
      ),
    );
    // Let the router resolve the initial location (incl. the ADR-0005
    // cold-start redirect) and the drift watch streams emit.
    await settle(tester);
  }

  /// Opens the confirmation dialog of [buttonKey] and confirms it.
  Future<void> confirmAction(
    WidgetTester tester,
    Key buttonKey,
    Key confirmKey,
  ) async {
    await tester.tap(find.byKey(buttonKey));
    await tester.pump(const Duration(milliseconds: 300)); // dialog opens
    await tester.tap(find.byKey(confirmKey));
    await tester.pump(const Duration(milliseconds: 300)); // dialog closes
    await settle(tester); // repository writes + navigation
  }

  testWidgets(
      'cold start with a running session redirects into the in-workout '
      'screen and starts the foreground service (ADR-0005)', (tester) async {
    final (session, _) = await seedRunningSession();

    await pumpApp(tester);

    // Landed on /session/:id outside the shell.
    expect(find.text('Workout'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(timer.calls, contains('startSession(${session.id})'));

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('renders the session snapshot in performed order',
      (tester) async {
    await seedRunningSession();

    await pumpApp(tester);

    // Plan-name snapshot in the header, elapsed time visible.
    expect(find.text('Push day'), findsOneWidget);
    expect(find.byKey(const Key('sessionElapsedText')), findsOneWidget);

    // Both performed exercises as cards, in performed order.
    expect(find.byKey(const Key('performedExerciseList')), findsOneWidget);
    expect(find.text('Bench press'), findsOneWidget);
    expect(find.text('Plank'), findsOneWidget);
    expect(find.text('0/2 done'), findsOneWidget);
    expect(find.text('1/1 done'), findsNothing);

    // Sets render as pending with the planned values.
    expect(find.text('Pending'), findsNWidgets(3));
    expect(find.textContaining('planned 8 @ 60 kg'), findsOneWidget);
    expect(find.textContaining('planned 60 s'), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('mark sets done one-by-one in order', (tester) async {
    final (_, detail) = await seedRunningSession();
    final bench = detail.exercises
        .firstWhere((e) => e.exercise.name == 'Bench press');
    final firstSet = bench.sets[0].id;
    final secondSet = bench.sets[1].id;

    await pumpApp(tester);

    // Only the first pending set carries the Done button.
    expect(find.byKey(Key('setDoneButton-$firstSet')), findsOneWidget);
    expect(find.byKey(Key('setDoneButton-$secondSet')), findsNothing);

    await tester.tap(find.byKey(Key('setDoneButton-$firstSet')));
    await settle(tester);

    // The first set is done, the counter advances, and the Done button
    // moves to the second set.
    expect(find.text('1/2 done'), findsOneWidget);
    expect(find.byKey(Key('setDoneButton-$secondSet')), findsOneWidget);
    expect(find.byKey(Key('setDoneButton-$firstSet')), findsNothing);

    // The set is persisted as done immediately (continuous persistence).
    final persisted = await sessions.getSessionDetail(detail.session.id);
    expect(
      persisted!.exercises
          .firstWhere((e) => e.exercise.name == 'Bench press')
          .sets
          .first
          .status,
      PerformedSetStatus.done,
    );

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('exercises can be marked done in any order', (tester) async {
    final (_, detail) = await seedRunningSession();
    final plank = detail.exercises
        .firstWhere((e) => e.exercise.name == 'Plank');
    final plankSet = plank.sets[0].id;

    await pumpApp(tester);

    // The plank (second exercise) can be resolved while the bench press is
    // still pending — exercises are independent.
    expect(
      find.byKey(Key('exerciseResolvedIcon-${plank.performedExercise.id}')),
      findsNothing,
    );
    await tester.scrollUntilVisible(
      find.byKey(Key('setDoneButton-$plankSet')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(Key('setDoneButton-$plankSet')));
    await settle(tester);

    // The plank is fully resolved → its card shows the done checkmark,
    // while the bench press still shows its pending counter.
    expect(
      find.byKey(Key('exerciseResolvedIcon-${plank.performedExercise.id}')),
      findsOneWidget,
    );
    expect(find.text('0/2 done'), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('skip an individual set', (tester) async {
    final (_, detail) = await seedRunningSession();
    final bench = detail.exercises
        .firstWhere((e) => e.exercise.name == 'Bench press');
    final firstSet = bench.sets[0].id;
    final secondSet = bench.sets[1].id;

    await pumpApp(tester);

    await tester.tap(find.byKey(Key('setSkipButton-$firstSet')));
    await settle(tester);

    // The set is skipped and the Done button advances to the next pending
    // set (skip does not block the one-by-one progression).
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.text('Pending'), findsNWidgets(2));
    expect(find.byKey(Key('setDoneButton-$secondSet')), findsOneWidget);

    final persisted = await sessions.getSessionDetail(detail.session.id);
    expect(
      persisted!.exercises
          .firstWhere((e) => e.exercise.name == 'Bench press')
          .sets
          .first
          .status,
      PerformedSetStatus.skipped,
    );

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('add a set to a performed exercise', (tester) async {
    final (_, detail) = await seedRunningSession();
    final bench = detail.exercises
        .firstWhere((e) => e.exercise.name == 'Bench press');

    await pumpApp(tester);

    expect(find.textContaining('2 set(s)'), findsOneWidget);
    await tester
        .tap(find.byKey(Key('addSetButton-${bench.performedExercise.id}')));
    await settle(tester);

    expect(find.textContaining('3 set(s)'), findsOneWidget);
    final persisted = await sessions.getSessionDetail(detail.session.id);
    expect(
      persisted!.exercises
          .firstWhere((e) => e.exercise.name == 'Bench press')
          .sets
          .length,
      3,
    );

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('complete & save: session completed, navigates back to plans, '
      'foreground service stopped', (tester) async {
    final (session, _) = await seedRunningSession();

    await pumpApp(tester);

    await confirmAction(
      tester,
      const Key('completeSessionButton'),
      const Key('completeSessionConfirmButton'),
    );

    // Back on the plans tab inside the shell.
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Workout'), findsNothing);

    // The session is recorded as completed.
    final persisted = (await sessions.getSessionDetail(session.id))!;
    expect(persisted.session.status, SessionStatus.completed);
    expect(persisted.session.finishedAt, isNotNull);

    // The native foreground service was stopped with the session.
    expect(timer.calls.last, 'stopSession');

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('end without completing: pending sets become skipped, plan '
      'untouched, foreground service stopped', (tester) async {
    final (session, detail) = await seedRunningSession();
    final bench =
        detail.exercises.firstWhere((e) => e.exercise.name == 'Bench press');
    final firstSet = bench.sets[0].id;

    await pumpApp(tester);

    // Mark the first set done, leave the rest pending.
    await tester.tap(find.byKey(Key('setDoneButton-$firstSet')));
    await settle(tester);

    await confirmAction(
      tester,
      const Key('endSessionButton'),
      const Key('endSessionConfirmButton'),
    );

    expect(find.byType(NavigationBar), findsOneWidget);

    // The session is ended; all not-done sets were marked skipped.
    final persisted = (await sessions.getSessionDetail(session.id))!;
    expect(persisted.session.status, SessionStatus.ended);
    final statuses = persisted.exercises.expand((e) => e.sets.map((s) => s.status));
    expect(statuses, [PerformedSetStatus.done, PerformedSetStatus.skipped,
      PerformedSetStatus.skipped]);

    // Plan untouched by ending.
    final planDetail = await plans.getPlanDetail(detail.session.planId);
    final benchPlan = planDetail!.exercises
        .firstWhere((e) => e.plannedExercise.id == bench.performedExercise.plannedExerciseId);
    expect(benchPlan.sets, hasLength(2));

    expect(timer.calls.last, 'stopSession');

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('plans home shows the "Workout in progress — Continue" banner '
      'that navigates to the running session (ADR-0005)', (tester) async {
    final (session, _) = await seedRunningSession();

    await pumpApp(tester); // cold-start redirect → session screen

    // Complete the session so the router lands on the plans tab.
    await confirmAction(
      tester,
      const Key('completeSessionButton'),
      const Key('completeSessionConfirmButton'),
    );

    // Start a new session behind the UI: the banner appears on the plans
    // home while it runs.
    final next = await sessions.startSession(planId: session.planId);
    await settle(tester);

    expect(find.byKey(const Key('runningSessionBanner')), findsOneWidget);
    expect(find.text('Workout in progress'), findsOneWidget);

    // Continue navigates into the new running session (outside the shell).
    await tester.tap(find.byKey(const Key('continueSessionButton')));
    await settle(tester);

    expect(find.text('Workout'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(timer.calls.last, 'startSession(${next.id})');

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'explicit reorder mode: dragging an exercise updates the performed '
      'order and persists it (session-only, plan untouched)', (tester) async {
    final (session, detail) = await seedRunningSession();
    final bench =
        detail.exercises.firstWhere((e) => e.exercise.name == 'Bench press');
    final plank =
        detail.exercises.firstWhere((e) => e.exercise.name == 'Plank');

    await pumpApp(tester);

    // Enter the explicit reorder mode via the AppBar action.
    await tester.tap(find.byKey(const Key('sessionReorderToggle')));
    await settle(tester);

    final benchHandle =
        Key('sessionReorderHandle-${bench.performedExercise.id}');
    final plankHandle =
        Key('sessionReorderHandle-${plank.performedExercise.id}');
    expect(find.byKey(benchHandle), findsOneWidget);
    expect(find.byKey(plankHandle), findsOneWidget);

    // Drag the bench below the plank → the plank becomes the first
    // performed exercise.
    await dragBelow(tester, benchHandle, plankHandle, settle: settle);

    // Leave reorder mode.
    await tester.tap(find.byKey(const Key('sessionReorderDone')));
    await settle(tester);

    // The persisted performed order now starts with the plank.
    final persisted = (await sessions.getSessionDetail(session.id))!;
    expect(
      persisted.exercises.map((e) => e.exercise.name),
      ['Plank', 'Bench press'],
    );

    // The plan itself is untouched: its original order still holds.
    final planDetail = await plans.getPlanDetail(detail.session.planId);
    expect(
      planDetail!.exercises.map((e) => e.exercise.name),
      ['Bench press', 'Plank'],
    );

    await unmountTreeAndDrainTimers(tester);
  });
}
