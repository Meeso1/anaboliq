import 'package:anaboliq/data/database.dart';
import 'package:anaboliq/data/repositories/exercises_repository.dart';
import 'package:anaboliq/data/tables/exercises.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  late ExercisesRepository repository;

  setUp(() {
    db = createTestDatabase();
    repository = ExercisesRepository(db);
  });
  tearDown(() => db.close());

  test('createExercise persists all fields', () async {
    final created = await repository.createExercise(
      name: 'Bench press',
      description: 'Barbell bench press',
      trackingKind: TrackingKind.repsWeight,
      muscleArea: 'Chest',
      color: 0xFF9C27B0,
    );

    final rows = await db.select(db.exercises).get();
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row.id, created.id);
    expect(row.name, 'Bench press');
    expect(row.description, 'Barbell bench press');
    expect(row.trackingKind, TrackingKind.repsWeight);
    expect(row.muscleArea, 'Chest');
    expect(row.color, 0xFF9C27B0);
    expect(row.deletedAt, isNull);
  });

  test('primary keys are UUIDs and unique per exercise', () async {
    final a = await repository.createExercise(
      name: 'Squat',
      trackingKind: TrackingKind.repsWeight,
    );
    final b = await repository.createExercise(
      name: 'Plank',
      trackingKind: TrackingKind.time,
    );

    for (final id in [a.id, b.id]) {
      expect(id, hasLength(36), reason: 'UUIDv4 format');
      expect(id, contains('-'));
    }
    expect(a.id, isNot(b.id));
  });

  test('watchExercises emits created exercises ordered by name', () async {
    final events = <List<Exercise>>[];
    final subscription =
        repository.watchExercises().listen(events.add);
    await pumpEventQueue();
    expect(events.single, isEmpty);

    await repository.createExercise(
      name: 'Plank',
      trackingKind: TrackingKind.time,
    );
    await pumpEventQueue();

    await repository.createExercise(
      name: 'Bench press',
      trackingKind: TrackingKind.repsWeight,
    );
    await pumpEventQueue();

    final names = events.last.map((e) => e.name).toList();
    expect(names, ['Bench press', 'Plank']);
    await subscription.cancel();
  });

  test('soft delete hides the exercise but keeps the row in the DB',
      () async {
    final created = await repository.createExercise(
      name: 'Bench press',
      trackingKind: TrackingKind.repsWeight,
    );

    await repository.softDeleteExercise(created.id);
    await pumpEventQueue();

    // Hidden from queries...
    expect(await repository.watchExercises().first, isEmpty);
    // ...but still present in the database, marked deleted.
    final rows = await db.select(db.exercises).get();
    expect(rows, hasLength(1));
    expect(rows.single.deletedAt, isNotNull);
    // Still resolvable by id: plans and sessions keep referencing it.
    expect((await repository.getExercise(created.id))!.id, created.id);
  });

  test('soft-deleting twice is harmless', () async {
    final created = await repository.createExercise(
      name: 'Bench press',
      trackingKind: TrackingKind.repsWeight,
    );
    await repository.softDeleteExercise(created.id);
    await repository.softDeleteExercise(created.id);
    expect((await db.select(db.exercises).get()).single.name, 'Bench press');
  });
}
