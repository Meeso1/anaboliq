import 'package:anaboliq/features/shared/widgets/per_second_display_ticker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Unit tests for the [PerSecondDisplayTicker] mixin (TASK-0013): one
/// rebuild per elapsed second, none for shorter pumps, and the timer is
/// cancelled when the state is disposed (no pending-timer invariant failure).
void main() {
  testWidgets('rebuilds once per elapsed second and stops on dispose',
      (tester) async {
    var builds = 0;
    await tester.pumpWidget(_TickerProbe(onBuild: () => builds++));
    expect(builds, 1);

    await tester.pump(const Duration(seconds: 1));
    expect(builds, 2);
    await tester.pump(const Duration(seconds: 1));
    expect(builds, 3);

    // Frames shorter than a second do not tick on their own — only the
    // crossing of the full second does (why bounded pump loops in ticking
    // screen tests pump many short frames without settling).
    await tester.pump(const Duration(milliseconds: 999));
    expect(builds, 3);
    await tester.pump(const Duration(milliseconds: 1));
    expect(builds, 4);

    // Unmounting cancels the ticker: pumping on without the tree must not
    // rebuild anything (and must leave no pending timer).
    await tester.pumpWidget(const SizedBox.shrink());
    builds = 0;
    await tester.pump(const Duration(seconds: 5));
    expect(builds, 0);
  });
}

class _TickerProbe extends StatefulWidget {
  const _TickerProbe({required this.onBuild});

  final VoidCallback onBuild;

  @override
  State<_TickerProbe> createState() => _TickerProbeState();
}

class _TickerProbeState extends State<_TickerProbe>
    with PerSecondDisplayTicker {
  @override
  Widget build(BuildContext context) {
    widget.onBuild();
    return const SizedBox.shrink();
  }
}
