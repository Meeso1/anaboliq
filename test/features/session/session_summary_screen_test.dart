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

/// Widget tests for the post-session summary screen (`/session/:id/summary`,
/// TASK-0021, docs/specs/workout-session.md): the summary renders the
/// plan-name snapshot, elapsed time, counts and per-exercise performed-vs-
/// planned values from the seeded snapshot; the "Save changes to plan"
/// toggle decides between complete-with-save-back and end-without-saving;
/// both paths stop the foreground service and exit to history. The lifecycle
/// rules themselves (save-back mapping, skip-marking) are covered by the
/// repository tests; the Finish entry point by the session-screen tests.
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

  /// Fixture: plan "Push day" (Bench press 8@60 / 10@60, Plank 60 s) with a
  /// started session whose every set is already resolved — the Finish stage
  /// TASK-0020 hands over to the summary: bench set 1 done with logged
  /// values (7 @ 62.5), bench set 2 skipped, plank done early (55 s).
  Future<(Session, SessionDetail)> seedResolvedSession() async {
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
    final benchSets = detail.exercises.first.sets;
    final plankSet = detail.exercises.last.sets.single;
    await sessions.updatePerformedSet(
      benchSets[0].id,
      actualReps: 7,
      actualWeight: 62.5,
      status: PerformedSetStatus.done,
    );
    await sessions.updatePerformedSet(
      benchSets[1].id,
      status: PerformedSetStatus.skipped,
    );
    await sessions.updatePerformedSet(
      plankSet.id,
      actualDurationSeconds: 55,
      status: PerformedSetStatus.done,
    );
    return (session, detail);
  }

  /// Bounded pump loop (TASK-0011/0013 convention) — never `pumpAndSettle`:
  /// the in-workout screen (still in the stack below the summary) and the
  /// history screen run one-second display tickers that never settle.
  Future<void> settle(WidgetTester tester) => settleTickingScreens(tester);

  /// Pumps the real app (shell + router + session flow) against the
  /// in-memory test database with the fake timer service.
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

  /// Reaches the summary the way the app does (TASK-0020): the seeded
  /// session already has every set resolved, so the in-workout screen opens
  /// in its Finish stage — tapping the prominent Finish button pushes the
  /// summary route.
  Future<void> openSummaryViaFinish(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('finishSessionButton')));
    await settle(tester);

    expect(find.byKey(const Key('sessionSummaryScreen')), findsOneWidget);
  }

  testWidgets('summary renders plan name, total time, counts and per-exercise '
      'performed-vs-planned values; the session keeps running while open', (
    tester,
  ) async {
    // The summary (header, stats, per-exercise cards) is taller than the
    // default 800×600 test viewport — and a ListView only builds its
    // visible children. Give the test a large surface so every card is
    // laid out and findable without scrolling.
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final (session, detail) = await seedResolvedSession();
    final bench = detail.exercises.firstWhere(
      (e) => e.exercise.name == 'Bench press',
    );
    final plank = detail.exercises.firstWhere(
      (e) => e.exercise.name == 'Plank',
    );

    await pumpApp(tester); // cold-start redirect → in-workout screen
    await openSummaryViaFinish(tester);

    // Plan-name snapshot and the finished marker; the total time is
    // derived statically (started_at → now, the session is still running).
    expect(find.text('Push day'), findsOneWidget);
    expect(find.text('Workout finished'), findsOneWidget);
    final totalText = tester
        .widget<Text>(find.byKey(const Key('summaryTotalTime')))
        .data!;
    expect(totalText, startsWith('Total '));

    // Counts: the bench (one skipped set) is not done, the plank is —
    // 1/2 exercises; 2 done + 1 skipped of 3 sets.
    expect(find.text('Exercises 1/2 done'), findsOneWidget);
    expect(find.text('Sets 2 done · 1 skipped · 3 total'), findsOneWidget);

    // One read-only card per performed exercise, with the shared
    // performed-set rendering (chip + planned/actual label, TASK-0013).
    expect(
      find.byKey(Key('summaryExercise-${bench.performedExercise.id}')),
      findsOneWidget,
    );
    expect(
      find.byKey(Key('summaryExercise-${plank.performedExercise.id}')),
      findsOneWidget,
    );
    expect(find.text('Done'), findsNWidgets(2)); // bench set 1 + plank chip
    expect(find.text('Skipped'), findsOneWidget); // bench set 2 chip
    expect(find.text('planned 8 @ 60 kg · logged 7 @ 62.5 kg'), findsOneWidget);
    expect(find.text('planned 10 @ 60 kg'), findsOneWidget);
    expect(find.text('planned 60 s · logged 55 s'), findsOneWidget);

    // The "Save changes to plan" switch defaults to ON, right above the
    // finish button.
    final toggle = tester.widget<SwitchListTile>(
      find.byKey(const Key('saveToPlanToggle')),
    );
    expect(toggle.value, isTrue);
    expect(find.byKey(const Key('summaryFinishButton')), findsOneWidget);

    // Viewing the summary finishes nothing yet: the session keeps running
    // (finished_at unset) and the foreground service stays up.
    final persisted = (await sessions.getSession(session.id))!;
    expect(persisted.status, SessionStatus.running);
    expect(persisted.finishedAt, isNull);
    expect(timer.calls, isNot(contains('stopSession')));

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
    'toggle ON: finishing completes the session with save-back to the '
    'plan, stops the foreground service and exits to history',
    (tester) async {
      final (session, detail) = await seedResolvedSession();
      final bench = detail.exercises.firstWhere(
        (e) => e.exercise.name == 'Bench press',
      );

      await pumpApp(tester);
      await openSummaryViaFinish(tester);

      // Toggle is ON by default → "Save & finish" = complete with save-back.
      await tester.tap(find.byKey(const Key('summaryFinishButton')));
      await settle(tester);

      // Out of the session flow, into the history shell.
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byKey(const Key('historySessionList')), findsOneWidget);

      // Session completed, finished_at set by the completion.
      final persisted = (await sessions.getSession(session.id))!;
      expect(persisted.status, SessionStatus.completed);
      expect(persisted.finishedAt, isNotNull);

      // Save-back: the logged values overwrote the mapped planned set, the
      // skipped set's plan row is unchanged.
      final planDetail = (await plans.getPlanDetail(session.planId))!;
      final benchInPlan = planDetail.exercises.firstWhere(
        (e) =>
            e.plannedExercise.id == bench.performedExercise.plannedExerciseId,
      );
      expect(benchInPlan.sets[0].reps, 7);
      expect(benchInPlan.sets[0].weight, 62.5);
      expect(benchInPlan.sets[1].reps, 10);
      expect(benchInPlan.sets[1].weight, 60.0);
      final plankInPlan = planDetail.exercises.firstWhere(
        (e) => e.exercise.name == 'Plank',
      );
      expect(plankInPlan.sets.single.durationSeconds, 55);

      // The foreground service was stopped by the completion path.
      expect(timer.calls, contains('stopSession'));

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets(
    'toggle OFF: finishing ends the session without saving — not-done work '
    'recorded as skipped, the plan untouched, foreground service stopped',
    (tester) async {
      final (session, _) = await seedResolvedSession();

      await pumpApp(tester);
      await openSummaryViaFinish(tester);

      // Flip the toggle off; the button label follows the decision.
      await tester.tap(find.byKey(const Key('saveToPlanToggle')));
      await settle(tester);
      expect(find.text('Finish without saving'), findsOneWidget);

      await tester.tap(find.byKey(const Key('summaryFinishButton')));
      await settle(tester);

      // Out of the session flow, into the history shell.
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byKey(const Key('historySessionList')), findsOneWidget);

      // Session ended, finished_at set by the ending.
      final persisted = (await sessions.getSession(session.id))!;
      expect(persisted.status, SessionStatus.ended);
      expect(persisted.finishedAt, isNotNull);

      // No set is pending anymore: done stays done, the skipped stays
      // skipped (ending records not-done work as skipped — nothing was
      // pending at the summary stage to flip).
      final finishedDetail = (await sessions.getSessionDetail(session.id))!;
      expect(
        finishedDetail.exercises.expand((e) => e.sets.map((s) => s.status)),
        [
          PerformedSetStatus.done,
          PerformedSetStatus.skipped,
          PerformedSetStatus.done,
        ],
      );

      // The plan is untouched by ending.
      final planDetail = (await plans.getPlanDetail(session.planId))!;
      expect(
        planDetail.exercises
            .expand((e) => e.sets)
            .map((s) => (s.reps, s.weight, s.durationSeconds)),
        [(8, 60.0, null), (10, 60.0, null), (null, null, 60)],
      );

      // The foreground service was stopped by the ending path.
      expect(timer.calls.last, 'stopSession');

      await unmountTreeAndDrainTimers(tester);
    },
  );
}
