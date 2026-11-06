import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Event emitted by the native foreground service when a countdown reaches
/// zero. Purely a **UI-refresh hint** (ADR-0003): the source of truth for the
/// remaining time is the persisted timer timestamps on the performed set —
/// the UI recomputes from those, so this event never mutates session state.
class TimerFinishedEvent {
  const TimerFinishedEvent({required this.label});

  /// The label the countdown was armed with (the exercise name).
  final String label;
}

/// Abstract interface over the native Android workout-timer foreground
/// service (ADR-0003).
///
/// Feature code depends on this interface only — never on platform channels
/// directly (ADR-0004 layering rule). [MethodChannelWorkoutTimerService] is
/// the production implementation over the fixed channel contract:
///
/// - channel name: `com.meeso.anaboliq/workout_timer`
/// - Dart → native: `startSession` {sessionId}, `showTimer`
///   {label, endTimeMillis}, `clearTimer` {}, `stopSession` {}
/// - native → Dart: `timerFinished` {label}
abstract class WorkoutTimerService {
  /// Starts the foreground service with its persistent "Workout in progress"
  /// notification. Called when a session starts or is resumed; the service
  /// lifecycle equals the session lifecycle.
  Future<void> startSession({required String sessionId});

  /// Arms the native countdown to the wall-clock [endTimeMillis] (epoch
  /// millis): the notification text becomes "[label] — mm:ss remaining" and
  /// a bundled beep + "Time's up" notification fire when it reaches zero.
  /// Re-arming replaces the previous countdown (one timer at a time).
  Future<void> showTimer({required String label, required int endTimeMillis});

  /// Disarms the countdown (if any); the notification falls back to the
  /// generic "Workout in progress" state.
  Future<void> clearTimer();

  /// Stops the foreground service and removes the notification. Called when
  /// the session is completed or ended.
  Future<void> stopSession();

  /// Stream of native `timerFinished` events (UI-refresh hints only).
  Stream<TimerFinishedEvent> get timerFinished;
}

/// Production implementation of [WorkoutTimerService] over the platform
/// channel. Also performs the runtime POST_NOTIFICATIONS request on
/// Android 13+ (once per app launch, before the first service start).
class MethodChannelWorkoutTimerService implements WorkoutTimerService {
  MethodChannelWorkoutTimerService({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel('com.meeso.anaboliq/workout_timer') {
    _channel.setMethodCallHandler(_onMethodCall);
  }

  static const _channelName = 'com.meeso.anaboliq/workout_timer';
  final MethodChannel _channel;

  final _events = StreamController<TimerFinishedEvent>.broadcast();
  bool _notificationPermissionRequested = false;

  @override
  Stream<TimerFinishedEvent> get timerFinished => _events.stream;

  Future<dynamic> _onMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'timerFinished':
        final arguments = call.arguments as Map?;
        _events.add(TimerFinishedEvent(
          label: arguments?['label'] as String? ?? '',
        ));
        return null;
      default:
        throw MissingPluginException(
          'Unhandled native method ${call.method} on $_channelName',
        );
    }
  }

  @override
  Future<void> startSession({required String sessionId}) async {
    await _ensureNotificationPermission();
    await _channel.invokeMethod<void>(
      'startSession',
      {'sessionId': sessionId},
    );
  }

  @override
  Future<void> showTimer({
    required String label,
    required int endTimeMillis,
  }) async {
    await _channel.invokeMethod<void>(
      'showTimer',
      {'label': label, 'endTimeMillis': endTimeMillis},
    );
  }

  @override
  Future<void> clearTimer() => _channel.invokeMethod<void>('clearTimer');

  @override
  Future<void> stopSession() => _channel.invokeMethod<void>('stopSession');

  /// Runtime POST_NOTIFICATIONS request (Android 13+); a no-op on older
  /// Android versions and platforms without the plugin (e.g. tests).
  Future<void> _ensureNotificationPermission() async {
    if (_notificationPermissionRequested || kIsWeb) return;
    _notificationPermissionRequested = true;
    try {
      await Permission.notification.request();
    } on MissingPluginException {
      // No permission_handler platform implementation here (tests, other
      // platforms) — Android < 13 needs no runtime request anyway.
    }
  }

  /// Closes the event stream. Called when the riverpod provider is disposed.
  void dispose() {
    _events.close();
  }
}

/// In-memory fake for tests: records every call and lets tests trigger
/// `timerFinished` events. No platform channels involved.
class FakeWorkoutTimerService implements WorkoutTimerService {
  final List<String> calls = [];
  final _events = StreamController<TimerFinishedEvent>.broadcast();

  /// Labels currently armed, most recent last (only the last one is live).
  final List<String> armedLabels = [];

  @override
  Future<void> startSession({required String sessionId}) async {
    calls.add('startSession($sessionId)');
  }

  @override
  Future<void> showTimer({
    required String label,
    required int endTimeMillis,
  }) async {
    calls.add('showTimer($label, $endTimeMillis)');
    armedLabels.add(label);
  }

  @override
  Future<void> clearTimer() async {
    calls.add('clearTimer');
    armedLabels.clear();
  }

  @override
  Future<void> stopSession() async {
    calls.add('stopSession');
    armedLabels.clear();
  }

  @override
  Stream<TimerFinishedEvent> get timerFinished => _events.stream;

  /// Simulates the native countdown reaching zero.
  void emitTimerFinished(String label) {
    _events.add(TimerFinishedEvent(label: label));
  }

  void dispose() {
    _events.close();
  }
}
