import 'package:anaboliq/data/database.dart';
import 'package:anaboliq/data/repositories/exercises_repository.dart';
import 'package:anaboliq/data/repositories/plans_repository.dart';
import 'package:anaboliq/data/tables/exercises.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  late ExercisesRepository exercises;
  late PlansRepository plans;

  setUp(() {
    db = createTestDatabase();
    exercises = ExercisesRepository(db);
    plans = PlansRepository(db);
  });
  tearDown(() => db.close());

  group('plan CRUD', () {
    test('createPlan persists the plan with incrementing positions',
        () async {
      final first = await plans.createPlan('Push day');
      final second = await plans.createPlan('Pull day');

      expect(first.name, 'Push day');
      expect(first.deletedAt, isNull);
      expect(second.id, isNot(first.id));
      final rows = await db.select(db.plans).get();
      expect(
        {for (final row in rows) row.name: row.position},
        {'Push day': 0, 'Pull day': 1},
      );
    });

    test('createPlan rejects empty names', () async {
      await expectLater(plans.createPlan('   '), throwsArgumentError);
    });

    test('watchPlans emits plans ordered by position and reacts to writes',
        () async {
      final events = <List<Plan>>[];
      final subscription = plans.watchPlans().listen(events.add);
      await pumpEventQueue();
      expect(events.single, isEmpty);

      final first = await plans.createPlan('Push day');
      final second = await plans.createPlan('Pull day');
      await pumpEventQueue();

      await plans.reorderPlans([second.id, first.id]);
      await pumpEventQueue();

      expect(events.last.map((p) => p.name).toList(),
          ['Pull day', 'Push day']);
      await subscription.cancel();
    });

    test('renamePlan updates the name', () async {
      final plan = await plans.createPlan('Push day');
      await plans.renamePlan(plan.id, 'Push day (new)');
      final row = await (db.select(db.plans)).getSingle();
      expect(row.name, 'Push day (new)');
    });

    test('reorderPlans rewrites positions to 0..n', () async {
      final a = await plans.createPlan('A');
      final b = await plans.createPlan('B');
      final c = await plans.createPlan('C');

      await plans.reorderPlans([c.id, a.id, b.id]);

      final detail = {
        for (final row in await db.select(db.plans).get()) row.id: row.position
      };
      expect(detail[c.id], 0);
      expect(detail[a.id], 1);
      expect(detail[b.id], 2);
    });

    test('deletePlan soft-deletes the plan and its planned exercises '
        'but keeps all rows in the DB', () async {
      final exercise =
          await exercises.createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
      final plan = await plans.createPlan('Leg day');
      final planned = await plans.addPlannedExercise(
        plan.id,
        exercise.id,
        sets: const [PlannedSetInput(reps: 5, weight: 100)],
      );

      await plans.deletePlan(plan.id);

      // Hidden from queries...
      expect(await plans.watchPlans().first, isEmpty);
      expect(await plans.getPlanDetail(plan.id), isNull);
      // ...but still present and marked deleted in the DB.
      final planRows = await db.select(db.plans).get();
      expect(planRows, hasLength(1));
      expect(planRows.single.deletedAt, isNotNull);
      final peRows = await db.select(db.plannedExercises).get();
      expect(peRows, hasLength(1));
      expect(peRows.single.id, planned.id);
      expect(peRows.single.deletedAt, isNotNull);
      // Planned sets stay in the DB (no soft-delete column of their own).
      expect(await db.select(db.plannedSets).get(), hasLength(1));
    });
  });

  group('planned exercises & sets', () {
    late Exercise exercise;
    late Plan plan;

    setUp(() async {
      exercise = await exercises.createExercise(
        name: 'Squat',
        trackingKind: TrackingKind.repsWeight,
      );
      plan = await plans.createPlan('Leg day');
    });

    test('addPlannedExercise persists exercises and sets in order',
        () async {
      await plans.addPlannedExercise(
        plan.id,
        exercise.id,
        sets: const [
          PlannedSetInput(reps: 5, weight: 100),
          PlannedSetInput(reps: 5, weight: 100),
        ],
      );
      final timeExercise = await exercises.createExercise(
        name: 'Plank',
        trackingKind: TrackingKind.time,
      );
      await plans.addPlannedExercise(
        plan.id,
        timeExercise.id,
        sets: const [PlannedSetInput(durationSeconds: 60)],
      );

      final detail = (await plans.watchPlanDetail(plan.id).first)!;
      expect(detail.plan.id, plan.id);
      expect(detail.exercises, hasLength(2));
      expect(
        detail.exercises.map((e) => e.exercise.name).toList(),
        ['Squat', 'Plank'],
      );
      final squat = detail.exercises.first;
      expect(squat.plannedExercise.position, 0);
      expect(squat.sets.map((s) => s.position).toList(), [0, 1]);
      expect(squat.sets.first.reps, 5);
      expect(squat.sets.first.weight, 100);
      expect(detail.exercises.last.sets.single.durationSeconds, 60);
    });

    test('watchPlanDetail emits null for missing or deleted plans',
        () async {
      expect(await plans.watchPlanDetail('does-not-exist').first, isNull);
      await plans.deletePlan(plan.id);
      expect(await plans.watchPlanDetail(plan.id).first, isNull);
    });

    test('deletePlannedExercise hides it from the detail but keeps rows',
        () async {
      final planned = await plans.addPlannedExercise(
        plan.id,
        exercise.id,
        sets: const [PlannedSetInput(reps: 8)],
      );

      await plans.deletePlannedExercise(planned.id);

      final detail = (await plans.watchPlanDetail(plan.id).first)!;
      expect(detail.exercises, isEmpty);
      final peRows = await db.select(db.plannedExercises).get();
      expect(peRows.single.deletedAt, isNotNull);
      expect(await db.select(db.plannedSets).get(), hasLength(1));
    });

    test('reorderPlannedExercises rewrites positions', () async {
      final second = await plans.addPlannedExercise(plan.id, exercise.id);
      final first = await plans.addPlannedExercise(plan.id, exercise.id);
      await plans.reorderPlannedExercises(plan.id, [first.id, second.id]);

      final positions = {
        for (final row in await db.select(db.plannedExercises).get())
          row.id: row.position,
      };
      expect(positions[first.id], 0);
      expect(positions[second.id], 1);
    });

    test('addPlannedSet appends at the end', () async {
      final planned = await plans.addPlannedExercise(
        plan.id,
        exercise.id,
        sets: const [PlannedSetInput(reps: 5)],
      );

      final added =
          await plans.addPlannedSet(planned.id, const PlannedSetInput(reps: 3));
      expect(added.position, 1);
      final sets = await db.select(db.plannedSets).get();
      expect(sets.map((s) => s.position), everyElement(isNotNull));
      expect(sets.map((s) => s.reps), containsAllInOrder([5, 3]));
    });

    test('updatePlannedSet writes values, leaves others untouched',
        () async {
      final planned = await plans.addPlannedExercise(
        plan.id,
        exercise.id,
        sets: const [PlannedSetInput(reps: 5, weight: 100)],
      );
      final setId =
          (await db.select(db.plannedSets).get()).single.id;

      await plans.updatePlannedSet(setId, reps: 6);

      final row = await (db.select(db.plannedSets)).getSingle();
      expect(row.reps, 6);
      expect(row.weight, 100);
      expect(planned.id, isNotNull);
    });

    test('deletePlannedSet removes the row and closes position gaps',
        () async {
      final planned = await plans.addPlannedExercise(
        plan.id,
        exercise.id,
        sets: const [
          PlannedSetInput(reps: 5),
          PlannedSetInput(reps: 6),
          PlannedSetInput(reps: 7),
        ],
      );
      final sets = await db.select(db.plannedSets).get();
      final middle = sets.singleWhere((s) => s.reps == 6);

      await plans.deletePlannedSet(middle.id);

      final remaining = await db.select(db.plannedSets).get();
      expect(remaining.map((s) => s.reps), unorderedEquals([5, 7]));
      expect(
        remaining.map((s) => s.position),
        unorderedEquals([0, 1]),
      );
      expect(planned.id, isNotNull);
    });
  });
}
