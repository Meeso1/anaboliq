import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/theme_preferences_repository.dart';
import '../models/app_theme.dart';

part 'theme_providers.g.dart';

/// App-lifetime [ThemePreferencesRepository] (ADR-0006). The default wires
/// the lazy/safe `shared_preferences` fallback repository, so widget tests
/// that mount `AnaboliqApp` without `main()` run synchronously with
/// defaults; `main.dart` overrides this provider with the preloaded
/// `SharedPrefsThemeRepository` for real startup.
@Riverpod(keepAlive: true)
ThemePreferencesRepository themePreferencesRepository(Ref ref) {
  return LazySharedPrefsThemeRepository();
}

/// The active appearance preference ([ThemePreference]) driving
/// `MaterialApp.router`'s `theme`, `darkTheme`, and `themeMode` (ADR-0006).
///
/// Hydration strategy: `build()` returns synchronously — either the value
/// from `loadSync()` (preloaded repository in `main.dart`) or
/// [ThemePreference.defaults], then re-creates the state from the
/// repository's async `load()` once available, so widget tests without a
/// preloaded instance still render immediately.
@Riverpod(keepAlive: true)
class ThemeController extends _$ThemeController {
  bool _userMutated = false;

  @override
  ThemePreference build() {
    final repo = ref.watch(themePreferencesRepositoryProvider);
    final synced = repo.loadSync();
    if (synced != null) return synced;
    _hydrate(repo);
    return ThemePreference.defaults;
  }

  /// Applies the asynchronously loaded preference unless the user already
  /// picked one in this session (first-write-wins over the async read).
  Future<void> _hydrate(ThemePreferencesRepository repo) async {
    final loaded = await repo.load();
    if (_userMutated) return;
    if (ref.mounted && state == ThemePreference.defaults) {
      state = loaded;
    }
  }

  /// Switches the brightness mode (System / Light / Dark) and persists it.
  Future<void> setThemeMode(ThemeMode mode) =>
      setPreference(state.copyWith(themeMode: mode));

  /// Switches the theme palette by [id] and persists it. Unknown ids
  /// normalize to the resolved fallback theme id.
  Future<void> setThemeId(String id) =>
      setPreference(state.copyWith(themeId: resolveAppTheme(id).id));

  /// Applies [preference] and persists it through the repository.
  Future<void> setPreference(ThemePreference preference) async {
    _userMutated = true;
    if (ref.mounted) state = preference;
    await ref.read(themePreferencesRepositoryProvider).save(preference);
  }
}
