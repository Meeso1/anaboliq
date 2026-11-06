import 'package:anaboliq/app.dart';
import 'package:anaboliq/data/database.dart';
import 'package:anaboliq/data/providers.dart';
import 'package:anaboliq/data/repositories/exercises_repository.dart';
import 'package:anaboliq/data/repositories/plans_repository.dart';
import 'package:anaboliq/data/repositories/sessions_repository.dart';
import 'package:anaboliq/data/tables/exercises.dart';
import 'package:anaboliq/services/providers.dart';
import 'package:anaboliq/services/workout_timer_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Widget tests for the pre-start screen (`/session/new?planId=...`) and
/// its explicit exercise reorder mode (TASK-0018,
/// docs/specs/workout-session.md): the toggle uses the same reorder icon as
/// the plan screen (TASK-0017 convention), drag-to-reorder is only active
/// inside that mode, and a pre-start reorder becomes the session's
/// performed order while the plan is never modified. Removal pre-start is
/// unchanged (TASK-0002).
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
  /// and a time-based exercise (1 set, 60 s), in that order. Returns the
  /// plan id so tests can resolve planned-exercise ids and the detail.
  Future<String> seedPlan() async {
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
    return plan.id;
  }

  /// Pumps the real app (shell + router) against the in-memory test
  /// database with the fake timer service (needed once a session is
  /// started — the controller then talks to the foreground-service
  /// wrapper, ADR-0003).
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
    await tester.pumpAndSettle();
  }

  /// Opens the pre-start screen from the plans tab.
  Future<void> openPreStartScreen(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('startWorkoutButton')));
    await tester.pumpAndSettle();
  }

  /// Bounded pump loop for after the session start: the in-workout screen
  /// runs a one-second display ticker, so `pumpAndSettle` would never
  /// settle there (TASK-0013 convention).
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets(
      'TASK-0018: the reorder toggle enables the explicit reorder mode '
      'with the same icon as the plan screen; removal stays as is',
      (tester) async {
    final planId = await seedPlan();
    final detail = (await plans.getPlanDetail(planId))!;
    final benchId = detail.exercises[0].plannedExercise.id;
    final plankId = detail.exercises[1].plannedExercise.id;

    await pumpApp(tester);
    await openPreStartScreen(tester);

    // Outside the reorder mode there are no drag handles; the per-exercise
    // remove buttons are visible (removal unchanged).
    expect(find.byIcon(Icons.drag_handle), findsNothing);
    expect(find.byKey(Key('preStartRemoveButton-$benchId')), findsOneWidget);
    expect(find.byKey(Key('preStartRemoveButton-$plankId')), findsOneWidget);

    // The toggle uses the SAME reorder icon as the plan screen's reorder
    // entries (TASK-0017) — the pre-start screen had a different icon
    // before, which made the mode hard to discover.
    final toggle = tester.widget<IconButton>(
      find.byKey(const Key('preStartReorderToggle')),
    );
    expect((toggle.icon as Icon).icon, Icons.reorder);

    // Entering the mode turns the list drag-reorderable and hides the
    // remove buttons.
    await tester.tap(find.byKey(const Key('preStartReorderToggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('preStartReorderHandle-$benchId')), findsOneWidget);
    expect(find.byKey(Key('preStartReorderHandle-$plankId')), findsOneWidget);
    expect(find.byKey(Key('preStartRemoveButton-$benchId')), findsNothing);

    // Leaving the mode restores the plain list.
    await tester.tap(find.byKey(const Key('preStartReorderDone')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.drag_handle), findsNothing);
    expect(find.byKey(Key('preStartRemoveButton-$benchId')), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'TASK-0018: a drag reorder becomes the session\'s performed order '
      'and never changes the plan', (tester) async {
    final planId = await seedPlan();
    final detail = (await plans.getPlanDetail(planId))!;
    final benchId = detail.exercises[0].plannedExercise.id;
    final plankId = detail.exercises[1].plannedExercise.id;

    await pumpApp(tester);
    await openPreStartScreen(tester);

    // Enter the explicit reorder mode and drag the bench press below the
    // plank (local, session-only adjustment — no session exists yet).
    await tester.tap(find.byKey(const Key('preStartReorderToggle')));
    await tester.pumpAndSettle();
    await dragBelow(
      tester,
      Key('preStartReorderHandle-$benchId'),
      Key('preStartReorderHandle-$plankId'),
    );

    // Leave the mode: the visible list now shows the plank first.
    await tester.tap(find.byKey(const Key('preStartReorderDone')));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Plank')).dy,
      lessThan(tester.getTopLeft(find.text('Bench press')).dy),
    );

    // Start the session — the adjustments become the session snapshot.
    await tester.tap(find.byKey(const Key('startSessionButton')));
    await settle(tester); // ticker on the in-workout screen: no pumpAndSettle

    // Landed on the in-workout screen (route replaced, ADR-0005).
    expect(find.text('Workout'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    // The performed order persisted as the pre-start reorder defined it.
    final running = await sessions.getRunningSession();
    final persisted = (await sessions.getSessionDetail(running!.id))!;
    expect(
      persisted.exercises.map((e) => e.exercise.name).toList(),
      ['Plank', 'Bench press'],
    );
    expect(timer.calls, contains('startSession(${running.id})'));

    // The plan itself is untouched: its original order still holds.
    final planDetail = await plans.getPlanDetail(planId);
    expect(
      planDetail!.exercises.map((e) => e.exercise.name).toList(),
      ['Bench press', 'Plank'],
    );

    await unmountTreeAndDrainTimers(tester);
  });
}
