import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'features/theming/data/theme_preferences_repository.dart';
import 'features/theming/providers/theme_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Preload SharedPreferences before the first frame so the app renders
  // with the persisted theme preference immediately — no startup theme
  // flash (ADR-0006).
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        themePreferencesRepositoryProvider.overrideWithValue(
          SharedPrefsThemeRepository(prefs),
        ),
      ],
      child: const AnaboliqApp(),
    ),
  );
}
