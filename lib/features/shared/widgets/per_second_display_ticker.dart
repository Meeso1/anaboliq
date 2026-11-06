import 'dart:async';

import 'package:flutter/widgets.dart';

/// One-second display ticker for screens that render live time (the total
/// elapsed time of a running session, per-set countdowns, "elapsed so far").
///
/// Display only — the source of truth for all timing is the persisted
/// database state plus the native foreground service (ADR-0003): the ticker
/// merely rebuilds the host [State] once per second so values derived from
/// `DateTime.now()` stay fresh, and it is cancelled when the state is
/// disposed.
///
/// Mixing this in replaces the hand-rolled `Timer.periodic` + `setState` +
/// cancel boilerplate (TASK-0013). A state that needs its own
/// [initState]/[dispose] keeps the usual `super.` call ordering: the ticker
/// is started by the mixin's [initState] (run through `super.initState()`)
/// and cancelled by its [dispose] (run through `super.dispose()`).
///
/// Tests: screens using this mixin never settle under `pumpAndSettle` (a
/// new frame is scheduled every second) — use the bounded-pump convention
/// documented with `settleTickingScreens` in `test/helpers.dart`.
mixin PerSecondDisplayTicker<T extends StatefulWidget> on State<T> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
