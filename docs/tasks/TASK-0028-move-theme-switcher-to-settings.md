---
id: TASK-0028
title: Move theme switcher from corner overlay into Settings screen
query: status:open type:chore priority:low
created: 2026-11-12
updated: 2026-11-12
specs:
  - docs/specs/app-theming.md
adrs:
  - docs/adr/0005-navigation-shell.md
  - docs/adr/0006-app-theming-and-preferences.md
spec_commit: 665ef44728cad2c12f0f570027012dbf2e742e23
entry_points:
  - lib/app.dart
  - lib/features/theming/widgets/theme_switcher_button.dart
---

# TASK-0028: Move theme switcher from corner overlay into Settings screen

## Context / Description

Because `anaboliq` does not yet have a Settings screen, the theme and brightness mode switcher currently lives in a temporary subtle icon overlay in `_NavigationShell` (`docs/specs/app-theming.md`, `ADR-0006`). Once a dedicated Settings screen is introduced, theme selection should move there and the temporary corner overlay should be removed.

## Scope & Acceptance Criteria

- [ ] Add theme mode (System / Light / Dark) and theme palette selection controls to the Settings screen wired to `themeControllerProvider`.
- [ ] Remove the temporary corner `ThemeSwitcherButton` overlay from `_NavigationShell` in `lib/app.dart` (and delete `lib/features/theming/widgets/theme_switcher_button.dart` if no longer used).
- [ ] Update `docs/specs/app-theming.md` and `docs/adr/0006-app-theming-and-preferences.md` to reflect the Settings screen entry point and remove temporary placement notes.
- [ ] Verify with widget tests that changing theme/mode in Settings updates `MaterialApp` and persists across restarts.

## Notes / Resolution

Deferred until a Settings screen/route exists.
