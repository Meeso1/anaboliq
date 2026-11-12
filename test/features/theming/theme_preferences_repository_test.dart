import 'package:anaboliq/features/theming/data/theme_preferences_repository.dart';
import 'package:anaboliq/features/theming/models/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Initialize the test binding so the platform channel reports a proper
  // `MissingPluginException` for the unmocked `shared_preferences` channel
  // (the fallback test below relies on that error surfacing).
  TestWidgetsFlutterBinding.ensureInitialized();

  // NOTE: this group must run **before** any `SharedPreferences
  // .setMockInitialValues` test in this file — the mock replaces the global
  // `SharedPreferencesStorePlatform` singleton, which leaks into later
  // tests. Here no mock is installed yet, so `SharedPreferences
  // .getInstance()` fails with `MissingPluginException`, exercising the
  // real headless fallback path widget tests without `main()` hit.
  group('LazySharedPrefsThemeRepository', () {
    test('falls back to in-memory value when the plugin is unavailable',
        () async {
      final repo = LazySharedPrefsThemeRepository();
      expect(repo.loadSync(), isNull);
      expect(await repo.load(), ThemePreference.defaults);

      await repo.save(
        const ThemePreference(themeId: 'ember', themeMode: ThemeMode.dark),
      );
      expect(
        await repo.load(),
        const ThemePreference(themeId: 'ember', themeMode: ThemeMode.dark),
      );
    });

    test('loadSync always returns null (async-only repository)', () async {
      final repo = LazySharedPrefsThemeRepository();
      await repo.save(ThemePreference.defaults);
      expect(repo.loadSync(), isNull);
    });
  });

  group('SharedPrefsThemeRepository', () {
    test('loadSync returns null when nothing was saved yet', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = SharedPrefsThemeRepository(
        await SharedPreferences.getInstance(),
      );
      expect(repo.loadSync(), isNull);
      expect(await repo.load(), ThemePreference.defaults);
    });

    test('round-trips theme id and mode through save/loadSync', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = SharedPrefsThemeRepository(
        await SharedPreferences.getInstance(),
      );

      await repo.save(
        const ThemePreference(themeId: 'cobalt', themeMode: ThemeMode.dark),
      );
      expect(
        repo.loadSync(),
        const ThemePreference(themeId: 'cobalt', themeMode: ThemeMode.dark),
      );
      expect(
        await repo.load(),
        const ThemePreference(themeId: 'cobalt', themeMode: ThemeMode.dark),
      );

      await repo.save(
        const ThemePreference(themeId: 'ember', themeMode: ThemeMode.light),
      );
      expect(
        repo.loadSync(),
        const ThemePreference(themeId: 'ember', themeMode: ThemeMode.light),
      );
    });

    test('falls back to defaults for invalid saved values', () async {
      SharedPreferences.setMockInitialValues({
        'app_theme_id': 'gone',
        'app_theme_mode': 'sepia',
      });
      final repo = SharedPrefsThemeRepository(
        await SharedPreferences.getInstance(),
      );
      // An invalid mode name makes the persisted pair unreadable → null sync
      // read; load() degrades to the defaults (docs/specs/app-theming.md).
      expect(repo.loadSync(), isNull);
      expect(await repo.load(), ThemePreference.defaults);
    });

    test('missing mode key yields defaults even with a valid theme id',
        () async {
      SharedPreferences.setMockInitialValues({'app_theme_id': 'cobalt'});
      final repo = SharedPrefsThemeRepository(
        await SharedPreferences.getInstance(),
      );
      expect(repo.loadSync(), isNull);
      expect(await repo.load(), ThemePreference.defaults);
    });

    test('valid partial pair (id + mode) round-trips', () async {
      SharedPreferences.setMockInitialValues({
        'app_theme_id': 'ember',
        'app_theme_mode': 'system',
      });
      final repo = SharedPrefsThemeRepository(
        await SharedPreferences.getInstance(),
      );
      expect(
        repo.loadSync(),
        const ThemePreference(themeId: 'ember', themeMode: ThemeMode.system),
      );
    });
  });

  group('InMemoryThemePreferencesRepository', () {
    test('starts empty by default and accepts saves', () async {
      final repo = InMemoryThemePreferencesRepository();
      expect(repo.loadSync(), isNull);
      expect(await repo.load(), ThemePreference.defaults);

      await repo.save(
        const ThemePreference(themeId: 'cobalt', themeMode: ThemeMode.light),
      );
      expect(
        repo.loadSync(),
        const ThemePreference(themeId: 'cobalt', themeMode: ThemeMode.light),
      );
    });

    test('starts with the supplied initial preference', () async {
      final initial = const ThemePreference(
        themeId: 'ember',
        themeMode: ThemeMode.dark,
      );
      final repo = InMemoryThemePreferencesRepository(initial);
      expect(repo.loadSync(), initial);
      expect(await repo.load(), initial);
    });
  });

  test('resolveAppTheme falls back to the default theme for unknown ids',
      () {
    expect(resolveAppTheme('cobalt').id, 'cobalt');
    expect(resolveAppTheme('teal').id, 'teal');
    expect(resolveAppTheme('no-such-theme').id, defaultThemeId);
    expect(defaultThemeId, 'teal');
  });
}
