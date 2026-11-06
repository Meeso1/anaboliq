import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'database.dart';
import 'repositories/exercises_repository.dart';
import 'repositories/plans_repository.dart';
import 'repositories/sessions_repository.dart';

part 'providers.g.dart';

/// App-lifetime [AppDatabase] singleton.
///
/// Created on first watch; closed when the provider container shuts down.
/// The connection runs in a background isolate (see [AppDatabase]).
@Riverpod(keepAlive: true)
AppDatabase appDatabase(Ref ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
}

@Riverpod(keepAlive: true)
ExercisesRepository exercisesRepository(Ref ref) {
  return ExercisesRepository(ref.watch(appDatabaseProvider));
}

@Riverpod(keepAlive: true)
PlansRepository plansRepository(Ref ref) {
  return PlansRepository(ref.watch(appDatabaseProvider));
}

@Riverpod(keepAlive: true)
SessionsRepository sessionsRepository(Ref ref) {
  return SessionsRepository(ref.watch(appDatabaseProvider));
}
