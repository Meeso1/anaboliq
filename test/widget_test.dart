import 'package:anaboliq/app.dart';
import 'package:anaboliq/data/providers.dart';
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

    // Switching tabs shows the history placeholder.
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.textContaining('TASK-0003'), findsOneWidget);

    await unmountTreeAndDrainTimers(tester);
  });
}
