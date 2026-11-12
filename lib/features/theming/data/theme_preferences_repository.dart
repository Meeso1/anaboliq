import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_theme.dart';

/// Parses a persisted mode name (`'system' | 'light' | 'dark'`) into a
/// [ThemeMode]; any other value is treated as absent/invalid (`null`).
ThemeMode? _themeModeFromName(String? name) {
  switch (name) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    case 'system':
      return ThemeMode.system;
    default:
      return null;
  }
}

/// Reads and persists the user's appearance preference ([ThemePreference])
/// locally (ADR-0006). UI widgets never touch `shared_preferences`
/// directly — everything goes through this abstraction (ADR-0004 layering).
abstract interface class ThemePreferencesRepository {
  /// Synchronous one-shot read for the first frame. Returns `null` when the
  /// value is not (yet) available — callers fall back to
  /// [ThemePreference.defaults].
  ThemePreference? loadSync();

  /// Asynchronous read of the persisted preference. Returns the stored
  /// values, or the defaults if nothing was saved yet.
  Future<ThemePreference> load();

  /// Persists [preference].
  Future<void> save(ThemePreference preference);
}

/// `shared_preferences` keys for the two persisted preference scalars
/// (ADR-0006).
const _themeIdKey = 'app_theme_id';
const _themeModeKey = 'app_theme_mode';

/// `shared_preferences`-backed repository where the `SharedPreferences`
/// instance was preloaded before `runApp` (ADR-0006: no startup theme
/// flash — the first frame already renders with the persisted preference).
class SharedPrefsThemeRepository implements ThemePreferencesRepository {
  SharedPrefsThemeRepository(this._prefs);

  final SharedPreferences _prefs;

  @override
  ThemePreference? loadSync() {
    final themeId = _prefs.getString(_themeIdKey);
    final mode = _themeModeFromName(_prefs.getString(_themeModeKey));
    if (themeId == null || mode == null) {
      // Nothing (or something invalid) saved yet: the defaults apply
      // (docs/specs/app-theming.md).
      return null;
    }
    return ThemePreference(themeId: themeId, themeMode: mode);
  }

  @override
  Future<ThemePreference> load() async => loadSync() ?? ThemePreference.defaults;

  @override
  Future<void> save(ThemePreference preference) async {
    await _prefs.setString(_themeIdKey, preference.themeId);
    await _prefs.setString(_themeModeKey, preference.themeMode.name);
  }
}

/// `shared_preferences`-backed repository that loads the instance lazily.
///
/// For widget tests that mount `AnaboliqApp` directly without `main()` there
/// is no preloaded instance and the platform plugin is unavailable, so
/// `SharedPreferences.getInstance()` throws `MissingPluginException` (or
/// `PlatformException` / `UnimplementedError` in other headless contexts).
/// Instead of crashing, this repository falls back to an in-memory value —
/// the app still runs with sensible defaults and in-session mutations work
/// until the process ends (docs/specs/app-theming.md graceful degradation).
class LazySharedPrefsThemeRepository implements ThemePreferencesRepository {
  ThemePreference? _inMemory;

  @override
  ThemePreference? loadSync() => null;

  @override
  Future<ThemePreference> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeId = prefs.getString(_themeIdKey);
      final mode = _themeModeFromName(prefs.getString(_themeModeKey));
      if (themeId != null && mode != null) {
        return ThemePreference(themeId: themeId, themeMode: mode);
      }
    } on MissingPluginException {
      // Headless context (e.g. widget tests): fall through to memory.
    } on PlatformException {
      // Plugin present but the platform channel failed: degrade gracefully.
    } on UnimplementedError {
      // Stubbed platform interface without an implementation.
    }
    return _inMemory ?? ThemePreference.defaults;
  }

  @override
  Future<void> save(ThemePreference preference) async {
    _inMemory = preference;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeIdKey, preference.themeId);
      await prefs.setString(_themeModeKey, preference.themeMode.name);
    } on MissingPluginException {
      // Keep the in-memory value only.
    } on PlatformException {
      // Keep the in-memory value only.
    } on UnimplementedError {
      // Keep the in-memory value only.
    }
  }
}

/// Plain in-memory repository — useful for unit and widget tests that need
/// deterministic control over the persisted preference.
class InMemoryThemePreferencesRepository implements ThemePreferencesRepository {
  InMemoryThemePreferencesRepository([ThemePreference? initial])
    : _value = initial;

  ThemePreference? _value;

  @override
  ThemePreference? loadSync() => _value;

  @override
  Future<ThemePreference> load() async => _value ?? ThemePreference.defaults;

  @override
  Future<void> save(ThemePreference preference) async {
    _value = preference;
  }
}
