import 'package:anaboliq/app.dart';
import 'package:anaboliq/data/database.dart';
import 'package:anaboliq/data/providers.dart';
import 'package:anaboliq/data/repositories/exercises_repository.dart';
import 'package:anaboliq/data/repositories/plans_repository.dart';
import 'package:anaboliq/data/repositories/sessions_repository.dart';
import 'package:anaboliq/data/tables/exercises.dart';
import 'package:anaboliq/data/tables/performed_sets.dart';
import 'package:anaboliq/services/providers.dart';
import 'package:anaboliq/services/workout_timer_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Widget tests for the session detail view (TASK-0003,
/// docs/specs/session-history.md): snapshot rendering (plan name, exercises
/// with planned vs actual set values, statuses, total time), read-only for
/// finished sessions, and Continue/End for a running one.
void main() {
  late AppDatabase db;
  late ExercisesRepository exercises;
  late PlansRepository plans;
  late SessionsRepository sessions;
  late FakeWorkoutTimerService timer;

  var fakeNow = DateTime(2026, 11, 5, 18, 0);
  late SessionsRepository seedRepo;

  setUp(() {
    fakeNow = DateTime(2026, 11, 5, 18, 0);
    db = createTestDatabase();
    exercises = ExercisesRepository(db);
    plans = PlansRepository(db);
    sessions = SessionsRepository(db);
    seedRepo = SessionsRepository(db, now: () => fakeNow);
    timer = FakeWorkoutTimerService();
  });

  tearDown(() => db.close());

  /// Fixture: plan "Push day" (bench 2 sets + plank 1 time set), one
  /// completed session: bench set 1 done with logged actual values, bench
  /// set 2 skipped, plank left pending (completing does not resolve sets).
  /// Returns the session and its seeded detail (for performed-exercise ids).
  Future<(Session, SessionDetail)> seedCompletedSession() async {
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

    fakeNow = DateTime(2026, 11, 5, 18, 0);
    final session = await seedRepo.startSession(planId: plan.id);
    final detail = (await seedRepo.getSessionDetail(session.id))!;
    final benchSets = detail.exercises.first.sets;
    await seedRepo.updatePerformedSet(
      benchSets[0].id,
      actualReps: 7,
      actualWeight: 62.5,
      status: PerformedSetStatus.done,
    );
    await seedRepo.updatePerformedSet(
      benchSets[1].id,
      status: PerformedSetStatus.skipped,
    );
    fakeNow = fakeNow.add(const Duration(minutes: 30));
    await seedRepo.completeSession(session.id);
    final seededDetail = (await seedRepo.getSessionDetail(session.id))!;
    return (session, seededDetail);
  }

  /// Bounded pump loop — the detail screen runs a one-second display ticker.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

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
    await settle(tester);
  }

  Future<void> openDetailViaHistory(
    WidgetTester tester,
    Session session,
  ) async {
    await tester.tap(find.text('History'));
    await settle(tester);
    await tester.tap(find.byKey(Key('historySessionTile-${session.id}')));
    await settle(tester);
  }

  testWidgets(
      'detail renders the snapshot: plan name, date, exercises with planned '
      'vs actual set values, statuses, total time — read-only',
      (tester) async {
    final (session, seededDetail) = await seedCompletedSession();

    // The plan is renamed and deleted after the fact; the detail still
    // renders from the session snapshot.
    await plans.renamePlan('Push day', 'Renamed plan');

    await pumpApp(tester);
    await openDetailViaHistory(tester, session);

    expect(find.byKey(const Key('historyDetailExerciseList')), findsOneWidget);
    // Snapshot plan name, not the renamed one.
    expect(find.text('Push day'), findsOneWidget);
    expect(find.text('Renamed plan'), findsNothing);
    // Date label + total time (started 18:00, 30 minutes).
    expect(find.textContaining('Nov 5, 2026'), findsOneWidget);
    expect(find.text('Total 30:00'), findsOneWidget);

    // Both performed exercises in performed order.
    expect(
      find.byKey(
        Key('historyDetailExercise-'
            '${seededDetail.exercises[0].performedExercise.id}'),
      ),
      findsOneWidget,
    );
    expect(find.text('Bench press'), findsOneWidget);
    expect(find.text('Plank'), findsOneWidget);

    // Sets: planned vs actual values and their statuses.
    expect(
      find.textContaining('planned 8 @ 60 kg · logged 7 @ 62.5 kg'),
      findsOneWidget,
    );
    expect(find.textContaining('planned 10 @ 60 kg'), findsOneWidget);
    expect(find.textContaining('planned 60 s'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);

    // Read-only: no edit fields and no in-workout action buttons.
    expect(find.byType(TextField), findsNothing);
    expect(find.byKey(const Key('performedExerciseList')), findsNothing);
    expect(find.byKey(const Key('historyDetailEndButton')), findsNothing);
    expect(
      find.byKey(const Key('historyDetailContinueButton')),
      findsNothing,
    );

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('a running session\'s detail offers Continue and End',
      (tester) async {
    final bench = await exercises.createExercise(
      name: 'Bench press',
      trackingKind: TrackingKind.repsWeight,
    );
    final plan = await plans.createPlan('Push day');
    await plans.addPlannedExercise(
      plan.id,
      bench.id,
      sets: const [PlannedSetInput(reps: 8, weight: 60)],
    );
    final session = await sessions.startSession(planId: plan.id);

    await pumpApp(tester); // cold-start redirect → in-workout screen
    final context = tester.element(find.byType(AnaboliqApp));
    ProviderScope.containerOf(context).read(routerProvider).go('/history');
    await settle(tester);
    await tester.tap(find.byKey(Key('historySessionTile-${session.id}')));
    await settle(tester);

    expect(find.text('In progress'), findsOneWidget);
    expect(find.byKey(const Key('historyDetailContinueButton')), findsOneWidget);
    expect(find.byKey(const Key('historyDetailEndButton')), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });
}
