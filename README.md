# anaboliq

A vibe-coded workout tracker and planner, focused on trend analysis and
progress tracking over time rather than just logging individual sessions.

Local-first: your workout data lives on your device.

## Running the project

Prerequisites: a working Flutter install with the Android toolchain set up
(see [Development setup](#development-setup) below), and a device connected
(physical phone with USB debugging enabled, or an emulator).

```bash
flutter pub get
flutter run
```

## Building an APK

```bash
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. Copy it
to your phone, or install directly over ADB:

```bash
adb install build/app/outputs/flutter-apk/app-release.apk
```

For a smaller APK split by CPU architecture:

```bash
flutter build apk --release --split-per-abi
```

## Development setup

You'll need:

- [Flutter SDK](https://docs.flutter.dev/get-started/install/linux)
- A JDK (17 recommended)
- Android SDK command-line tools (or Android Studio, which bundles them)
- USB debugging enabled on your phone if testing on a physical device

Run `flutter doctor -v` to check your setup and see what, if anything, is
missing.
