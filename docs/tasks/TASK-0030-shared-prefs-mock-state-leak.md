---
id: TASK-0030
title: Contain shared_preferences mock state leakage in tests
query: status:open type:tech-debt priority:low
created: 2026-11-12
updated: 2026-11-12
specs:
  - docs/specs/app-theming.md
adrs:
  - docs/adr/0006-app-theming-and-preferences.md
spec_commit: 665ef44728cad2c12f0f570027012dbf2e742e23
entry_points:
  - test/features/theming/theme_preferences_repository_test.dart
  - lib/features/theming/data/theme_preferences_repository.dart
---

# TASK-0030: Contain shared_preferences mock state leakage in tests

## Context / Description

`SharedPreferences.setMockInitialValues` replaces the **global**
`SharedPreferencesStorePlatform` singleton (and clears the static
`_completer` cache), which leaks into every later test in the same test
file/process. In `test/features/theming/theme_preferences_repository_test.dart`
this forces the `LazySharedPrefsThemeRepository` fallback test (which must
exercise the real `MissingPluginException` headless path) to run **first**,
with an ordering comment. Any future test added above it that installs the
mock will silently break the fallback coverage.

## Observed Friction

- Test-order coupling inside `theme_preferences_repository_test.dart` is
  invisible to readers until they hit the ordering comment.
- The same leak will bite any future test file that mixes mock-backed and
  plugin-unavailable `shared_preferences` tests.

## Scope & Acceptance Criteria

- [ ] Replace the implicit ordering contract with an explicit containment
      mechanism: either a throwing fake `SharedPreferencesStorePlatform`
      (`isMock => true`) installed per-test with `addTearDown` restore, or a
      shared test helper in `test/helpers.dart` that scopes mock prefs to a
      single test.
- [ ] Move the helper usage across the theming tests; delete the ordering
      comment in `theme_preferences_repository_test.dart`.
- [ ] `flutter test` stays green.

## Notes / Resolution

Open. Low urgency — purely a test-hygiene improvement.
