import 'package:anaboliq/data/database.dart';
import 'package:anaboliq/data/providers.dart';
import 'package:anaboliq/data/repositories/exercises_repository.dart';
import 'package:anaboliq/data/repositories/plans_repository.dart';
import 'package:anaboliq/data/tables/exercises.dart';
import 'package:anaboliq/features/exercises/models/exercise_summary.dart';
import 'package:anaboliq/features/exercises/widgets/exercise_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

void main() {
  late AppDatabase db;
  late ExercisesRepository exercises;
  late PlansRepository plans;
  ExerciseSummary? picked;

  setUp(() {
    db = createTestDatabase();
    exercises = ExercisesRepository(db);
    plans = PlansRepository(db);
    picked = null;
  });
  tearDown(() => db.close());

  /// Pumps a minimal host screen with a button that opens the exercise
  /// picker and captures its result, against a ProviderScope backed by the
  /// in-memory test database.
  Future<void> pumpHost(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () async {
                    picked = await showExercisePicker(context);
                  },
                  child: const Text('Open picker'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
  }

  /// Unmounts the widget tree inside the test's fake-async zone and drains
  /// the timer drift schedules when its reactive watch stream is cancelled
  /// (on provider disposal during tree teardown). Without this the
  /// pending-timer invariant fails at test end.
  Future<void> drainTeardownTimers(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets(
      'picker lists defined exercises and offers create-custom; creating '
      'validates the name and pops with the new exercise', (tester) async {
    await pumpHost(tester);
    await openPicker(tester);

    // The picker shows the library (empty state) and the create action.
    expect(find.textContaining('library is empty'), findsOneWidget);
    expect(find.byKey(const Key('exercisePickerCreateButton')), findsOneWidget);

    // Create flow: submitting without a name is rejected.
    await tester.tap(find.byKey(const Key('exercisePickerCreateButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exerciseCreateSaveButton')));
    await tester.pump();
    expect(find.text('Name is required'), findsOneWidget);
    expect(await db.select(db.exercises).get(), isEmpty);

    // Fill in the form: name (required), tracking kind (required), and the
    // optional metadata fields.
    await tester.enterText(
        find.byKey(const Key('exerciseCreateNameField')), 'Plank');
    await tester.enterText(
        find.byKey(const Key('exerciseCreateDescriptionField')), 'Hold it');
    await tester.tap(find.text('Time'));
    await tester.pump();
    await tester.enterText(
        find.byKey(const Key('exerciseCreateMuscleField')), 'Core');
    await tester.tap(find.byKey(const Key('exerciseColorSwatch-3')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('exerciseCreateSaveButton')));
    await tester.pumpAndSettle();

    // The whole picker closes with the created exercise as result.
    expect(picked, isNotNull);
    expect(picked!.name, 'Plank');
    expect(picked!.description, 'Hold it');
    expect(picked!.trackingKind, TrackingKind.time);
    expect(picked!.muscleArea, 'Core');
    expect(picked!.color, isNotNull);

    // The definition is persisted (and immutable rows start non-deleted).
    final rows = await db.select(db.exercises).get();
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row.name, 'Plank');
    expect(row.description, 'Hold it');
    expect(row.trackingKind, TrackingKind.time);
    expect(row.muscleArea, 'Core');
    expect(row.color, picked!.color);
    expect(row.deletedAt, isNull);
    await drainTeardownTimers(tester);
  });

  testWidgets('picker lists only non-deleted exercises', (tester) async {
    final squat = await exercises
        .createExercise(name: 'Squat', trackingKind: TrackingKind.repsWeight);
    await exercises.createExercise(
        name: 'Plank', trackingKind: TrackingKind.time);
    await exercises.softDeleteExercise(squat.id);

    await pumpHost(tester);
    await openPicker(tester);

    expect(find.text('Plank'), findsOneWidget);
    expect(find.text('Squat'), findsNothing);
    await drainTeardownTimers(tester);
  });

  testWidgets(
      'soft delete from the library hides the exercise; plan references '
      'survive', (tester) async {
    final exercise = await exercises.createExercise(
      name: 'Bench press',
      trackingKind: TrackingKind.repsWeight,
    );
    final plan = await plans.createPlan('Push day');
    await plans.addPlannedExercise(plan.id, exercise.id);

    await pumpHost(tester);
    await openPicker(tester);
    expect(find.text('Bench press'), findsOneWidget);

    // Cancel keeps the exercise in the library.
    await tester
        .tap(find.byKey(Key('exerciseDeleteButton-${exercise.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Delete "Bench press"?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Bench press'), findsOneWidget);

    // Confirming the delete hides it from the picker...
    await tester
        .tap(find.byKey(Key('exerciseDeleteButton-${exercise.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exerciseDeleteConfirmButton')));
    await tester.pumpAndSettle();
    expect(find.text('Bench press'), findsNothing);

    // ...while the row stays in the database, marked deleted...
    final rows = await db.select(db.exercises).get();
    expect(rows, hasLength(1));
    expect(rows.single.deletedAt, isNotNull);

    // ...and the plan still resolves the referenced exercise untouched.
    final detail = await plans.getPlanDetail(plan.id);
    expect(detail, isNotNull);
    expect(detail!.exercises, hasLength(1));
    expect(detail.exercises.single.plannedExercise.exerciseId, exercise.id);
    expect(detail.exercises.single.exercise.name, 'Bench press');
    expect(detail.exercises.single.exercise.trackingKind,
        TrackingKind.repsWeight);
    await drainTeardownTimers(tester);
  });
}
