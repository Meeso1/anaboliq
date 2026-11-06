import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../data/providers.dart';
import '../../../data/repositories/sessions_repository.dart'
    show SessionsRepository;
import '../../../services/providers.dart';
import '../../../services/workout_timer_service.dart';
import '../models/session_models.dart';
import 'workout_notification_sync.dart';

part 'session_providers.g.dart';

/// Live detail of one session as [SessionDetailSummary] DTOs (feature-layer
/// DTO convention, TASK-0010). Emits `null` when the session does not exist
/// or is soft-deleted.
@riverpod
Stream<SessionDetailSummary?> sessionDetail(Ref ref, String sessionId) {
  return ref
      .watch(sessionsRepositoryProvider)
      .watchSessionDetail(sessionId)
      .map(
        (detail) =>
            detail == null ? null : SessionDetailSummary.fromRepository(detail),
      );
}

/// Live stream of the newest running session (or none) — drives the
/// "Workout in progress" banner on the Plans home and the cold-start
/// redirect (ADR-0005 re-entry points).
@riverpod
Stream<SessionSummary?> runningSession(Ref ref) {
  return ref
      .watch(sessionsRepositoryProvider)
      .watchRunningSession()
      .map(
        (session) => session == null ? null : SessionSummary.fromRow(session),
      );
}

/// Intent-forwarding layer for the in-workout flow (ADR-0004): widgets are
/// dumb and call this controller; the controller calls the
/// [SessionsRepository] (the only DB access point) and the
/// [WorkoutTimerService] (the only native-timer access point).
@riverpod
SessionController sessionController(Ref ref) {
  return SessionController(
    sessionsRepository: ref.watch(sessionsRepositoryProvider),
    workoutTimer: ref.watch(workoutTimerServiceProvider),
  );
}

/// Current page (index into the session detail's performed-exercise list) of
/// the in-workout pager (TASK-0020).
///
/// Tracked here — outside the widget — so the index survives the session
/// detail stream's re-emissions (every set edit/persist re-emits) and the
/// per-second display ticker rebuilds: the pager, the top progress dots and
/// the bottom Done/Skip bar (which acts on the current page's first pending
/// set) all read the same index. Auto-disposes with the in-workout screen,
/// so re-entering a session starts at page 0.
@riverpod
class SessionCurrentPage extends _$SessionCurrentPage {
  @override
  int build() => 0;

  /// Page-change intent from the pager (swipe) or a progress dot tap.
  void setPage(int index) => state = index;
}

class SessionController {
  SessionController({
    required SessionsRepository sessionsRepository,
    required WorkoutTimerService workoutTimer,
  }) : _repository = sessionsRepository,
       _timer = workoutTimer,
       _notificationSync = WorkoutNotificationSync(workoutTimer: workoutTimer);

  final SessionsRepository _repository;
  final WorkoutTimerService _timer;
  final WorkoutNotificationSync _notificationSync;

  /// Stream of native countdown-finished events (UI-refresh hints only,
  /// ADR-0003 — the persisted timestamps remain the source of truth).
  Stream<TimerFinishedEvent> get timerEvents => _timer.timerFinished;

  /// Pushes the live session content for the ongoing foreground-service
  /// notification (TASK-0019): total elapsed time, done/total exercises and
  /// the current exercise (the pager's current page; a set countdown
  /// replaces the elapsed segment). Meant to be fed on every session-state
  /// emission and on the screen's one-second display ticker — the sync is
  /// idempotent and throttles itself to ~1/s (see
  /// [WorkoutNotificationSync]).
  void syncNotification(
    SessionDetailSummary detail, {
    required int page,
    required int nowMillis,
  }) {
    _notificationSync.update(detail, page: page, nowMillis: nowMillis);
  }

