import 'dart:async';

import '../../../data/tables/sessions.dart' show SessionStatus;
import '../../../services/workout_timer_service.dart';
import '../models/session_models.dart';

/// A set countdown that is running per the persisted timer timestamps
/// (ADR-0003): the owning exercise's display name, the recorded end
/// timestamp and the remaining time at a given instant.
typedef ArmedCountdown =
    ({String setId, String label, int endTimeMillis, int remainingMillis});

/// Keeps the native foreground-service notification in sync with the running
/// session (TASK-0019, ADR-0003).
///
/// The decided notification content is the total elapsed time, the
/// done/total exercise count ("2/5 done") and the current exercise — the
/// exercise on the pager's current page (decided minor rule: fall back to
/// the first unresolved exercise when the page has no match). While a set
/// countdown is armed, the elapsed segment is replaced by the countdown.
///
/// [update] is meant to be fed on every session-state emission (the session
/// detail stream re-emits on each mutation) and on the screen's one-second
/// display ticker (elapsed freshness). It is idempotent: identical content
/// is not re-pushed, so the channel is hit only on real changes and at most
/// ~1/s for the elapsed refresh. Timestamps stay the source of truth —
/// this is display sync only, never session state.
///
/// Owned by [SessionController] (the ADR-0004 single owner of the timer
/// service) so the controller can [stop] it synchronously when the session
/// is completed/ended — no update can then land after the service's
/// `stopSession`.
class WorkoutNotificationSync {
  WorkoutNotificationSync({required WorkoutTimerService workoutTimer})
    : _timer = workoutTimer;

  final WorkoutTimerService _timer;

  /// Last pushed content — the dedup key (~1/s elapsed throttle).
  WorkoutNotificationUpdate? _lastPushed;

  /// The armed set the native countdown was last (re-)armed for.
  String? _lastArmedSetId;

  /// Feeds the current session state to the notification. No-op for a
  /// session that is not running anymore (completed/ended): the service is
  /// stopped by the controller's lifecycle methods.
  void update(
    SessionDetailSummary detail, {
    required int page,
    required int nowMillis,
  }) {
    if (detail.session.status != SessionStatus.running) return;

    final armed = _armedCountdown(detail, nowMillis);
    final update = WorkoutNotificationUpdate(
      elapsedMillis: nowMillis - detail.session.startedAt,
      doneExercises: detail.resolvedExerciseCount,
      totalExercises: detail.exercises.length,
      currentExercise: _currentExerciseName(detail, page),
      timerArmed: armed != null,
      timerRemainingMillis: armed?.remainingMillis ?? 0,
    );
    // Push the content first, then (re-)arm the native countdown — the
    // service renders the full text on both, so the countdown never
    // flashes over a not-yet-updated generic text.
    if (update != _lastPushed) {
      _lastPushed = update;
      _fire(_timer.updateSession(update));
    }
    if (armed != null && armed.setId != _lastArmedSetId) {
      // Keep the native countdown consistent with the persisted timestamps:
      // re-entering a session resets the service's armed state, so re-arm it
      // from the recorded end timestamp (the beep stays armed, ADR-0003).
      _lastArmedSetId = armed.setId;
      _fire(
        _timer.showTimer(label: armed.label, endTimeMillis: armed.endTimeMillis),
      );
    }
  }

  /// Forgets the sync state — called by the controller when the session is
  /// completed or ended, right before the foreground service is stopped.
  void stop() {
    _lastPushed = null;
    _lastArmedSetId = null;
  }

  /// Name of the current exercise: the pager page's exercise when in range,
  /// else the first unresolved exercise (decided fallback), else `''`.
  String _currentExerciseName(SessionDetailSummary detail, int page) {
    final exercises = detail.exercises;
    if (exercises.isEmpty) return '';
    if (page >= 0 && page < exercises.length) {
      return exercises[page].exercise.name;
    }
    final unresolved = exercises.firstWhere(
      (e) => !e.isResolved,
      orElse: () => exercises.first,
    );
    return unresolved.exercise.name;
  }

  /// The still-running countdown per the persisted timestamps, or `null`.
  /// The repository guarantees at most one running countdown per session
  /// (one timer at a time), so the first match wins.
  ArmedCountdown? _armedCountdown(
    SessionDetailSummary detail,
    int nowMillis,
  ) {
    for (final exercise in detail.exercises) {
      for (final set in exercise.sets) {
        if (!set.isTimerRunning(nowMillis)) continue;
        return (
          setId: set.id,
          label: exercise.exercise.name,
          endTimeMillis: set.timerEndsAt!,
          remainingMillis: set.remainingMillis(nowMillis)!,
        );
      }
    }
    return null;
  }

  /// Fire-and-forget channel call; a failed notification refresh must never
  /// take the session flow down (e.g. background service-start restrictions).
  void _fire(Future<void> future) {
    unawaited(future.then((_) {}, onError: (Object _) {}));
  }
}
