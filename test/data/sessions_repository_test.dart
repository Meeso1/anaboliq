import 'package:anaboliq/data/database.dart';
import 'package:anaboliq/data/repositories/exercises_repository.dart';
import 'package:anaboliq/data/repositories/plans_repository.dart';
import 'package:anaboliq/data/repositories/sessions_repository.dart';
import 'package:anaboliq/data/tables/exercises.dart';
import 'package:anaboliq/data/tables/performed_sets.dart';
import 'package:anaboliq/data/tables/sessions.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  late ExercisesRepository exercises;
  late PlansRepository plans;
  late SessionsRepository sessions;

  // Deterministic clock: one minute per call, so started/finished timestamps
  // are distinct and ordered in tests.
  var fakeNow = DateTime.utc(2026, 11, 6, 18, 0, 0);

  setUp(() {
    fakeNow = DateTime.utc(2026, 11, 6, 18, 0, 0);
    db = createTestDatabase();
    exercises = ExercisesRepository(db);
    plans = PlansRepository(db);
    sessions = SessionsRepository(db, now: () => fakeNow);
  });
  tearDown(() => db.close());

  DateTime advanceMinute() => fakeNow = fakeNow.add(const Duration(minutes: 1));

  /// Standard fixture: plan "Push day" with a reps+weight exercise (2 sets)
  /// and a time-based exercise (1 set).
  Future<(Plan, PlannedExercise, PlannedExercise)> seedPlan() async {
    final bench = await exercises.createExercise(
      name: 'Bench press',
      trackingKind: TrackingKind.repsWeight,
    );
    final plank = await exercises.createExercise(
      name: 'Plank',
      trackingKind: TrackingKind.time,
    );
    final plan = await plans.createPlan('Push day');
    final benchEntry = await plans.addPlannedExercise(
      plan.id,
      bench.id,
      sets: const [
        PlannedSetInput(reps: 8, weight: 60),
        PlannedSetInput(reps: 10, weight: 60),
      ],
    );
    final plankEntry = await plans.addPlannedExercise(
      plan.id,
      plank.id,
      sets: const [PlannedSetInput(durationSeconds: 60)],
    );
    return (plan, benchEntry, plankEntry);
  }

  group('session snapshot at start', () {
    test('startSession copies plan name, exercises and sets', () async {
      final (plan, _, _) = await seedPlan();
      advanceMinute();

      final session = await sessions.startSession(planId: plan.id);

      expect(session.planId, plan.id);
      expect(session.planNameSnapshot, 'Push day');
      expect(session.status, SessionStatus.running);
      expect(session.startedAt, fakeNow.millisecondsSinceEpoch);
      expect(session.finishedAt, isNull);
      expect(session.deletedAt, isNull);

      final detail = (await sessions.getSessionDetail(session.id))!;
      expect(detail.exercises, hasLength(2));
      final bench = detail.exercises.first;
      expect(bench.exercise.name, 'Bench press');
      expect(bench.performedExercise.plannedExerciseId, isNotNull);
      expect(bench.performedExercise.position, 0);
      expect(
        bench.sets.map((s) => (s.plannedReps, s.plannedWeight)).toList(),
        [(8, 60.0), (10, 60.0)],
      );
      // Copied sets are neither done nor skipped yet.
      expect(bench.sets.map((s) => s.status),
          everyElement(PerformedSetStatus.pending));
      expect(bench.sets.first.plannedSetId, isNotNull);
      expect(bench.sets.map((s) => s.actualReps), everyElement(isNull));

      final plank = detail.exercises.last;
      expect(plank.sets.single.plannedDurationSeconds, 60);
    });

    test('snapshot is independent of later plan edits and deletion',
        () async {
      final (plan, benchEntry, plankEntry) = await seedPlan();
      advanceMinute();
      final session = await sessions.startSession(planId: plan.id);

      // Edit the plan aggressively after the session started.
      await plans.renamePlan(plan.id, 'Renamed plan');
      final plannedSets = await db.select(db.plannedSets).get();
      await plans.updatePlannedSet(plannedSets.first.id, reps: 42);
      await plans.addPlannedSet(
        benchEntry.id,
        const PlannedSetInput(reps: 12, weight: 70),
      );
      await plans.deletePlannedExercise(plankEntry.id);
      await plans.deletePlan(plan.id);

      final detail = (await sessions.getSessionDetail(session.id))!;
      // Name snapshot stays, referenced exercise still resolves, and the
      // copied sets keep their original planned values.
      expect(detail.session.planNameSnapshot, 'Push day');
      expect(detail.session.planId, plan.id);
      expect(detail.exercises, hasLength(2));
      expect(detail.exercises.last.exercise.name, 'Plank');
      expect(detail.exercises.first.sets.first.plannedReps, 8);
      expect(detail.exercises.first.sets, hasLength(2));
    });
  });

  group('session lifecycle', () {
    test('completeSession writes performed values back to the plan',
        () async {
      final (plan, benchEntry, plankEntry) = await seedPlan();
      advanceMinute();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      final benchSets = detail.exercises.first.sets;
      final plankSet = detail.exercises.last.sets.single;

      // Bench: set 1 done with actual values, set 2 skipped, plus a set
      // added during the session that is also done.
      advanceMinute();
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
      final added = await sessions.addPerformedSet(
        detail.exercises.first.performedExercise.id,
        reps: 5,
        weight: 60.0,
      );
      await sessions.updatePerformedSet(
        added.id,
        status: PerformedSetStatus.done,
      );
      // Plank done earlier than planned.
      await sessions.updatePerformedSet(
        plankSet.id,
        actualDurationSeconds: 55,
        status: PerformedSetStatus.done,
      );

      advanceMinute();
      await sessions.completeSession(session.id);

      final finished = (await sessions.getSession(session.id))!;
      expect(finished.status, SessionStatus.completed);
      expect(finished.finishedAt, fakeNow.millisecondsSinceEpoch);

      // The plan now reflects what was performed.
      final planDetail = (await plans.getPlanDetail(plan.id))!;
      expect(planDetail.plan.name, 'Push day');
      final benchInPlan = planDetail.exercises
          .singleWhere((e) => e.plannedExercise.id == benchEntry.id);
      // Set 1: actual values written over the planned values.
      expect(benchInPlan.sets[0].reps, 7);
      expect(benchInPlan.sets[0].weight, 62.5);
      // Set 2 was skipped — planned values unchanged.
      expect(benchInPlan.sets[1].reps, 10);
      expect(benchInPlan.sets[1].weight, 60.0);
      // The set added during the session was persisted to the plan, appended
      // at the end.
      expect(benchInPlan.sets, hasLength(3));
      expect(benchInPlan.sets[2].reps, 5);
      expect(benchInPlan.sets[2].weight, 60.0);
      expect(benchInPlan.sets.map((s) => s.position), [0, 1, 2]);
      // The plan's exercise order was not changed by saving.
      expect(
        planDetail.exercises.map((e) => e.plannedExercise.id).toList(),
        [benchEntry.id, plankEntry.id],
      );
      final plankInPlan = planDetail.exercises
          .singleWhere((e) => e.plannedExercise.id == plankEntry.id);
      expect(plankInPlan.sets.single.durationSeconds, 55);
    });

    test('completeSession does not update the plan for not-done exercises',
        () async {
      final (plan, _, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);

      // Nothing done — completing still works and writes nothing back.
      await sessions.completeSession(session.id);

      final planDetail = (await plans.getPlanDetail(plan.id))!;
      final sets = planDetail.exercises.expand((e) => e.sets).toList();
      expect(sets.map((s) => s.reps), unorderedEquals([8, 10, null]));
      expect(sets.map((s) => s.durationSeconds), contains(60));
    });

    test('completeSession skips save-back for soft-deleted plan entries',
        () async {
      final (plan, benchEntry, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      await sessions.updatePerformedSet(
        detail.exercises.first.sets.first.id,
        actualReps: 7,
        status: PerformedSetStatus.done,
      );

      // The user deleted the plan (and thereby the entry) mid-session.
      await plans.deletePlan(plan.id);
      await sessions.completeSession(session.id);

      final savedSets = await db.select(db.plannedSets).get();
      // Unchanged: 8 / 10 / 60 — no performed values were written back.
      expect(
        savedSets.map((s) => (s.reps, s.durationSeconds)).toSet(),
        {(8, null), (10, null), (null, 60)},
      );
      expect(benchEntry.id, isNotNull);
    });

    test('endSession marks not-done sets skipped and leaves the plan alone',
        () async {
      final (plan, benchEntry, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      final benchSets = detail.exercises.first.sets;

      await sessions.updatePerformedSet(
        benchSets[0].id,
        actualReps: 6,
        status: PerformedSetStatus.done,
      );
      // benchSets[1] stays pending; plank set stays pending too.
      advanceMinute();
      await sessions.endSession(session.id);

      final finished = (await sessions.getSession(session.id))!;
      expect(finished.status, SessionStatus.ended);
      expect(finished.finishedAt, fakeNow.millisecondsSinceEpoch);

      final setRows = await db.select(db.performedSets).get();
      final statuses = {
        for (final row in setRows) row.id: row.status,
      };
      expect(statuses[benchSets[0].id], PerformedSetStatus.done);
      expect(statuses[benchSets[1].id], PerformedSetStatus.skipped);
      expect(
        statuses[detail.exercises.last.sets.single.id],
        PerformedSetStatus.skipped,
      );

      // The plan is not updated when ending.
      final planDetail = (await plans.getPlanDetail(plan.id))!;
      final sets = planDetail.exercises
          .singleWhere((e) => e.plannedExercise.id == benchEntry.id)
          .sets;
      expect(sets.map((s) => s.reps).toList(), [8, 10]);
    });

    test('only running sessions can be completed or ended', () async {
      final (plan, _, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);

      await sessions.completeSession(session.id);
      await expectLater(
        sessions.completeSession(session.id),
        throwsStateError,
      );
      await expectLater(sessions.endSession(session.id), throwsStateError);
    });

    test('startSession rejects unknown or deleted plans', () async {
      await expectLater(
        sessions.startSession(planId: 'does-not-exist'),
        throwsStateError,
      );
      final plan = await plans.createPlan('Gone');
      await plans.deletePlan(plan.id);
      await expectLater(
        sessions.startSession(planId: plan.id),
        throwsStateError,
      );
    });

    test('getRunningSession returns the newest running session', () async {
      final (plan, _, _) = await seedPlan();
      expect(await sessions.getRunningSession(), isNull);

      final first = await sessions.startSession(planId: plan.id);
      advanceMinute();
      final second = await sessions.startSession(planId: plan.id);

      final running = await sessions.getRunningSession();
      expect(running!.id, second.id);
      expect(first.id, isNot(second.id));

      await sessions.completeSession(second.id);
      expect((await sessions.getRunningSession())!.id, first.id);
    });

    test('watchSessions emits all statuses, newest first, skipping deleted',
        () async {
      final (plan, _, _) = await seedPlan();
      final events = <List<Session>>[];
      final subscription = sessions.watchSessions().listen(events.add);
      await pumpEventQueue();
      expect(events.single, isEmpty);

      final completed = await sessions.startSession(planId: plan.id);
      advanceMinute();
      await sessions.completeSession(completed.id);
      advanceMinute();
      final ended = await sessions.startSession(planId: plan.id);
      advanceMinute();
      await sessions.endSession(ended.id);
      advanceMinute();
      final running = await sessions.startSession(planId: plan.id);
      advanceMinute();
      final deleted = await sessions.startSession(planId: plan.id);
      await sessions.softDeleteSession(deleted.id);
      await pumpEventQueue();

      final visible = events.last;
      expect(
        visible.map((s) => s.id).toList(),
        [running.id, ended.id, completed.id],
        reason: 'newest first, soft-deleted session hidden',
      );
      await subscription.cancel();
    });
  });

  group('history overview (TASK-0003)', () {
    test('watchSessionHistory emits newest first with performed order and '
        'resolves soft-deleted exercises', () async {
      final (plan, _, plankEntry) = await seedPlan();
      final first = await sessions.startSession(planId: plan.id);
      final firstDetail = (await sessions.getSessionDetail(first.id))!;
      await sessions.updatePerformedSet(
        firstDetail.exercises.first.sets.first.id,
        actualReps: 6,
        status: PerformedSetStatus.done,
      );
      await sessions.completeSession(first.id);

      advanceMinute();
      final second = await sessions.startSession(planId: plan.id);
      // Reorder the second session so the performed order differs from the
      // plan order.
      final secondDetail = (await sessions.getSessionDetail(second.id))!;
      await sessions.reorderPerformedExercises(
        second.id,
        secondDetail.exercises
            .map((e) => e.performedExercise.id)
            .toList()
            .reversed
            .toList(),
      );
      await sessions.endSession(second.id);

      // The exercise definition is soft-deleted after the fact — history
      // must still resolve it (sessions keep referencing it, ADR-0002).
      await exercises.softDeleteExercise(plankEntry.exerciseId);

      final overview = await sessions.watchSessionHistory().first;
      expect(
        overview.map((d) => d.session.id).toList(),
        [second.id, first.id],
        reason: 'newest first, both statuses included',
      );
      expect(
        overview.first.exercises.map((e) => e.exercise.name).toList(),
        ['Plank', 'Bench press'],
        reason:
            'performed order incl. session reordering; soft-deleted exercise '
            'still resolves',
      );
      expect(
        overview.first.exercises.first.sets.map((s) => s.status).toList(),
        [PerformedSetStatus.skipped],
        reason: 'ending recorded the not-done set as skipped',
      );
      expect(
        overview.last.exercises.first.sets.map((s) => s.status).toList(),
        [PerformedSetStatus.done, PerformedSetStatus.pending],
        reason: 'completing does not invent resolutions for pending sets',
      );
      expect(overview.first.session.planNameSnapshot, 'Push day');
    });

    test('watchSessionHistory hides soft-deleted sessions and emits live',
        () async {
      final (plan, _, _) = await seedPlan();
      final events = <List<SessionDetail>>[];
      final subscription = sessions.watchSessionHistory().listen(events.add);
      await pumpEventQueue();
      expect(events.single, isEmpty);

      final session = await sessions.startSession(planId: plan.id);
      await pumpEventQueue();
      expect(events.last, hasLength(1));
      expect(events.last.single.exercises, hasLength(2));

      await sessions.softDeleteSession(session.id);
      await pumpEventQueue();
      expect(events.last, isEmpty);
      await subscription.cancel();
    });
  });

  group('in-session mutations', () {
    test('removePerformedExercise deletes the exercise and its sets',
        () async {
      final (plan, _, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      final bench = detail.exercises.first;

      await sessions.removePerformedExercise(bench.performedExercise.id);

      expect(
        await db.select(db.performedExercises).get(),
        hasLength(1),
      );
      expect(await db.select(db.performedSets).get(), hasLength(1),
          reason: 'sets cascade away with their parent');
    });

    test('reorderPerformedExercises rewrites positions', () async {
      final (plan, _, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      final ids = detail.exercises.map((e) => e.performedExercise.id).toList();

      await sessions.reorderPerformedExercises(session.id, ids.reversed.toList());

      final rows = await db.select(db.performedExercises).get();
      final positions = {
        for (final row in rows) row.id: row.position,
      };
      expect(positions[ids.first], 1);
      expect(positions[ids.last], 0);
    });

    test('addPerformedSet appends an unmapped pending set', () async {
      final (plan, _, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      final bench = detail.exercises.first;

      final added = await sessions.addPerformedSet(
        bench.performedExercise.id,
        reps: 6,
        weight: 60.0,
      );

      expect(added.position, 2, reason: 'bench had 2 copied sets');
      expect(added.plannedSetId, isNull);
      expect(added.status, PerformedSetStatus.pending);
      expect(added.plannedReps, 6);
      expect(added.actualReps, isNull);
    });

    test('softDeleteSession hides it from queries but keeps the row',
        () async {
      final (plan, _, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);

      await sessions.softDeleteSession(session.id);

      expect(await sessions.watchSessions().first, isEmpty);
      final rows = await db.select(db.sessions).get();
      expect(rows.single.deletedAt, isNotNull);
    });
  });

  group('last performed values (TASK-0016)', () {
    /// Marks a performed set done with the given actual values (omitted
    /// columns stay null, like the UI logging nothing for them).
    Future<void> markDone(
      String setId, {
      int? reps,
      int? durationSeconds,
      double? distance,
      double? weight,
    }) {
      return sessions.updatePerformedSet(
        setId,
        actualReps: reps,
        actualDurationSeconds: durationSeconds,
        actualDistance: distance,
        actualWeight: weight,
        status: PerformedSetStatus.done,
      );
    }

    test('returns null when the exercise was never performed', () async {
      final (_, benchEntry, _) = await seedPlan();
      expect(
        await sessions.getLatestPerformedValues(benchEntry.exerciseId),
        isNull,
      );
    });

    test('a session with only pending/skipped sets yields null', () async {
      final (plan, benchEntry, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      for (final set in detail.exercises.first.sets) {
        await sessions.skipPerformedSet(set.id);
      }

      expect(
        await sessions.getLatestPerformedValues(benchEntry.exerciseId),
        isNull,
        reason: 'no done set exists, running or not',
      );
    });

    test('returns the last done set\'s actual values (highest position)',
        () async {
      final (plan, benchEntry, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      final benchSets = detail.exercises.first.sets;
      await markDone(benchSets[0].id, reps: 8, weight: 60);
      await markDone(benchSets[1].id, reps: 6, weight: 70);

      final last =
          (await sessions.getLatestPerformedValues(benchEntry.exerciseId))!;
      expect(last.reps, 6, reason: 'the latest done set in performed order');
      expect(last.weight, 70);
      expect(last.durationSeconds, isNull);
      expect(last.distance, isNull);
    });

    test('null actuals fall back to the done set\'s planned values',
        () async {
      final (plan, benchEntry, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      // Marked done without logging anything: the copied planned values
      // (8 reps @ 60 kg) are the performed values.
      await markDone(detail.exercises.first.sets[0].id);

      final last =
          (await sessions.getLatestPerformedValues(benchEntry.exerciseId))!;
      expect(last.reps, 8);
      expect(last.weight, 60);
    });

    test('skipped sets are ignored even at the highest position', () async {
      final (plan, benchEntry, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      final benchSets = detail.exercises.first.sets;
      await markDone(benchSets[0].id, reps: 5, weight: 50);
      await sessions.skipPerformedSet(benchSets[1].id);

      final last =
          (await sessions.getLatestPerformedValues(benchEntry.exerciseId))!;
      expect(last.reps, 5);
      expect(last.weight, 50);
    });

    test('the most recent session with a done set wins', () async {
      final (plan, benchEntry, _) = await seedPlan();
      final first = await sessions.startSession(planId: plan.id);
      final firstDetail = (await sessions.getSessionDetail(first.id))!;
      await markDone(firstDetail.exercises.first.sets[0].id,
          reps: 9, weight: 61);
      advanceMinute();

      final second = await sessions.startSession(planId: plan.id);
      final secondDetail = (await sessions.getSessionDetail(second.id))!;
      await markDone(secondDetail.exercises.first.sets[0].id,
          reps: 7, weight: 65);

      final last =
          (await sessions.getLatestPerformedValues(benchEntry.exerciseId))!;
      expect(last.reps, 7);
      expect(last.weight, 65);
    });

    test(
        'a newer session without done sets does not shadow an older '
        'session\'s done sets', () async {
      final (plan, benchEntry, _) = await seedPlan();
      final first = await sessions.startSession(planId: plan.id);
      final firstDetail = (await sessions.getSessionDetail(first.id))!;
      await markDone(firstDetail.exercises.first.sets[0].id,
          reps: 9, weight: 61);
      advanceMinute();

      final second = await sessions.startSession(planId: plan.id);
      final secondDetail = (await sessions.getSessionDetail(second.id))!;
      for (final set in secondDetail.exercises.first.sets) {
        await sessions.skipPerformedSet(set.id);
      }

      final last =
          (await sessions.getLatestPerformedValues(benchEntry.exerciseId))!;
      expect(last.reps, 9);
      expect(last.weight, 61);
    });

    test('ended sessions count when they contain a done set', () async {
      final (plan, benchEntry, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      await markDone(detail.exercises.first.sets[0].id,
          reps: 10, weight: 55);
      advanceMinute();
      await sessions.endSession(session.id);

      final last =
          (await sessions.getLatestPerformedValues(benchEntry.exerciseId))!;
      expect(last.reps, 10);
      expect(last.weight, 55);
    });

    test('completed sessions count when they contain a done set', () async {
      final (plan, benchEntry, _) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      await markDone(detail.exercises.first.sets[0].id,
          reps: 10, weight: 55);
      advanceMinute();
      await sessions.completeSession(session.id);

      final last =
          (await sessions.getLatestPerformedValues(benchEntry.exerciseId))!;
      expect(last.reps, 10);
      expect(last.weight, 55);
    });

    test('soft-deleted sessions are ignored', () async {
      final (plan, benchEntry, _) = await seedPlan();
      final first = await sessions.startSession(planId: plan.id);
      final firstDetail = (await sessions.getSessionDetail(first.id))!;
      await markDone(firstDetail.exercises.first.sets[0].id,
          reps: 9, weight: 61);
      advanceMinute();

      final second = await sessions.startSession(planId: plan.id);
      final secondDetail = (await sessions.getSessionDetail(second.id))!;
      await markDone(secondDetail.exercises.first.sets[0].id,
          reps: 7, weight: 65);
      await sessions.softDeleteSession(second.id);

      final last =
          (await sessions.getLatestPerformedValues(benchEntry.exerciseId))!;
      expect(last.reps, 9, reason: 'the deleted session does not count');
      expect(last.weight, 61);
    });

    test('time-based sets resolve the duration only', () async {
      final (plan, _, plankEntry) = await seedPlan();
      final session = await sessions.startSession(planId: plan.id);
      final detail = (await sessions.getSessionDetail(session.id))!;
      await markDone(detail.exercises.last.sets.single.id,
          durationSeconds: 55);

      final last =
          (await sessions.getLatestPerformedValues(plankEntry.exerciseId))!;
      expect(last.durationSeconds, 55);
      expect(last.reps, isNull);
      expect(last.weight, isNull);
      expect(last.distance, isNull);
    });
  });
}