  /// Starts a session from [planId] with the pre-start adjustments the user
  /// made on the start screen (session-only, the plan is never touched):
  /// [removedPlannedExerciseIds] are excluded from the snapshot and
  /// [orderedPlannedExerciseIds] defines the performed order when given.
  ///
  /// Also starts the native foreground service with its persistent
  /// "Workout in progress" notification (ADR-0003).
  Future<SessionSummary> startSession({
    required String planId,
    Set<String> removedPlannedExerciseIds = const {},
    List<String>? orderedPlannedExerciseIds,
  }) async {
    final session = await _repository.startSession(
      planId: planId,
      removedPlannedExerciseIds: removedPlannedExerciseIds,
      orderedPlannedExerciseIds: orderedPlannedExerciseIds,
    );
    await _timer.startSession(sessionId: session.id);
    return SessionSummary.fromRow(session);
  }

  /// Re-arms the foreground service for a session being opened again while
  /// it is still running (banner / cold-start re-entry, ADR-0005). Safe to
  /// call repeatedly; the service handles re-starts idempotently.
  Future<void> resumeSession(String sessionId) =>
      _timer.startSession(sessionId: sessionId);

  /// Completes the session (status `completed`, save-back to the plan) and
  /// stops the native foreground service.
  Future<void> completeSession(String sessionId) async {
    await _repository.completeSession(sessionId);
    // Cut the notification sync first — synchronously, before the service
    // stops — so no notification update can land after `stopSession`.
    _notificationSync.stop();
    await _timer.stopSession();
  }

  /// Ends the session without completing (all not-done sets marked skipped,
  /// plan untouched) and stops the native foreground service.
  Future<void> endSession(String sessionId) async {
    await _repository.endSession(sessionId);
    _notificationSync.stop();
    await _timer.stopSession();
  }

  /// Marks a set done (enforces the one-by-one ordering rule in the
  /// repository) and disarms the native countdown when it was still running
  /// — the user may finish early or late, independently of the countdown.
  Future<void> markSetDone(String setId) async {
    final cleared = await _repository.markSetDone(setId);
    if (cleared) await _timer.clearTimer();
  }

  /// Skips a set (marked as not done) and disarms its countdown when it was
  /// still running.
  Future<void> skipSet(String setId) async {
    final cleared = await _repository.skipPerformedSet(setId);
    if (cleared) await _timer.clearTimer();
  }

  /// Logs actual values on a set (before or after it is marked done);
  /// `null` parameters leave the column unchanged.
  Future<void> updateSetValues(
    String setId, {
    int? actualReps,
    int? actualDurationSeconds,
    double? actualDistance,
    double? actualWeight,
  }) {
    return _repository.updatePerformedSet(
      setId,
      actualReps: actualReps,
      actualDurationSeconds: actualDurationSeconds,
      actualDistance: actualDistance,
      actualWeight: actualWeight,
    );
  }

  /// Adds a set to a performed exercise during the session.
  Future<void> addSet(String performedExerciseId) =>
      _repository.addPerformedSet(performedExerciseId);

  /// Starts the countdown for a time-based set: persists the wall-clock
  /// start/end timestamps (source of truth, survives restarts) and arms the
  /// native countdown. [durationSeconds] is the set's planned duration.
  Future<void> startTimer({
    required String setId,
    required String label,
    required int durationSeconds,
  }) async {
    final endTimeMillis = await _repository.startSetTimer(
      setId,
      durationMillis: durationSeconds * 1000,
    );
    await _timer.showTimer(label: label, endTimeMillis: endTimeMillis);
  }

  /// Cancels a running countdown (timestamps cleared, native timer
  /// disarmed). The set itself stays pending.
  Future<void> clearTimer(String setId) async {
    await _repository.clearPerformedSetTimer(setId);
    await _timer.clearTimer();
  }

  /// Removes an exercise from the session (session-only change).
  Future<void> removeExercise(String performedExerciseId) =>
      _repository.removePerformedExercise(performedExerciseId);

  /// Reorders the session's exercises ([orderedIds] rewritten to performed
  /// positions 0..n). Explicit UI action.
  Future<void> reorderExercises(String sessionId, List<String> orderedIds) =>
      _repository.reorderPerformedExercises(sessionId, orderedIds);
}
