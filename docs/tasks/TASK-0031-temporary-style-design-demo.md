---
id: TASK-0031
title: Temporary live style-design demo panel (branch-only)
query: status:done type:chore priority:low
created: 2026-11-12
updated: 2026-11-12
specs:
  - docs/specs/app-theming.md
adrs:
  - docs/adr/0004-state-management-riverpod.md
  - docs/adr/0005-navigation-shell.md
  - docs/adr/0006-app-theming-and-preferences.md
spec_commit: 11dddc7ee2cedbd06c7b752727b7434e923d533f
entry_points:
  - lib/features/style_demo/models/style_demo_config.dart
  - lib/features/style_demo/providers/style_demo_providers.dart
  - lib/features/style_demo/style_demo_routes.dart
  - lib/features/style_demo/style_demo_screen.dart
  - lib/features/theming/widgets/theme_switcher_button.dart
  - lib/app.dart
---

# TASK-0031: Temporary live style-design demo panel (branch-only)

## Context / Description

Provide a temporary, branch-only (`feature/style-demo`) runtime style-design workbench built on top of `main`'s theming architecture (`docs/specs/app-theming.md`, `ADR-0006`) so visual parameters can be tuned live in `flutter run` and exported as Dart `ThemeData(...)` code without rebuilding. This branch must never be merged into `main`.

## Scope & Acceptance Criteria

- [x] Add `StyleDemoConfig` model (`hue`, `saturation`, `brightness`, `fontFamily`, `textScale`, `cornerRadius`, `cardElevation`, `useCupertinoIcons`, `enabled`) with `toThemeData()` and `toDartCode()` export helper.
- [x] Add `StyleDemoController` Riverpod notifier (`@Riverpod(keepAlive: true)`) flowing live overrides into `AnaboliqApp` (`lib/app.dart`).
- [x] Add `StyleDemoScreen` (`/\_style-demo`, outside `_NavigationShell`) with live preview, sliders/toggles/pickers, and a **Print ThemeData** export button (printing to console + copying to clipboard + showing snippet dialog/snackbar).
- [x] Wire opening the demo via long-press on `ThemeSwitcherButton` (and debug-mode menu entry) without disrupting normal app navigation.
- [x] Add unit & widget tests for `StyleDemoConfig` (`toThemeData`, `toDartCode`), `StyleDemoController`, long-press/navigation into `StyleDemoScreen`, live slider updates affecting `MaterialApp`, and console/UI code export.
- [x] Verify `flutter analyze --no-fatal-infos` and `flutter test` pass cleanly on the branch.

## Notes / Resolution

Branch-only (`feature/style-demo`); do not merge into `main`.
