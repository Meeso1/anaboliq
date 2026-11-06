import 'package:anaboliq/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens a fresh in-memory database for a test. `NativeDatabase.memory()`
/// works on the Linux host with plain `flutter test` — no device needed
/// (ADR-0001).
AppDatabase createTestDatabase() => AppDatabase.test(NativeDatabase.memory());

/// Unmounts the widget tree inside the test's fake-async zone and drains the
/// timer drift schedules when its reactive watch streams are cancelled
/// (provider disposal during tree teardown: `StreamQueryStore.markAsClosed`
/// schedules an internal zero-duration timer).
///
/// Every widget test that mounts a `ProviderScope` over drift watch streams
/// must call this at the end of the test body, while the fake-async zone is
/// still active — otherwise flutter_test's pending-timer invariant fails with
/// "A Timer is still pending even after the widget tree was disposed" and the
/// test hangs until the pump timeout. Shared helper per TASK-0011 (formerly
/// duplicated inline in the exercise picker test).
Future<void> unmountTreeAndDrainTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

/// Drags the widget at [handleKey] just past the center of [nextKey], which
/// reorders it directly after it in a vertical [ReorderableListView].
///
/// Uses a stepped gesture with a pump between moves instead of a single
/// [WidgetTester.drag]: ReorderableListView's drop-index logic only
/// re-evaluates on pointer-move events, and a single move skips the
/// intermediate layout shifts, which makes the drop index unreliable (a one
/// row drag can land as a no-op or overshoot). Stepping with pumps simulates
/// how the layout actually shifts during a real drag.
///
/// Pass [settle] for screens that run a periodic ticker (e.g. the session
/// screen's one-second display ticker): `pumpAndSettle` would never settle
/// there, so the caller supplies its own bounded pump loop instead.
Future<void> dragBelow(
  WidgetTester tester,
  Key handleKey,
  Key nextKey, {
  Future<void> Function(WidgetTester tester)? settle,
}) async {
  final from = tester.getCenter(find.byKey(handleKey));
  final to = tester.getCenter(find.byKey(nextKey));
  const steps = 4;
  final gesture = await tester.startGesture(from);
  await tester.pump();
  final step = Offset(0, (to.dy - from.dy + 12) / steps);
  for (var i = 0; i < steps; i++) {
    await gesture.moveBy(step);
    await tester.pump();
  }
  await gesture.up();
  if (settle != null) {
    await settle(tester);
  } else {
    await tester.pumpAndSettle();
  }
}

/// Bounded pump loop for tests of screens that run a per-second display
/// ticker ([PerSecondDisplayTicker], `lib/features/shared/widgets/`): the
/// in-workout session screen and the history screens.
///
/// **Convention (TASK-0013):** never `pumpAndSettle` a ticking screen — the
/// ticker schedules a new frame every second, so `pumpAndSettle` times out.
/// Pump a fixed number of short frames instead (enough for async navigation
/// and DB round-trips), and end the test with
/// [unmountTreeAndDrainTimers] so the ticker is cancelled with the state
/// before flutter_test's pending-timer check runs. (The per-file `settle`
/// helpers in the feature tests predate this shared helper and keep working
/// unchanged; new ticking-screen tests use this one.)
Future<void> settleTickingScreens(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
