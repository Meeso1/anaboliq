import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'workout_timer_service.dart';

part 'providers.g.dart';

/// App-lifetime [WorkoutTimerService] — the platform-channel wrapper for the
/// native Android foreground service (ADR-0003).
///
/// Feature code never touches platform channels directly (ADR-0004): it
/// watches this provider. Tests override it with [FakeWorkoutTimerService].
@Riverpod(keepAlive: true)
WorkoutTimerService workoutTimerService(Ref ref) {
  final service = MethodChannelWorkoutTimerService();
  ref.onDispose(service.dispose);
  return service;
}
