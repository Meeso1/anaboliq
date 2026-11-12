---
id: ADR-0006
title: App theming architecture & preferences persistence
date: 2026-11-12
status: accepted
---

# ADR-0006: App theming architecture & preferences persistence

## Context

- `lib/app.dart` currently hardcodes a single `ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal))` with no `darkTheme`, no `themeMode`, and no user-facing theme switching.
- `anaboliq` is local-first (Android primary target), uses Riverpod 3.x with codegen (`ADR-0004`), and uses drift/SQLite for relational workout data (`ADR-0001`).
- We need light and dark themes styling Material 3 components app-wide, a structure where additional theme palettes can be added cleanly as a list, persisted selection across app restarts, and a temporary non-intrusive switcher until a dedicated Settings screen exists.

## Decision

- **Extensible theme registry (`AppThemeDefinition` list):** Define themes as a list of `AppThemeDefinition` entries, each carrying a stable `id`, display `name`, and per-mode `ThemeData` (`light` and `dark`). Each `ThemeData` configures `ColorScheme`, `TextTheme`, and component themes (`AppBarTheme`, `NavigationBarTheme`, `CardThemeData`, `InputDecorationTheme`, `FilledButtonThemeData`, `ElevatedButtonThemeData`, `OutlinedButtonThemeData`, `TextButtonThemeData`, `DialogThemeData`, `BottomSheetThemeData`, `DividerThemeData`, `ChipThemeData`, `SnackBarThemeData`, `ListTileThemeData`) so swapping themes affects colors, typography, and element styling consistently.
- **Persistence via `shared_preferences`:** Store the selected theme ID and `ThemeMode` (`system`, `light`, `dark`) using `shared_preferences` behind a plain Dart `ThemePreferencesRepository` interface, preserving the `ADR-0004` layering rule (UI widgets never touch `SharedPreferences` directly).
- **Riverpod state wiring:** Expose `ThemeController` (`@Riverpod(keepAlive: true)`) driving `MaterialApp.router`'s `theme`, `darkTheme`, and `themeMode`. In `main.dart`, `SharedPreferences.getInstance()` is preloaded before `runApp` and passed via `ProviderScope` override so the initial frame renders with the persisted preference (no startup theme flash). A lazy/safe fallback repository allows widget tests that mount `AnaboliqApp` directly without `main()` to run synchronously with defaults.
- **Temporary switcher placement:** Until a Settings screen exists (tracked in `TASK-0028`), place a subtle corner icon button overlaid in `_NavigationShell` (`lib/app.dart`) that opens a popup menu to choose `ThemeMode` and theme palette without altering layout.

## Alternatives Considered

- **Storing theme preferences in drift SQLite:** Rejected because adding a key-value settings table introduces schema migration overhead to the workout database for two scalar UI preferences, whereas `shared_preferences` is standard and lightweight for local app preferences.
- **Hardcoded single light/dark `ThemeData` pair:** Rejected because adding more themes later would require changing provider/persistence shapes rather than appending to a theme definition list.
- **Async `FutureProvider` blocking `MaterialApp.router`:** Rejected because showing a loading shell before `MaterialApp` adds startup flicker and complicates widget test setups across the suite.

## Consequences & Tradeoffs

- Adds the `shared_preferences` package dependency in `pubspec.yaml`.
- Preloading `SharedPreferences` in `main.dart` performs a small async read before `runApp`; widget tests that do not override `themePreferencesRepositoryProvider` fall back gracefully to in-memory defaults.
- The temporary corner switcher in `_NavigationShell` must be removed when `TASK-0028` moves appearance settings into a dedicated Settings screen.

## Code Entry Points

- `lib/features/theming/models/app_theme.dart` (`AppThemeDefinition`, `ThemePreference`, `appThemes`) — Theme registry and preference state model.
- `lib/features/theming/data/theme_preferences_repository.dart` (`ThemePreferencesRepository`, `SharedPrefsThemeRepository`) — Local persistence abstraction over `shared_preferences`.
- `lib/features/theming/providers/theme_providers.dart` (`themePreferencesRepositoryProvider`, `ThemeController`) — Riverpod state and repository wiring.
- `lib/features/theming/widgets/theme_switcher_button.dart` (`ThemeSwitcherButton`) — Temporary subtle corner switcher popup menu.
- `lib/main.dart`, `lib/app.dart` (`AnaboliqApp`, `_NavigationShell`) — Preloaded `ProviderScope` override, `MaterialApp.router` theme wiring, and shell overlay.
