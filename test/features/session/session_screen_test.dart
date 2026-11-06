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

/// Widget tests for the in-workout session screen (TASK-0020 pager redesign,
/// docs/specs/workout-session.md): one page per performed exercise with the
/// top progress indicator, bottom Done/Skip acting on the current page's
/// first pending set (one-by-one ordering), inline-editable set values, the
/// Finish flow entry (summary route — content covered by the
/// session-summary tests, TASK-0021), the subtle-vs-prominent
/// end-session placement, the time-based countdown (persisted timestamps +
/// ADR-0003 foreground service) and the explicit reorder mode (TASK-0024's
/// shared reorder icon). The lifecycle rules (end-with-skipped, save-back on
/// complete, snapshot) are unchanged and covered by the repository tests.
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

  /// Bounded pump loop for the session screen (TASK-0011/0013 convention):
  /// enough for async navigation and DB round-trips, never `pumpAndSettle` —
  /// the screen runs a one-second display ticker that would never settle.
  Future<void> settle(WidgetTester tester) => settleTickingScreens(tester);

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

  /// Swipes the in-workout pager to the next exercise with a stepped,
  /// high-velocity gesture (so the PageView snaps to the next page), then
  /// runs the bounded pump loop — the page-snap physics and the screen's
  /// ticker never settle under `pumpAndSettle`.
  Future<void> swipeToNextExercise(WidgetTester tester, Finder from) async {
    await tester.fling(from, const Offset(-600, 0), 3000);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Opens the end-session confirmation dialog and confirms it.
  Future<void> confirmEnd(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('endSessionButton')));
    await tester.pump(const Duration(milliseconds: 300)); // dialog opens
    await tester.tap(find.byKey(const Key('endSessionConfirmButton')));
    await tester.pump(const Duration(milliseconds: 300)); // dialog closes
    await settle(tester); // repository writes + navigation
  }

  testWidgets('cold start with a running session redirects into the in-workout '
      'screen and starts the foreground service (ADR-0005)', (tester) async {
    final (session, _) = await seedRunningSession();

    await pumpApp(tester);

    // Landed on /session/:id outside the shell.
    expect(find.text('Workout'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(timer.calls, contains('startSession(${session.id})'));

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('pager renders one page per exercise in performed order', (
    tester,
  ) async {
    final (_, detail) = await seedRunningSession();
    final bench = detail.exercises.firstWhere(
      (e) => e.exercise.name == 'Bench press',
    );

    await pumpApp(tester);

    // Plan-name snapshot and elapsed time in the header, progress
    // indicator with one dot per exercise ("0/2 done").
    expect(find.text('Push day'), findsOneWidget);
    expect(find.byKey(const Key('sessionElapsedText')), findsOneWidget);
    expect(find.text('0/2 done'), findsOneWidget);
    expect(find.byKey(const Key('sessionProgressDot-0')), findsOneWidget);
    expect(find.byKey(const Key('sessionProgressDot-1')), findsOneWidget);

    // The first page shows only the bench press and its sets — inline
    // editable fields prefilled with the planned values.
    expect(find.text('Bench press'), findsOneWidget);
    expect(find.text('Plank'), findsNothing);
    expect(find.text('Pending'), findsNWidgets(2));
    expect(find.textContaining('planned 8 @ 60 kg'), findsOneWidget);
    expect(find.byKey(Key('setRepsField-${bench.sets[0].id}')), findsOneWidget);
    expect(
      find.byKey(Key('setWeightField-${bench.sets[0].id}')),
      findsOneWidget,
    );

    // Swipe to the second exercise: one page per exercise.
    await swipeToNextExercise(tester, find.text('Bench press'));

    expect(find.text('Plank'), findsOneWidget);
    expect(find.text('Bench press'), findsNothing);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.textContaining('planned 60 s'), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
    'bottom Done marks the current page\'s sets done one-by-one in order '
    '(first pending set)',
    (tester) async {
      final (_, detail) = await seedRunningSession();

      await pumpApp(tester);

      // First tap resolves the first pending set; the chip flips to Done and
      // one pending set remains on the page.
      await tester.tap(find.byKey(const Key('bottomDoneButton')));
      await settle(tester);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Done'), findsNWidgets(2)); // chip + bottom button

      // Second tap resolves the second set in order; the exercise counter
      // advances while the workout still has the plank pending.
      await tester.tap(find.byKey(const Key('bottomDoneButton')));
      await settle(tester);
      expect(find.text('Pending'), findsNothing);
      expect(find.text('1/2 done'), findsOneWidget);

      // Persisted one-by-one in order (continuous persistence).
      var persisted = (await sessions.getSessionDetail(detail.session.id))!;
      expect(
        persisted.exercises
            .firstWhere((e) => e.exercise.name == 'Bench press')
            .sets
            .map((s) => s.status),
        [PerformedSetStatus.done, PerformedSetStatus.done],
      );

      // No pending set on the page anymore → Done/Skip disabled (decided:
      // disabled, not hidden), but the workout is not finished yet — the
      // subtle End stays, no Finish button appears.
      final doneButton = tester.widget<FilledButton>(
        find.byKey(const Key('bottomDoneButton')),
      );
      expect(doneButton.onPressed, isNull);
      final skipButton = tester.widget<OutlinedButton>(
        find.byKey(const Key('bottomSkipButton')),
      );
      expect(skipButton.onPressed, isNull);
      expect(find.byKey(const Key('finishSessionButton')), findsNothing);
      expect(find.byKey(const Key('endSessionButton')), findsOneWidget);

      // The session itself is untouched by the presentation flow.
      persisted = (await sessions.getSessionDetail(detail.session.id))!;
      expect(persisted.session.status, SessionStatus.running);

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets(
    'any-order exercises: navigating via a progress dot and resolving the '
    'plank first leaves the bench press pending',
    (tester) async {
      final (_, detail) = await seedRunningSession();
      final plank = detail.exercises.firstWhere(
        (e) => e.exercise.name == 'Plank',
      );

      await pumpApp(tester);

      // Jump to the plank's page via its progress dot.
      await tester.tap(find.byKey(const Key('sessionProgressDot-1')));
      await settle(tester);
      expect(find.text('Plank'), findsOneWidget);
      expect(find.text('Bench press'), findsNothing);

      // Bottom Done now targets the plank's set — exercises are independent.
      await tester.tap(find.byKey(const Key('bottomDoneButton')));
      await settle(tester);

      // The plank page shows its resolved checkmark; its page actions are
      // disabled; the workout still has the bench press pending.
      expect(
        find.byKey(Key('exerciseResolvedIcon-${plank.performedExercise.id}')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('bottomDoneButton')))
            .onPressed,
        isNull,
      );
      expect(find.text('1/2 done'), findsOneWidget);
      expect(find.byKey(const Key('finishSessionButton')), findsNothing);

      final persisted = (await sessions.getSessionDetail(detail.session.id))!;
      expect(
        persisted.exercises
            .firstWhere((e) => e.exercise.name == 'Plank')
            .sets
            .single
            .status,
        PerformedSetStatus.done,
      );

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets('bottom Skip skips the current page\'s first pending set', (
    tester,
  ) async {
    final (_, detail) = await seedRunningSession();

    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('bottomSkipButton')));
    await settle(tester);

    // The first set is skipped and the Done action advances to the next
    // pending set (skip does not block the one-by-one progression).
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('bottomDoneButton')))
          .onPressed,
      isNotNull,
    );

    final persisted = (await sessions.getSessionDetail(detail.session.id))!;
    expect(
      persisted.exercises
          .firstWhere((e) => e.exercise.name == 'Bench press')
          .sets
          .first
          .status,
      PerformedSetStatus.skipped,
    );

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('add a set to the exercise on the current page', (tester) async {
    final (_, detail) = await seedRunningSession();
    final bench = detail.exercises.firstWhere(
      (e) => e.exercise.name == 'Bench press',
    );

    await pumpApp(tester);

    expect(find.textContaining('2 set(s)'), findsOneWidget);
    await tester.tap(
      find.byKey(Key('addSetButton-${bench.performedExercise.id}')),
    );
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

  testWidgets(
    'inline set editing persists before and after the set is marked done '
    '(no edit sheet anymore)',
    (tester) async {
      final (_, detail) = await seedRunningSession();
      final bench = detail.exercises.firstWhere(
        (e) => e.exercise.name == 'Bench press',
      );
      final firstSet = bench.sets[0].id;

      await pumpApp(tester);

      // No edit popup exists in-session anymore; values are edited inline.
      expect(find.byKey(Key('setEditButton-$firstSet')), findsNothing);

      // Log the actual reps before the set is done (field is prefilled with
      // the planned 8).
      await tester.enterText(find.byKey(Key('setRepsField-$firstSet')), '7');
      await settle(tester);
      var persisted = (await sessions.getSessionDetail(detail.session.id))!;
      expect(
        persisted.exercises
            .firstWhere((e) => e.exercise.name == 'Bench press')
            .sets
            .first
            .actualReps,
        7,
      );

      // Mark the set done, then edit the weight afterwards — editing stays
      // possible after the set is resolved.
      await tester.tap(find.byKey(const Key('bottomDoneButton')));
      await settle(tester);
      await tester.enterText(
        find.byKey(Key('setWeightField-$firstSet')),
        '62.5',
      );
      await settle(tester);

      persisted = (await sessions.getSessionDetail(detail.session.id))!;
      final set = persisted.exercises
          .firstWhere((e) => e.exercise.name == 'Bench press')
          .sets
          .first;
      expect(set.status, PerformedSetStatus.done);
      expect(set.actualWeight, 62.5);
      expect(set.actualReps, 7);

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets(
    'time-based countdown: start persists the timestamps and arms the '
    'native service; cancel clears both (ADR-0003)',
    (tester) async {
      final (_, detail) = await seedRunningSession();
      final plank = detail.exercises.firstWhere(
        (e) => e.exercise.name == 'Plank',
      );
      final plankSet = plank.sets[0].id;

      await pumpApp(tester);

      // The countdown controls live on the time-based exercise's page.
      await tester.tap(find.byKey(const Key('sessionProgressDot-1')));
      await settle(tester);

      await tester.tap(find.byKey(Key('setStartTimerButton-$plankSet')));
      await settle(tester);

      // Start/end timestamps persisted on the set (source of truth).
      var persisted = (await sessions.getSessionDetail(detail.session.id))!;
      final set = persisted.exercises
          .firstWhere((e) => e.exercise.name == 'Plank')
          .sets
          .single;
      expect(set.timerStartedAt, isNotNull);
      expect(set.timerEndsAt, isNotNull);
      expect(set.timerEndsAt! - set.timerStartedAt!, 60 * 1000);

      // The native foreground service was armed with the same end timestamp.
      expect(timer.calls, contains('showTimer(Plank, ${set.timerEndsAt})'));

      // The remaining time renders from the persisted timestamps.
      expect(find.byKey(Key('setCountdown-$plankSet')), findsOneWidget);

      // Cancel: timestamps cleared, native countdown disarmed, set pending.
      await tester.tap(find.byKey(Key('setClearTimerButton-$plankSet')));
      await settle(tester);

      persisted = (await sessions.getSessionDetail(detail.session.id))!;
      final cleared = persisted.exercises
          .firstWhere((e) => e.exercise.name == 'Plank')
          .sets
          .single;
      expect(cleared.timerStartedAt, isNull);
      expect(cleared.timerEndsAt, isNull);
      expect(cleared.status, PerformedSetStatus.pending);
      expect(timer.calls, contains('clearTimer'));

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets(
    'end without completing: subtle app-bar action, pending sets become '
    'skipped, plan untouched, foreground service stopped',
    (tester) async {
      final (session, detail) = await seedRunningSession();
      final bench = detail.exercises.firstWhere(
        (e) => e.exercise.name == 'Bench press',
      );

      await pumpApp(tester);

      // While sets are pending, End is a small text button in the app bar.
      expect(
        tester.widget<TextButton>(find.byKey(const Key('endSessionButton'))),
        isNotNull,
      );

      // Mark the first set done, leave the rest pending.
      await tester.tap(find.byKey(const Key('bottomDoneButton')));
      await settle(tester);

      await confirmEnd(tester);

      expect(find.byType(NavigationBar), findsOneWidget);

      // The session is ended; all not-done sets were marked skipped.
      final persisted = (await sessions.getSessionDetail(session.id))!;
      expect(persisted.session.status, SessionStatus.ended);
      final statuses = persisted.exercises.expand(
        (e) => e.sets.map((s) => s.status),
      );
      expect(statuses, [
        PerformedSetStatus.done,
        PerformedSetStatus.skipped,
        PerformedSetStatus.skipped,
      ]);

      // Plan untouched by ending.
      final planDetail = await plans.getPlanDetail(detail.session.planId);
      final benchPlan = planDetail!.exercises.firstWhere(
        (e) =>
            e.plannedExercise.id == bench.performedExercise.plannedExerciseId,
      );
      expect(benchPlan.sets, hasLength(2));

      expect(timer.calls.last, 'stopSession');

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets('when everything is resolved the bottom bar shows the prominent '
      'Finish action, which navigates to the summary route while the '
      'session keeps running', (tester) async {
    final (session, _) = await seedRunningSession();

    await pumpApp(tester);

    // Resolve all sets: two taps on the bench press page, then the plank.
    await tester.tap(find.byKey(const Key('bottomDoneButton')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('bottomDoneButton')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('sessionProgressDot-1')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('bottomDoneButton')));
    await settle(tester);

    // All resolved: the Done/Skip row is replaced by the prominent Finish
    // button; the subtle End remains available.
    expect(find.byKey(const Key('bottomDoneButton')), findsNothing);
    expect(find.byKey(const Key('bottomSkipButton')), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('finishSessionButton')))
          .onPressed,
      isNotNull,
    );
    expect(find.byKey(const Key('endSessionButton')), findsOneWidget);

    // Finish navigates to the summary route (stub screen — TASK-0021
    // implements the content) and the session keeps running.
    await tester.tap(find.byKey(const Key('finishSessionButton')));
    await settle(tester);

    expect(find.byKey(const Key('sessionSummaryScreen')), findsOneWidget);
    expect(find.text('Workout summary'), findsOneWidget);

    final persisted = (await sessions.getSessionDetail(session.id))!;
    expect(persisted.session.status, SessionStatus.running);
    expect(timer.calls, isNot(contains('stopSession')));

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
    'explicit reorder mode (shared reorder icon, TASK-0024): dragging an '
    'exercise updates the performed order and persists it (session-only, '
    'plan untouched)',
    (tester) async {
      final (session, detail) = await seedRunningSession();
      final bench = detail.exercises.firstWhere(
        (e) => e.exercise.name == 'Bench press',
      );
      final plank = detail.exercises.firstWhere(
        (e) => e.exercise.name == 'Plank',
      );

      await pumpApp(tester);

      // The in-workout toggle uses the SAME reorder icon as the plan and
      // pre-start screens (TASK-0017 convention — TASK-0024 unification).
      final toggle = tester.widget<IconButton>(
        find.byKey(const Key('sessionReorderToggle')),
      );
      expect((toggle.icon as Icon).icon, Icons.reorder);

      // Enter the explicit reorder mode via the AppBar action: the pager is
      // replaced by the drag list.
      await tester.tap(find.byKey(const Key('sessionReorderToggle')));
      await settle(tester);
      expect(find.byKey(const Key('sessionExercisePager')), findsNothing);

      final benchHandle = Key(
        'sessionReorderHandle-${bench.performedExercise.id}',
      );
      final plankHandle = Key(
        'sessionReorderHandle-${plank.performedExercise.id}',
      );
      expect(find.byKey(benchHandle), findsOneWidget);
      expect(find.byKey(plankHandle), findsOneWidget);

      // Drag the bench below the plank → the plank becomes the first
      // performed exercise.
      await dragBelow(tester, benchHandle, plankHandle, settle: settle);

      // Leave reorder mode.
      await tester.tap(find.byKey(const Key('sessionReorderDone')));
      await settle(tester);

      // The pager is back, showing the reordered session.
      expect(find.byKey(const Key('sessionExercisePager')), findsOneWidget);
      final persisted = (await sessions.getSessionDetail(session.id))!;
      expect(persisted.exercises.map((e) => e.exercise.name), [
        'Plank',
        'Bench press',
      ]);

      // The plan itself is untouched: its original order still holds.
      final planDetail = await plans.getPlanDetail(detail.session.planId);
      expect(planDetail!.exercises.map((e) => e.exercise.name), [
        'Bench press',
        'Plank',
      ]);

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets(
    'plans home shows the "Workout in progress — Continue" banner that '
    'navigates to the running session (ADR-0005)',
    (tester) async {
      final (session, _) = await seedRunningSession();

      await pumpApp(tester); // cold-start redirect → session screen

      // Leave the session via the app-bar End action (confirmed).
      await confirmEnd(tester);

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
      expect(timer.calls, contains('startSession(${next.id})'));
      // The re-entry start is followed by the TASK-0019 notification update.
      expect(timer.calls.last, startsWith('updateSession('));

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets(
    'reopening a running session after the screen was disposed restarts '
    'the pager at page 0 and re-arms the foreground service',
    (tester) async {
      final (session, _) = await seedRunningSession();

      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('sessionProgressDot-1')));
      await settle(tester);
      expect(find.text('Plank'), findsOneWidget);

      // Simulate re-entry: the screen unmounts (session keeps running) and is
      // opened again.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      await pumpApp(tester);

      expect(find.text('Workout'), findsOneWidget);
      expect(find.text('Bench press'), findsOneWidget);
      expect(find.text('Plank'), findsNothing);
      expect(timer.calls, contains('startSession(${session.id})'));

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets('the ongoing notification update carries the decided content: '
      'elapsed, done/total exercises and the current exercise — following '
      'set resolution and page changes (TASK-0019)', (tester) async {
    await seedRunningSession();

    await pumpApp(tester);

    // Pushed right after entry: 0/2 done, current exercise = page 0.
    var update = timer.lastUpdate;
    expect(update, isNotNull);
    expect(update!.doneExercises, 0);
    expect(update.totalExercises, 2);
    expect(update.currentExercise, 'Bench press');
    expect(update.timerArmed, isFalse);
    // Total elapsed time from the persisted started_at (the test runs
    // within a minute of the seed).
    expect(update.elapsedMillis, inInclusiveRange(0, 60 * 1000));

    // Resolving the bench press (both sets) advances the exercise counter
    // while the plank is still pending.
    await tester.tap(find.byKey(const Key('bottomDoneButton')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('bottomDoneButton')));
    await settle(tester);
    update = timer.lastUpdate!;
    expect(update.doneExercises, 1);
    expect(update.currentExercise, 'Bench press');

    // Swiping to the plank makes it the notification's current exercise.
    await swipeToNextExercise(tester, find.text('Bench press'));
    await settle(tester);
    update = timer.lastUpdate!;
    expect(update.currentExercise, 'Plank');
    expect(update.doneExercises, 1);
    expect(update.totalExercises, 2);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('arming a set countdown pushes the armed update (countdown '
      'replaces the elapsed segment) and clearing reverts it (TASK-0019)',
      (tester) async {
    final (_, detail) = await seedRunningSession();
    final plankSet = detail.exercises
        .firstWhere((e) => e.exercise.name == 'Plank')
        .sets[0]
        .id;

    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('sessionProgressDot-1')));
    await settle(tester);

    await tester.tap(find.byKey(Key('setStartTimerButton-$plankSet')));
    await settle(tester);

    var update = timer.lastUpdate!;
    expect(update.timerArmed, isTrue);
    // Remaining countdown from the persisted end timestamp (60 s planned;
    // the update lands within a second of the arm).
    expect(update.timerRemainingMillis, inInclusiveRange(55 * 1000, 60 * 1000));
    expect(update.currentExercise, 'Plank');
    // The native countdown is armed from the persisted end timestamp — by
    // the controller's arm and the sync's persisted-state re-arm alike.
    final persisted = (await sessions.getSessionDetail(detail.session.id))!;
    final endsAt = persisted.exercises
        .firstWhere((e) => e.exercise.name == 'Plank')
        .sets
        .single
        .timerEndsAt!;
    expect(timer.calls, contains('showTimer(Plank, $endsAt)'));

    // Clearing the countdown: the notification reverts to the elapsed time.
    await tester.tap(find.byKey(Key('setClearTimerButton-$plankSet')));
    await settle(tester);
    update = timer.lastUpdate!;
    expect(update.timerArmed, isFalse);
    expect(update.timerRemainingMillis, 0);

    await unmountTreeAndDrainTimers(tester);
  });
}
