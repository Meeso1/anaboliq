import 'package:anaboliq/app.dart';
import 'package:anaboliq/data/database.dart';
import 'package:anaboliq/data/providers.dart';
import 'package:anaboliq/data/repositories/exercises_repository.dart';
import 'package:anaboliq/data/repositories/plans_repository.dart';
import 'package:anaboliq/data/repositories/sessions_repository.dart';
import 'package:anaboliq/data/tables/exercises.dart';
import 'package:anaboliq/data/tables/performed_sets.dart';
import 'package:anaboliq/features/plans/widgets/plan_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Widget tests for the plan management screen (TASK-0001): plan selection,
/// the explicit reorder modes (unified icon + bottom-bar placement,
/// TASK-0017), delete confirmations (plan actions behind the plan-name
/// long-press, TASK-0022), the add-exercise flow through the TASK-0005
/// picker (last-performed default set + immediate editor, TASK-0015/0016),
/// the compact name + set-count exercise tiles (TASK-0014) and the set
/// editor ("Add set" stages the same shared defaults, TASK-0023).
void main() {
  late AppDatabase db;
  late ExercisesRepository exercises;
  late PlansRepository plans;
  late SessionsRepository sessions;

  setUp(() {
    db = createTestDatabase();
    exercises = ExercisesRepository(db);
    plans = PlansRepository(db);
    sessions = SessionsRepository(db);
  });
  tearDown(() => db.close());

  /// Pumps the real app (shell + router) against the in-memory test database.
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const AnaboliqApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Opens the plan actions sheet via the long-press on the plan name
  /// (TASK-0022 flow) and taps the given action entry: 'rename', 'reorder'
  /// or 'delete' (keyed as planActionRename/… in the sheet).
  Future<void> openPlanActions(
    WidgetTester tester,
    String planName,
    String planId,
    String action,
  ) async {
    final capitalized =
        '${action.substring(0, 1).toUpperCase()}${action.substring(1)}';
    await tester.longPress(find.text(planName));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('planAction$capitalized-$planId')));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'plan selection switches the exercise list below the carousel',
      (tester) async {
    final squat = await exercises
        .createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
    final plank =
        await exercises.createExercise(name: 'Plank', trackingKind: TrackingKind.time);
    final push = await plans.createPlan('Push day');
    final legs = await plans.createPlan('Leg day');
    await plans.addPlannedExercise(push.id, squat.id);
    await plans.addPlannedExercise(legs.id, plank.id);

    await pumpApp(tester);

    // The first plan is selected by default; the list shows its exercise.
    expect(find.byKey(Key('planCard-${push.id}')), findsOneWidget);
    expect(find.byKey(Key('planCard-${legs.id}')), findsOneWidget);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('Plank'), findsNothing);

    // Selecting the second plan switches the exercise list.
    await tester.tap(find.byKey(Key('planCard-${legs.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Plank'), findsOneWidget);
    expect(find.text('Squat'), findsNothing);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'exercise reordering only happens inside the explicit reorder mode',
      (tester) async {
    final squat = await exercises
        .createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
    final bench = await exercises.createExercise(
        name: 'Bench press', trackingKind: TrackingKind.repsWeight);
    final dead = await exercises
        .createExercise(name: 'Deadlift', trackingKind: TrackingKind.repsWeight);
    final plan = await plans.createPlan('Full body');
    final s1 = await plans.addPlannedExercise(plan.id, squat.id);
    final s2 = await plans.addPlannedExercise(plan.id, bench.id);
    final s3 = await plans.addPlannedExercise(plan.id, dead.id);

    await pumpApp(tester);

    // Outside the reorder mode there are no drag handles, and dragging a
    // tile does not reorder anything.
    expect(find.byIcon(Icons.drag_handle), findsNothing);
    await tester.drag(
        find.byKey(Key('plannedExerciseTile-${s1.id}')), const Offset(0, 120));
    await tester.pumpAndSettle();
    var order = (await plans.getPlanDetail(plan.id))!
        .exercises
        .map((e) => e.plannedExercise.id)
        .toList();
    expect(order, [s1.id, s2.id, s3.id]);

    // Enter the reorder mode: drag handles appear (one per exercise).
    await tester.tap(find.byKey(const Key('exercisesReorderToggle')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.drag_handle), findsNWidgets(3));

    // Drag the first exercise one row down; the new order persists.
    await dragBelow(
      tester,
      Key('plannedExerciseReorderHandle-${s1.id}'),
      Key('plannedExerciseReorderHandle-${s2.id}'),
    );
    order = (await plans.getPlanDetail(plan.id))!
        .exercises
        .map((e) => e.plannedExercise.id)
        .toList();
    expect(order, [s2.id, s1.id, s3.id]);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'plan reordering only happens inside the explicit reorder mode',
      (tester) async {
    final alpha = await plans.createPlan('Alpha');
    final beta = await plans.createPlan('Beta');
    final gamma = await plans.createPlan('Gamma');

    await pumpApp(tester);

    // The carousel shows no drag handles outside the reorder mode, and the
    // reorder entry lives behind the long-press on the plan name (TASK-0022).
    expect(find.byIcon(Icons.drag_handle), findsNothing);
    expect(find.byKey(Key('planCard-${alpha.id}')), findsOneWidget);
    await openPlanActions(tester, 'Alpha', alpha.id, 'reorder');

    // Entering the mode replaces the carousel with a vertical reorder list.
    expect(find.byKey(Key('planReorderHandle-${alpha.id}')), findsOneWidget);
    expect(find.byKey(Key('planCard-${alpha.id}')), findsNothing);

    // Drag Alpha below Beta; the new order persists in the database.
    await dragBelow(
      tester,
      Key('planReorderHandle-${alpha.id}'),
      Key('planReorderHandle-${beta.id}'),
    );
    final rows = await db.select(db.plans).get();
    final order =
        (rows.toList()..sort((a, b) => a.position.compareTo(b.position)))
            .map((p) => p.id)
            .toList();
    expect(order, [beta.id, alpha.id, gamma.id]);

    // Leaving the mode brings the carousel back (with the new order).
    await tester.tap(find.byKey(const Key('plansReorderDone')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('planCard-${alpha.id}')), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle), findsNothing);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'TASK-0017: both reorder entries use the same icon and the '
      'exercise-reorder toggle sits in the bottom action bar', (tester) async {
    final squat = await exercises
        .createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
    final bench = await exercises.createExercise(
        name: 'Bench press', trackingKind: TrackingKind.repsWeight);
    final push = await plans.createPlan('Push day');
    // A second plan so the actions sheet offers the plan-reorder entry.
    await plans.createPlan('Leg day');
    await plans.addPlannedExercise(push.id, squat.id);
    await plans.addPlannedExercise(push.id, bench.id);

    await pumpApp(tester);

    // The exercise-reorder toggle is part of the bottom action bar, next to
    // the add-exercise button — not in the app bar.
    expect(
      find.descendant(
        of: find.byKey(const Key('planActionBar')),
        matching: find.byKey(const Key('exercisesReorderToggle')),
      ),
      findsOneWidget,
    );
    final exerciseToggle = tester.widget<IconButton>(
      find.byKey(const Key('exercisesReorderToggle')),
    );
    expect((exerciseToggle.icon as Icon).icon, Icons.reorder);

    // The old app-bar plan-reorder toggle is gone; the plan reorder entry
    // lives in the long-press actions sheet and uses the SAME icon.
    expect(find.byKey(const Key('plansReorderToggle')), findsNothing);
    await tester.longPress(find.text('Push day'));
    await tester.pumpAndSettle();
    final reorderEntry = tester.widget<ListTile>(
      find.byKey(Key('planActionReorder-${push.id}')),
    );
    expect((reorderEntry.leading as Icon).icon, Icons.reorder);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'deleting a plan requires confirmation: cancel keeps it, confirm '
      'soft-deletes it with its exercises', (tester) async {
    final squat = await exercises
        .createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
    final plan = await plans.createPlan('Push day');
    await plans.addPlannedExercise(plan.id, squat.id);

    await pumpApp(tester);

    // Cancel keeps the plan (and its exercises) untouched.
    await openPlanActions(tester, 'Push day', plan.id, 'delete');
    expect(find.text('Delete "Push day"?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Push day'), findsOneWidget);
    expect((await db.select(db.plans).get()).single.deletedAt, isNull);
    expect((await db.select(db.plannedExercises).get()).single.deletedAt,
        isNull);

    // Confirming soft-deletes the plan and its planned exercises.
    await openPlanActions(tester, 'Push day', plan.id, 'delete');
    await tester.tap(find.byKey(const Key('deletePlanConfirmButton')));
    await tester.pumpAndSettle();

    // The empty state shows; the rows stay in the database, marked deleted.
    expect(find.textContaining('No plans yet'), findsOneWidget);
    final planRows = await db.select(db.plans).get();
    expect(planRows, hasLength(1));
    expect(planRows.single.deletedAt, isNotNull);
    expect((await db.select(db.plannedExercises).get()).single.deletedAt,
        isNotNull);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'removing an exercise from the plan requires confirmation; the '
      'library entry is untouched', (tester) async {
    final squat = await exercises
        .createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
    final bench = await exercises.createExercise(
        name: 'Bench press', trackingKind: TrackingKind.repsWeight);
    final plan = await plans.createPlan('Push day');
    final pe = await plans.addPlannedExercise(plan.id, squat.id);
    await plans.addPlannedExercise(plan.id, bench.id);

    await pumpApp(tester);

    // Cancel keeps the exercise in the plan.
    await tester.tap(find.byKey(Key('plannedExerciseDeleteButton-${pe.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Remove "Squat" from the plan?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Squat'), findsOneWidget);
    expect(
        (await db.select(db.plannedExercises).get())
            .singleWhere((r) => r.id == pe.id)
            .deletedAt,
        isNull);

    // Confirming soft-deletes the planned exercise only.
    await tester.tap(find.byKey(Key('plannedExerciseDeleteButton-${pe.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plannedExerciseDeleteConfirmButton')));
    await tester.pumpAndSettle();

    expect(find.text('Squat'), findsNothing);
    expect(find.text('Bench press'), findsOneWidget);
    final rows = await db.select(db.plannedExercises).get();
    expect(rows.singleWhere((r) => r.id == pe.id).deletedAt, isNotNull);
    expect(
        (await db.select(db.exercises).get())
            .singleWhere((r) => r.id == squat.id)
            .deletedAt,
        isNull);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'add-exercise flow: picking an exercise creates one default set and '
      'opens the set editor right away (TASK-0015)', (tester) async {
    final squat = await exercises
        .createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
    final plan = await plans.createPlan('Leg day');

    await pumpApp(tester);
    expect(find.textContaining('No exercises in "Leg day"'), findsOneWidget);

    await tester.tap(find.byKey(const Key('addExerciseButton')));
    await tester.pumpAndSettle();

    // The TASK-0005 exercise picker is open with the library.
    expect(find.byKey(const Key('exercisePickerList')), findsOneWidget);
    await tester.tap(find.text('Squat'));
    await tester.pumpAndSettle();

    // The set editor for the new planned exercise opened automatically.
    expect(find.text('Edit sets · Squat'), findsOneWidget);

    // Exactly one planned set, carrying the default values per tracking
    // kind (reps + weight: 8 reps @ 0 kg), in the database...
    final detail = await plans.getPlanDetail(plan.id);
    final sets = detail!.exercises.single.sets;
    expect(detail.exercises, hasLength(1));
    expect(detail.exercises.single.exercise.id, squat.id);
    expect(sets, hasLength(1));
    expect(sets.single.reps, 8);
    expect(sets.single.weight, 0);

    // ...and staged in the editor fields.
    final setId = sets.single.id;
    expect(
      tester
          .widget<TextField>(find.byKey(Key('setEditorRepsField-$setId')))
          .controller
          ?.text,
      '8',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(Key('setEditorWeightField-$setId')))
          .controller
          ?.text,
      '0',
    );

    // Done closes the editor; the tile shows the exercise with one set.
    await tester.tap(find.byKey(const Key('setEditorDoneButton')));
    await tester.pumpAndSettle();
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('1 set'), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'TASK-0016: adding an exercise pre-fills the set editor with its '
      'last performed values instead of the fixed defaults', (tester) async {
    final squat = await exercises
        .createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
    final plan = await plans.createPlan('Leg day');
    await plans.addPlannedExercise(
      plan.id,
      squat.id,
      sets: const [PlannedSetInput(reps: 8, weight: 60)],
    );

    // Past session: the plan's Squat set was performed at 12 reps @ 80 kg.
    final session = await sessions.startSession(planId: plan.id);
    final sessionDetail = (await sessions.getSessionDetail(session.id))!;
    await sessions.updatePerformedSet(
      sessionDetail.exercises.single.sets.single.id,
      actualReps: 12,
      actualWeight: 80,
      status: PerformedSetStatus.done,
    );
    await sessions.endSession(session.id);

    await pumpApp(tester);

    // Add the same exercise again from the picker.
    await tester.tap(find.byKey(const Key('addExerciseButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('exerciseTile-${squat.id}')));
    await tester.pumpAndSettle();

    // The editor opened for the newly appended planned exercise; its single
    // set carries the last performed values, not the fixed 8 @ 0 kg...
    final addedEntry = (await plans.getPlanDetail(plan.id))!.exercises.last;
    expect(addedEntry.sets, hasLength(1));
    expect(addedEntry.sets.single.reps, 12);
    expect(addedEntry.sets.single.weight, 80);

    // ...and the editor fields show them pre-filled.
    final newSetId = addedEntry.sets.single.id;
    expect(
      tester
          .widget<TextField>(find.byKey(Key('setEditorRepsField-$newSetId')))
          .controller
          ?.text,
      '12',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(Key('setEditorWeightField-$newSetId')))
          .controller
          ?.text,
      '80',
    );

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'TASK-0023: the set editor\'s "Add set" stages the same shared '
      'last-performed default (TASK-0016), not an empty set', (tester) async {
    final bench = await exercises.createExercise(
        name: 'Bench press', trackingKind: TrackingKind.repsWeight);
    final plan = await plans.createPlan('Push day');
    final pe = await plans.addPlannedExercise(
      plan.id,
      bench.id,
      sets: const [PlannedSetInput(reps: 8, weight: 60)],
    );

    // History: a past session performed the bench set at 12 reps @ 70 kg.
    final session = await sessions.startSession(planId: plan.id);
    final sessionDetail = (await sessions.getSessionDetail(session.id))!;
    await sessions.updatePerformedSet(
      sessionDetail.exercises.single.sets.single.id,
      actualReps: 12,
      actualWeight: 70,
      status: PerformedSetStatus.done,
    );
    await sessions.endSession(session.id);

    await pumpApp(tester);
    await tester.tap(find.byKey(Key('plannedExerciseEditButton-${pe.id}')));
    await tester.pumpAndSettle();

    // "Add set" stages a draft pre-filled with the last performed values —
    // no empty fields — without persisting anything yet.
    await tester.tap(find.byKey(const Key('setEditorAddSetButton')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
              find.byKey(const Key('setEditorRepsField-new-0')))
          .controller
          ?.text,
      '12',
    );
    expect(
      tester
          .widget<TextField>(
              find.byKey(const Key('setEditorWeightField-new-0')))
          .controller
          ?.text,
      '70',
    );
    expect(
      (await plans.getPlanDetail(plan.id))!.exercises.single.sets,
      hasLength(1),
      reason: 'staged only — nothing persisted before Done',
    );

    // Done persists the staged set with its pre-filled values.
    await tester.tap(find.byKey(const Key('setEditorDoneButton')));
    await tester.pumpAndSettle();
    final sets = (await plans.getPlanDetail(plan.id))!.exercises.single.sets;
    expect(sets, hasLength(2));
    expect(sets[1].reps, 12);
    expect(sets[1].weight, 70);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'set editor: editing the default set (reps + weight) and adding a '
      'second set', (tester) async {
    final squat = await exercises
        .createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
    final plan = await plans.createPlan('Leg day');
    final pe = await plans.addPlannedExercise(
      plan.id,
      squat.id,
      sets: const [PlannedSetInput()],
    );
    final setId =
        (await plans.getPlanDetail(plan.id))!.exercises.single.sets.single.id;

    await pumpApp(tester);
    await tester.tap(find.byKey(Key('plannedExerciseEditButton-${pe.id}')));
    await tester.pumpAndSettle();

    // The default (empty) set is listed with empty value fields.
    expect(find.byKey(Key('setEditorRepsField-$setId')), findsOneWidget);
    expect(find.byKey(Key('setEditorWeightField-$setId')), findsOneWidget);

    await tester.enterText(
        find.byKey(Key('setEditorRepsField-$setId')), '10');
    await tester.enterText(
        find.byKey(Key('setEditorWeightField-$setId')), '60');

    // Add a second set — staged pre-filled with the shared default (here
    // the fixed 8 @ 0 kg fallback: the exercise has no history), then
    // overwritten with different values.
    await tester.tap(find.byKey(const Key('setEditorAddSetButton')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('setEditorRepsField-new-0')), '8');
    await tester.enterText(
        find.byKey(const Key('setEditorWeightField-new-0')), '70');
    await tester.tap(find.byKey(const Key('setEditorDoneButton')));
    await tester.pumpAndSettle();

    final sets = (await plans.getPlanDetail(plan.id))!.exercises.single.sets;
    expect(sets, hasLength(2));
    expect(sets[0].reps, 10);
    expect(sets[0].weight, 60);
    expect(sets[1].reps, 8);
    expect(sets[1].weight, 70);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'set editor: removing a set and adding a duration set for a time '
      'exercise', (tester) async {
    final plank =
        await exercises.createExercise(name: 'Plank', trackingKind: TrackingKind.time);
    final plan = await plans.createPlan('Core');
    final pe = await plans.addPlannedExercise(
      plan.id,
      plank.id,
      sets: const [PlannedSetInput()],
    );
    final setId =
        (await plans.getPlanDetail(plan.id))!.exercises.single.sets.single.id;

    await pumpApp(tester);
    await tester.tap(find.byKey(Key('plannedExerciseEditButton-${pe.id}')));
    await tester.pumpAndSettle();

    // Remove the default (empty) set — the editor shows its empty state...
    await tester.tap(find.byKey(Key('setEditorDeleteSetButton-$setId')));
    await tester.pump();
    expect(find.text('No sets yet. Add one below.'), findsOneWidget);

    // ...and add a duration set — staged pre-filled with the fixed 60 s
    // fallback, then overwritten.
    await tester.tap(find.byKey(const Key('setEditorAddSetButton')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('setEditorDurationField-new-0')), '45');
    await tester.tap(find.byKey(const Key('setEditorDoneButton')));
    await tester.pumpAndSettle();

    final sets = (await plans.getPlanDetail(plan.id))!.exercises.single.sets;
    expect(sets, hasLength(1));
    expect(sets.single.durationSeconds, 45);
    expect(sets.single.reps, isNull);
    expect(sets.single.weight, isNull);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'TASK-0014: planned-exercise tile shows only the exercise name and '
      'the set count — values stay in the set editor', (tester) async {
    final bench = await exercises.createExercise(
        name: 'Bench press', trackingKind: TrackingKind.repsWeight);
    final plan = await plans.createPlan('Push day');
    await plans.addPlannedExercise(
      plan.id,
      bench.id,
      sets: const [
        PlannedSetInput(reps: 10, weight: 60),
        PlannedSetInput(reps: 8, weight: 70),
      ],
    );

    await pumpApp(tester);

    // The tile renders the name and the set count...
    expect(find.text('Bench press'), findsOneWidget);
    expect(find.text('2 sets'), findsOneWidget);
    // ...and nothing else: no tracking-kind label, no per-set values.
    expect(find.text('Reps + weight'), findsNothing);
    expect(find.text('10 reps'), findsNothing);
    expect(find.text('60 kg'), findsNothing);
    expect(find.textContaining('kg'), findsNothing);
    expect(find.text('70'), findsNothing);

    // The values remain visible and editable in the set editor.
    await tester.tap(find.text('Bench press'));
    await tester.pumpAndSettle();
    expect(find.text('Edit sets · Bench press'), findsOneWidget);
    final setId =
        (await plans.getPlanDetail(plan.id))!.exercises.single.sets.first.id;
    expect(
      tester
          .widget<TextField>(find.byKey(Key('setEditorRepsField-$setId')))
          .controller
          ?.text,
      '10',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(Key('setEditorWeightField-$setId')))
          .controller
          ?.text,
      '60',
    );
    await tester.tap(find.byKey(const Key('setEditorDoneButton')));
    await tester.pumpAndSettle();

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'creating a plan requires a non-empty name and selects the new plan',
      (tester) async {
    await pumpApp(tester);
    expect(find.textContaining('No plans yet'), findsOneWidget);

    await tester.tap(find.byKey(const Key('createPlanButton')));
    await tester.pumpAndSettle();

    // The save action stays disabled until a name is entered.
    final save = find.byKey(const Key('planSaveButton'));
    expect(tester.widget<TextButton>(save).onPressed, isNull);

    await tester.enterText(find.byKey(const Key('planNameField')), 'Push day');
    await tester.pump();
    expect(tester.widget<TextButton>(save).onPressed, isNotNull);

    await tester.tap(save);
    await tester.pumpAndSettle();

    // The new plan appears in the carousel and is selected right away.
    expect(find.text('Push day'), findsOneWidget);
    expect(find.textContaining('No exercises in "Push day"'), findsOneWidget);
    final rows = await db.select(db.plans).get();
    expect(rows.single.name, 'Push day');

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets('renaming a plan updates the carousel and the database',
      (tester) async {
    final plan = await plans.createPlan('Push day');
    await pumpApp(tester);

    // TASK-0022: rename lives behind the long-press on the plan name.
    await openPlanActions(tester, 'Push day', plan.id, 'rename');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('planNameField')))
          .controller
          ?.text,
      'Push day',
    );

    await tester.enterText(
        find.byKey(const Key('planNameField')), 'Push & pull');
    await tester.tap(find.byKey(const Key('planSaveButton')));
    await tester.pumpAndSettle();

    expect(find.text('Push & pull'), findsOneWidget);
    expect((await db.select(db.plans).get()).single.name, 'Push & pull');

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'TASK-0022: plan panels render compact; the long-press on the plan '
      'name opens the actions menu with working rename and delete',
      (tester) async {
    final plan = await plans.createPlan('Push day');
    await pumpApp(tester);

    // The carousel panels are visibly more compact than the previous
    // 112 px-tall cards.
    expect(tester.getSize(find.byType(PlanCarousel)).height, lessThan(100));

    // The long-press on the plan name opens the actions sheet; with a single
    // plan there is no reorder entry (nothing to reorder).
    await tester.longPress(find.text('Push day'));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('planActionRename-${plan.id}')), findsOneWidget);
    expect(find.byKey(Key('planActionDelete-${plan.id}')), findsOneWidget);
    expect(find.byKey(Key('planActionReorder-${plan.id}')), findsNothing);

    // Rename from the menu.
    await tester.tap(find.byKey(Key('planActionRename-${plan.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('planNameField')), 'Push & pull');
    await tester.tap(find.byKey(const Key('planSaveButton')));
    await tester.pumpAndSettle();
    expect(find.text('Push & pull'), findsOneWidget);
    expect((await db.select(db.plans).get()).single.name, 'Push & pull');

    // Delete from the menu still requires confirmation; cancelling keeps
    // the plan.
    await tester.longPress(find.text('Push & pull'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('planActionDelete-${plan.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Delete "Push & pull"?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Push & pull'), findsOneWidget);
    expect((await db.select(db.plans).get()).single.deletedAt, isNull);

    // Confirming soft-deletes the plan.
    await tester.longPress(find.text('Push & pull'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('planActionDelete-${plan.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('deletePlanConfirmButton')));
    await tester.pumpAndSettle();
    expect(find.textContaining('No plans yet'), findsOneWidget);
    expect((await db.select(db.plans).get()).single.deletedAt, isNotNull);

    await unmountTreeAndDrainTimers(tester);
  });

  testWidgets(
      'start workout pushes the pre-start session screen outside the shell '
      '(TASK-0002)', (tester) async {
    final squat = await exercises
        .createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
    final plan = await plans.createPlan('Push day');
    await plans.addPlannedExercise(plan.id, squat.id);

    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('startWorkoutButton')));
    await tester.pumpAndSettle();

    // The pre-start session screen is pushed OUTSIDE the shell: no bottom
    // navigation, and it shows the plan's exercises for session-only
    // adjustment (reorder/remove), with the "Start session" action.
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Start workout'), findsOneWidget);
    expect(find.textContaining('not changed'), findsOneWidget);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.byKey(const Key('startSessionButton')), findsOneWidget);

    // Going back returns to the plans tab inside the shell.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });
}
