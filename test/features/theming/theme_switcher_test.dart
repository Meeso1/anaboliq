import 'package:anaboliq/app.dart';
import 'package:anaboliq/data/providers.dart';
import 'package:anaboliq/features/theming/data/theme_preferences_repository.dart';
import 'package:anaboliq/features/theming/models/app_theme.dart';
import 'package:anaboliq/features/theming/providers/theme_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Mounts `AnaboliqApp` on an in-memory database with an
/// [InMemoryThemePreferencesRepository] and returns the repository so the
/// test can assert persistence directly.
Future<(InMemoryThemePreferencesRepository, Future<void> Function())>
mountApp(WidgetTester tester, {ThemePreference? initial}) async {
  final db = createTestDatabase();
  addTearDown(db.close);
  final repo = InMemoryThemePreferencesRepository(initial);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        themePreferencesRepositoryProvider.overrideWithValue(repo),
      ],
      child: const AnaboliqApp(),
    ),
  );
  return (repo, () => unmountTreeAndDrainTimers(tester));
}

MaterialApp _materialApp(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp));

void main() {
  testWidgets(
    'defaults to the teal theme in system mode with the corner switcher '
    'present (ADR-0006)',
    (tester) async {
      await mountApp(tester);
      await tester.pumpAndSettle();

      final app = _materialApp(tester);
      final defaultTheme = resolveAppTheme(defaultThemeId);
      expect(app.themeMode, ThemeMode.system);
      expect(app.theme, same(defaultTheme.light));
      expect(app.darkTheme, same(defaultTheme.dark));
      expect(find.byKey(const Key('themeSwitcherButton')), findsOneWidget);

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets(
    'switching to Dark and then Light via the popup menu updates '
    'themeMode and persists',
    (tester) async {
      final (repo, done) = await mountApp(tester);
      await tester.pumpAndSettle();

      // Open the switcher menu and pick Dark.
      await tester.tap(find.byKey(const Key('themeSwitcherButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('themeMode_system')), findsOneWidget);
      expect(find.byKey(const Key('themeMode_light')), findsOneWidget);
      expect(find.byKey(const Key('themeMode_dark')), findsOneWidget);
      await tester.tap(find.byKey(const Key('themeMode_dark')));
      await tester.pumpAndSettle();

      var app = _materialApp(tester);
      expect(app.themeMode, ThemeMode.dark);
      expect(
        repo.loadSync(),
        const ThemePreference(themeId: defaultThemeId, themeMode: ThemeMode.dark),
      );

      // Switch back to Light through the same menu.
      await tester.tap(find.byKey(const Key('themeSwitcherButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('themeMode_light')));
      await tester.pumpAndSettle();

      app = _materialApp(tester);
      expect(app.themeMode, ThemeMode.light);
      expect(
        repo.loadSync(),
        const ThemePreference(
          themeId: defaultThemeId,
          themeMode: ThemeMode.light,
        ),
      );

      await done();
    },
  );

  testWidgets(
    'switching the theme palette updates MaterialApp.theme and persists',
    (tester) async {
      final (repo, done) = await mountApp(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('themeSwitcherButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('themePalette_cobalt')), findsOneWidget);
      expect(find.byKey(const Key('themePalette_ember')), findsOneWidget);
      await tester.tap(find.byKey(const Key('themePalette_cobalt')));
      await tester.pumpAndSettle();

      final app = _materialApp(tester);
      final cobalt = resolveAppTheme('cobalt');
      expect(app.theme, same(cobalt.light));
      expect(app.darkTheme, same(cobalt.dark));
      expect(
        app.theme!.colorScheme.primary,
        cobalt.light.colorScheme.primary,
      );
      expect(app.themeMode, ThemeMode.system);
      expect(
        repo.loadSync(),
        const ThemePreference(themeId: 'cobalt', themeMode: ThemeMode.system),
      );

      await done();
    },
  );

  testWidgets(
    'a pre-populated repository restores the persisted theme and mode on '
    'the initial frame',
    (tester) async {
      await mountApp(
        tester,
        initial: const ThemePreference(
          themeId: 'ember',
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      final app = _materialApp(tester);
      final ember = resolveAppTheme('ember');
      expect(app.themeMode, ThemeMode.dark);
      expect(app.theme, same(ember.light));
      expect(app.darkTheme, same(ember.dark));

      await unmountTreeAndDrainTimers(tester);
    },
  );

  testWidgets(
    'existing Plans/History navigation still works with the overlay present',
    (tester) async {
      await mountApp(tester);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('themeSwitcherButton')), findsOneWidget);
      expect(find.textContaining('No plans yet'), findsOneWidget);

      // Switch to the History tab (bounded pumping — see helpers.dart).
      await tester.tap(find.text('History'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const Key('calendarMonthLabel')), findsOneWidget);
      expect(find.byKey(const Key('themeSwitcherButton')), findsOneWidget);

      await unmountTreeAndDrainTimers(tester);
    },
  );
}
