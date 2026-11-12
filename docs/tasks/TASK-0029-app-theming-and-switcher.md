---
id: TASK-0029
title: Implement extensible light/dark app theming, persistence, and corner switcher
query: status:done type:feature priority:medium
created: 2026-11-12
updated: 2026-11-12
specs:
  - docs/specs/app-theming.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
  - docs/adr/0006-app-theming-and-preferences.md
spec_commit: 665ef44728cad2c12f0f570027012dbf2e742e23
entry_points:
  - lib/features/theming/models/app_theme.dart
  - lib/features/theming/data/theme_preferences_repository.dart
  - lib/features/theming/providers/theme_providers.dart
  - lib/features/theming/widgets/theme_switcher_button.dart
  - lib/main.dart
  - lib/app.dart
---

# TASK-0029: Implement extensible light/dark app theming, persistence, and corner switcher

## Context / Description

Replace the single hardcoded teal `ThemeData` in `lib/app.dart` with an extensible light/dark theming system, Riverpod state management, `shared_preferences` persistence, and a temporary subtle corner switcher in `_NavigationShell` per `docs/specs/app-theming.md` and `ADR-0006`.

## Scope & Acceptance Criteria

- [x] Add `shared_preferences` to `pubspec.yaml`.
- [x] Define `AppThemeDefinition` and an extensible `appThemes` list (at least Teal default and a second theme such as Cobalt, each with full light and dark `ThemeData` covering `colorScheme`, `textTheme`, `appBarTheme`, `navigationBarTheme`, `cardTheme`, `inputDecorationTheme`, button themes, `dialogTheme`, `bottomSheetTheme`, `dividerTheme`, `chipTheme`, `snackBarTheme`, and `listTileTheme`).
- [x] Implement `ThemePreferencesRepository` / `SharedPrefsThemeRepository` (with graceful fallback when `SharedPreferences` plugin is unavailable in headless widget tests) and `ThemeController` Riverpod provider (`@Riverpod(keepAlive: true)`).
- [x] Preload `SharedPreferences` in `lib/main.dart` and wire `theme`, `darkTheme`, and `themeMode` in `lib/app.dart`'s `AnaboliqApp`.
- [x] Add subtle corner `ThemeSwitcherButton` overlaid in `_NavigationShell` opening a popup menu for modes (System, Light, Dark) and registered themes without disturbing layout.
- [x] Add unit and widget tests for repository persistence, provider state/fallback, and corner switcher UI; ensure `flutter analyze` and `flutter test` pass.

## Notes / Resolution

Follow-up task `TASK-0028` tracks moving the corner switcher into Settings once a Settings screen exists.
