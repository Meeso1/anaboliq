import 'package:anaboliq/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  testWidgets('navigation shell shows the Plans and History tabs (ADR-0005)',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AnaboliqApp()));
    await tester.pumpAndSettle();

    // Two tabs are present; Plans is the initial tab.
    expect(find.text('Plans'), findsWidgets);
    expect(find.text('History'), findsOneWidget);
    expect(find.textContaining('TASK-0001'), findsOneWidget);

    // Switching tabs shows the history placeholder.
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.textContaining('TASK-0003'), findsOneWidget);
  });
}
