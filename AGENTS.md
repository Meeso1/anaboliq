# AGENTS.md

## Project

`anaboliq` is a workout tracker and planner app focused on trend analysis and
progress tracking over time (not just logging individual sessions).

## Technology

- **Flutter/Dart**, targeting Android (only platform actively developed
  right now; other platform folders may exist from `flutter create` scaffolding
  but are not a priority).
- **Local-first**, likely local-only for now. Optional sync may be added
  later, but should never be a hard requirement for the app to function.
- **SQLite** for persistent storage (exact package choice, e.g. `drift` vs
  `sqflite`, still to be finalized/documented once added).
- Development happens on Linux (Pop!_OS). Avoid suggesting tools/workflows
  that don't work well on Linux.

## Key runtime requirements

- A workout in progress must show a **persistent notification** while
  running.
- Time-based exercises must **play a sound when they end**, even when the
  app is backgrounded or the screen is locked. This requires the timer to be
  driven by a native Android foreground service, not by a Dart-side timer
  that can be suspended by the OS.
- The app may access **location data** for some features.
- Must be buildable as an installable **APK** for local sideloading (no Play
  Store distribution planned at this stage).

## Status

This file is intentionally minimal and will be expanded (project structure,
conventions, code style, etc.) as the project develops.
