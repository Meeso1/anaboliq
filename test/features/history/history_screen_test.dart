import 'package:anaboliq/app.dart';
import 'package:anaboliq/data/database.dart';
import 'package:anaboliq/data/providers.dart';
import 'package:anaboliq/data/repositories/exercises_repository.dart';
import 'package:anaboliq/data/repositories/plans_repository.dart';
import 'package:anaboliq/data/repositories/sessions_repository.dart';
import 'package:anaboliq/data/tables/exercises.dart';
import 'package:anaboliq/data/tables/performed_sets.dart';
import 'package:anaboliq/data/tables/sessions.dart';
import 'package:anaboliq/features/history/models/history_models.dart';
import 'package:anaboliq/services/providers.dart';
import 'package:anaboliq/services/workout_timer_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Widget tests for the history tab, the day view and the running-session
/// actions (TASK-0003, docs/specs/session-history.md).
void main() {
  late AppDatabase db;
  late ExercisesRepository exercises;
  late PlansRepository plans;
  late SessionsRepository sessions;
  late FakeWorkoutTimerService timer;

  // Mutable fake clock for seeding sessions at fixed, deterministic times;
  // the app under test builds its own repository (real clock) on the same
  // in-memory database.
  var fakeNow = DateTime(2026, 11, 6, 18, 0);
  late SessionsRepository seedRepo;

  setUp(() {
    fakeNow = DateTime(2026, 11, 6, 18, 0);
    db = createTestDatabase();
    exercises = ExercisesRepository(db);
    plans = PlansRepository(db);
    sessions = SessionsRepository(db);
    seedRepo = SessionsRepository(db, now: () => fakeNow);
    timer = FakeWorkoutTimerService();
  });

  tearDown(() => db.close());

  /// Fixture plan: bench press (2 sets) + plank (1 time set).
  Future<String> createPlan(String name) async {
    final bench = await exercises.createExercise(
      name: 'Bench press',
      trackingKind: TrackingKind.repsWeight,
    );
    final plank = await exercises.createExercise(
      name: 'Plank',
      trackingKind: TrackingKind.time,
    );
    final plan = await plans.createPlan(name);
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

  /// Seeds one completed session of [planId] starting at [startedAt],
  /// lasting [duration]. When [reorder] is set, the performed order is
  /// reversed so the snapshot's performed order differs from the plan order.
  Future<Session> seedCompletedSession({
    required String planId,
    required DateTime startedAt,
    required Duration duration,
    bool reorder = false,
  }) async {
    fakeNow = startedAt;
    final session = await seedRepo.startSession(planId: planId);
    if (reorder) {
      final detail = (await seedRepo.getSessionDetail(session.id))!;
      final ids =
          detail.exercises.map((e) => e.performedExercise.id).toList();
      await seedRepo.reorderPerformedExercises(
        session.id,
        ids.reversed.toList(),
      );
    }
    fakeNow = startedAt.add(duration);
    await seedRepo.completeSession(session.id);
    return session;
  }

  /// Pumps a few frames with short durations — enough for async navigation
  /// and DB round-trips. Never `pumpAndSettle`: the history screens run a
  /// one-second display ticker (elapsed-so-far of running sessions).
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Pumps the real app (shell + router + screens) against the in-memory
  /// test database with the fake timer service.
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

  /// Taps the History tab in the bottom navigation.
  Future<void> openHistoryTab(WidgetTester tester) async {
    await tester.tap(find.text('History'));
    await settle(tester);
  }

  /// Navigates to /history from any route — needed when a seeded running
  /// session made the ADR-0005 cold-start redirect land on the in-workout
  /// screen, which has no path back to the tabs.
  Future<void> navigateToHistory(WidgetTester tester) async {
    final context = tester.element(find.byType(AnaboliqApp));
    ProviderScope.containerOf(context).read(routerProvider).go('/history');
    await settle(tester);
  }

  /// Opens the confirmation dialog of [buttonKey] and confirms it.
  Future<void> confirmAction(
    WidgetTester tester,
    Key buttonKey,
  ) async {
    await tester.tap(find.byKey(buttonKey));
    await tester.pump(const Duration(milliseconds: 300)); // dialog opens
    await tester.tap(find.byKey(const Key('historyEndSessionConfirmButton')));
    await tester.pump(const Duration(milliseconds: 300)); // dialog closes
    await settle(tester); // repository write + stream re-emit
  }

  testWidgets(
      'calendar marks the days with sessions (including a running one) '
      'and leaves other days unmarked', (tester) async {
    final today = dayKeyOf(DateTime.now());
    // A day of the current month without any session.
    final unmarkedDay = today.day > 15
        ? DateTime(today.year, today.month, 2)
        : DateTime(today.year, today.month, 28);

    final planId = await createPlan('Push day');
    await seedCompletedSession(
      planId: planId,
      startedAt: DateTime(today.year, today.month, today.day, 10),
      duration: const Duration(minutes: 30),
    );
    // A running session also marks its day (real clock, started now).
    await sessions.startSession(planId: planId);

    await pumpApp(tester);
    await navigateToHistory(tester);

    expect(
      find.byKey(Key('calendarDayMarker-${formatDayKey(today)}')),
      findsOneWidget,
      reason: 'both a completed and a running session happened today',
    );
    expect(
      find.byKey(Key('calendarDayMarker-${formatDayKey(unmarkedDay)}')),
      findsNothing,
    );

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'selecting a calendar day navigates to that day\'s sessions and '
      'from there into a session\'s details', (tester) async {
    final today = dayKeyOf(DateTime.now());
    final planId = await createPlan('Push day');
    final session = await seedCompletedSession(
      planId: planId,
      startedAt: DateTime(today.year, today.month, today.day, 10),
      duration: const Duration(minutes: 30),
    );

    await pumpApp(tester);
    await openHistoryTab(tester);

    // Day-level navigation: the day view lists the day's sessions (it does
    // not jump straight into one), outside the shell.
    await tester.tap(find.byKey(Key('calendarDay-${formatDayKey(today)}')));
    await settle(tester);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byKey(const Key('daySessionList')), findsOneWidget);
    expect(find.text('Push day'), findsOneWidget);

    // Selecting the session shows its details.
    await tester.tap(find.byKey(Key('historySessionTile-${session.id}')));
    await settle(tester);
    expect(find.byKey(const Key('historyDetailExerciseList')), findsOneWidget);
    expect(find.text('Push day'), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'calendar month navigation reveals markers of other months and '
      'navigates to their days', (tester) async {
    final today = dayKeyOf(DateTime.now());
    final lastMonth = DateTime(today.year, today.month - 1, 10);
    final planId = await createPlan('Push day');
    await seedCompletedSession(
      planId: planId,
      startedAt: DateTime(lastMonth.year, lastMonth.month, lastMonth.day, 9),
      duration: const Duration(minutes: 30),
    );

    await pumpApp(tester);
    await openHistoryTab(tester);

    // The previous month's session is not in the current grid yet…
    expect(
      find.byKey(Key('calendarDayMarker-${formatDayKey(lastMonth)}')),
      findsNothing,
    );
    // …navigating back one month reveals it, and the day opens its sessions.
    await tester.tap(find.byKey(const Key('calendarPreviousMonth')));
    await settle(tester);
    expect(
      find.byKey(Key('calendarDayMarker-${formatDayKey(lastMonth)}')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(Key('calendarDay-${formatDayKey(lastMonth)}')));
    await settle(tester);
    expect(find.byKey(const Key('daySessionList')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('daySessionList')),
        matching: find.text('Push day'),
      ),
      findsOneWidget,
    );

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'list renders sessions chronologically with plan name, performed '
      'exercises in performed order and total time', (tester) async {
    final today = dayKeyOf(DateTime.now());
    final pushPlan = await createPlan('Push day');
    final pullPlan = await createPlan('Pull day');
    final older = await seedCompletedSession(
      planId: pushPlan,
      startedAt: DateTime(today.year, today.month, today.day, 9),
      duration: const Duration(minutes: 30),
    );
    final newer = await seedCompletedSession(
      planId: pullPlan,
      startedAt: DateTime(today.year, today.month, today.day, 18),
      duration: const Duration(minutes: 45),
      reorder: true,
    );

    await pumpApp(tester);
    await openHistoryTab(tester);

    final newerTile = find.byKey(Key('historySessionTile-${newer.id}'));
    final olderTile = find.byKey(Key('historySessionTile-${older.id}'));
    expect(newerTile, findsOneWidget);
    expect(olderTile, findsOneWidget);

    // Chronological: newest first.
    expect(
      tester.getTopLeft(newerTile).dy,
      lessThan(tester.getTopLeft(olderTile).dy),
    );

    // Snapshot content: plan name, performed exercises in performed order
    // (the newer session was reordered during the session), total time.
    expect(
      find.descendant(of: newerTile, matching: find.text('Pull day')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: newerTile,
        matching: find.text('Plank · Bench press'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: newerTile, matching: find.text('Total 45:00')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: olderTile, matching: find.text('Push day')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: olderTile,
        matching: find.text('Bench press · Plank'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: olderTile, matching: find.text('Total 30:00')),
      findsOneWidget,
    );

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'running session is marked in progress and End records not-done sets '
      'as skipped without touching the plan', (tester) async {
    final planId = await createPlan('Push day');
    final session = await sessions.startSession(planId: planId);
    final detail = (await sessions.getSessionDetail(session.id))!;
    final bench = detail.exercises.first;
    await sessions.updatePerformedSet(
      bench.sets.first.id,
      actualReps: 6,
      status: PerformedSetStatus.done,
    );

    await pumpApp(tester);
    await navigateToHistory(tester); // cold-start redirect → in-workout

    // Marked as in progress, with Continue and End actions.
    expect(find.text('In progress'), findsOneWidget);
    expect(
      find.byKey(Key('historyContinueButton-${session.id}')),
      findsOneWidget,
    );
    expect(
      find.byKey(Key('historyEndSessionButton-${session.id}')),
      findsOneWidget,
    );

    // End with confirmation.
    await confirmAction(
      tester,
      Key('historyEndSessionButton-${session.id}'),
    );

    // The session is ended; the done set stays done, all not-done sets were
    // recorded as skipped; the plan is untouched.
    final persisted = (await sessions.getSessionDetail(session.id))!;
    expect(persisted.session.status, SessionStatus.ended);
    expect(
      persisted.exercises.first.sets.map((s) => s.status).toList(),
      [PerformedSetStatus.done, PerformedSetStatus.skipped],
    );
    expect(
      persisted.exercises.last.sets.single.status,
      PerformedSetStatus.skipped,
    );
    final planDetail = (await plans.getPlanDetail(planId))!;
    expect(
      planDetail.exercises.first.sets.map((s) => s.reps).toList(),
      [8, 10],
    );

    // No longer running → the marker and actions are gone.
    expect(find.text('In progress'), findsNothing);
    expect(
      find.byKey(Key('historyEndSessionButton-${session.id}')),
      findsNothing,
    );

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('running session Continue opens the in-workout screen',
      (tester) async {
    final planId = await createPlan('Push day');
    final session = await sessions.startSession(planId: planId);

    await pumpApp(tester);
    await navigateToHistory(tester);

    await tester.tap(find.byKey(Key('historyContinueButton-${session.id}')));
    await settle(tester);

    // In the in-workout flow (outside the shell), foreground service armed.
    expect(find.text('Workout'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(timer.calls, contains('startSession(${session.id})'));
    // The re-entry start is followed by the TASK-0019 notification update.
    expect(timer.calls.last, startsWith('updateSession('));

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('history is unaffected by later plan deletion (snapshot '
      'rendering)', (tester) async {
    final today = dayKeyOf(DateTime.now());
    final planId = await createPlan('Push day');
    await seedCompletedSession(
      planId: planId,
      startedAt: DateTime(today.year, today.month, today.day, 10),
      duration: const Duration(minutes: 30),
    );

    // Aggressive edits after the session: rename + delete the plan.
    await plans.renamePlan(planId, 'Renamed plan');
    await plans.deletePlan(planId);

    await pumpApp(tester);
    await openHistoryTab(tester);

    expect(find.text('Push day'), findsOneWidget);
    expect(find.text('Renamed plan'), findsNothing);
    expect(find.text('Bench press · Plank'), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });
}
