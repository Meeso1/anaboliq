---
title: App Theming & Appearance
status: active
updated: 2026-11-12
related_adrs:
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
  - docs/adr/0006-app-theming-and-preferences.md
---

# App Theming & Appearance

## Overview

Controls the visual appearance of `anaboliq` across light and dark modes, manages selectable theme definitions, persists the user's choice locally across restarts, and provides a temporary non-intrusive theme switcher until a dedicated Settings screen is introduced.

## Code Entry Points

- `lib/features/theming/models/app_theme.dart` (`AppThemeDefinition`, `ThemePreference`, `appThemes`) — Registered theme definitions (each with light and dark `ThemeData`) and active preference state.
- `lib/features/theming/data/theme_preferences_repository.dart` (`ThemePreferencesRepository`, `SharedPrefsThemeRepository`) — Reads and persists theme ID and theme mode locally.
- `lib/features/theming/providers/theme_providers.dart` (`themePreferencesRepositoryProvider`, `ThemeController`) — Riverpod notifier driving `MaterialApp.router`.
- `lib/features/theming/widgets/theme_switcher_button.dart` (`ThemeSwitcherButton`) — Temporary corner icon button and popup menu for switching modes and themes.
- `lib/main.dart` — Preloads `SharedPreferences` and injects `themePreferencesRepositoryProvider`.
- `lib/app.dart` (`AnaboliqApp`, `_NavigationShell`) — Wires `theme`, `darkTheme`, and `themeMode` on `MaterialApp.router` and mounts the temporary corner switcher inside `_NavigationShell`.

## User Flows & Behavior

### Theme Modes & Registered Themes

- The app supports three brightness modes: **System** (follows OS brightness), **Light**, and **Dark**.
- Themes are registered in an ordered list of named definitions (starting with **Teal** as the default theme and **Cobalt** as an additional built-in palette so multi-theme switching works out of the box).
- Each theme provides tailored light and dark styling for Material 3 color schemes, typography, app bars, bottom navigation bar, cards, inputs, buttons, dialogs, bottom sheets, chips, dividers, list tiles, and snackbars.

### Temporary Corner Theme Switcher

- On the main navigation shell (Plans and History tabs), a subtle, compact icon button sits overlaid in the bottom-right corner of the navigation bar so it does not disturb layout or collide with screen app-bar actions.
- Tapping the icon opens a popup menu listing:
  - Brightness modes (**System**, **Light**, **Dark**) with the active mode checked.
  - Available themes from the theme registry with the active theme checked.
- Selecting any option updates the app's active theme/mode immediately and persists the choice.
- This corner placement is temporary until a Settings screen is added (`TASK-0028`).

### Persistence & Fallback

- Selected theme ID and brightness mode persist locally via `shared_preferences` across app restarts.
- If no preference has been saved yet, the app defaults to **System** mode and the first registered theme (**Teal**).
- If a saved theme ID is no longer present in the registry, the app falls back to the default theme without crashing.

## Domain Rules & Constraints

- **Semantic token usage:** Screens and widgets consume `Theme.of(context)` (`ColorScheme` and `TextTheme` roles) rather than hardcoded palette colors so theme changes propagate across all features (Plans, Exercises, Session, History).
- **Local-first:** Theme loading and saving require no network access and degrade gracefully to defaults if local preference storage is unavailable (such as headless widget tests).
