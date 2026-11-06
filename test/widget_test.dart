import 'package:anaboliq/app.dart';
import 'package:anaboliq/data/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('navigation shell shows the Plans and History tabs (ADR-0005)',
      (tester) async {
    final db = createTestDatabase();
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const AnaboliqApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Two tabs are present; Plans is the initial tab and shows the real plan
    // screen (the in-memory test database has no plans → empty state).
    expect(find.text('Plans'), findsWidgets);
    expect(find.text('History'), findsOneWidget);
    expect(find.textContaining('No plans yet'), findsOneWidget);

    // Switching tabs shows the real history screen (TASK-0003) with its
    // calendar; the empty history shows the empty-state text. Bounded
    // pumping — the history screen runs a one-second display ticker for
    // running sessions, so `pumpAndSettle` would never settle.
    await tester.tap(find.text('History'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('calendarMonthLabel')), findsOneWidget);
    expect(find.textContaining('No sessions yet'), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });
}
