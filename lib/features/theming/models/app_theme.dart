import 'package:flutter/material.dart';

/// Stable id of the default theme (docs/specs/app-theming.md). Used when no
/// preference has been saved yet and when a saved id is no longer in the
/// registry — the app falls back to this theme without crashing.
const defaultThemeId = 'teal';

/// Immutable theme registry entry: a stable [id], a display [name], and
/// prebuilt light and dark [ThemeData] variants (ADR-0006).
///
/// Themes are added by appending to [appThemes] — no provider, persistence,
/// or UI shape changes are needed to introduce a new palette.
class AppThemeDefinition {
  const AppThemeDefinition({
    required this.id,
    required this.name,
    required this.light,
    required this.dark,
  });

  /// Stable identifier persisted in `shared_preferences`
  /// (`'app_theme_id'`).
  final String id;

  /// Human-readable display name shown in the switcher menu.
  final String name;

  /// `ThemeData` used when the app renders in light brightness.
  final ThemeData light;

  /// `ThemeData` used when the app renders in dark brightness.
  final ThemeData dark;
}

/// The user's persisted appearance preference: which registered theme to use
/// and which brightness mode to apply (ADR-0006).
class ThemePreference {
  const ThemePreference({required this.themeId, required this.themeMode});

  /// Factory default: the default theme following the OS brightness
  /// (docs/specs/app-theming.md).
  static const ThemePreference defaults = ThemePreference(
    themeId: defaultThemeId,
    themeMode: ThemeMode.system,
  );

  /// Id of the selected [AppThemeDefinition] in [appThemes].
  final String themeId;

  /// Brightness mode applied on top of the selected theme.
  final ThemeMode themeMode;

  ThemePreference copyWith({String? themeId, ThemeMode? themeMode}) =>
      ThemePreference(
        themeId: themeId ?? this.themeId,
        themeMode: themeMode ?? this.themeMode,
      );

  @override
  bool operator ==(Object other) =>
      other is ThemePreference &&
      other.themeId == themeId &&
      other.themeMode == themeMode;

  @override
  int get hashCode => Object.hash(themeId, themeMode);
}

/// Builds a comprehensive Material 3 [ThemeData] from [seedColor] for
/// [brightness] (ADR-0006): color scheme, typography, and the shared
/// component themes (app bar, navigation bar, cards, inputs, buttons,
/// dialogs, bottom sheets, chips, dividers, list tiles, snackbars) so a
/// palette swap restyles the whole app consistently.
ThemeData _buildThemeData({
  required Brightness brightness,
  required Color seedColor,
}) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: seedColor,
    brightness: brightness,
  );

  // Typography: derived from the default per-brightness text theme, with
  // explicit weights and letter spacing on the roles the app leans on.
  // Colors/brightness are preserved from the base theme so text stays
  // legible in both modes.
  final baseTextTheme = ThemeData(brightness: brightness).textTheme;
  final textTheme = baseTextTheme.copyWith(
    headlineSmall: baseTextTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      color: colorScheme.onSurface,
    ),
    titleLarge: baseTextTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      color: colorScheme.onSurface,
    ),
    titleMedium: baseTextTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.15,
      color: colorScheme.onSurface,
    ),
    titleSmall: baseTextTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      color: colorScheme.onSurface,
    ),
    labelLarge: baseTextTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
      color: colorScheme.primary,
    ),
    bodyMedium: baseTextTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w400,
      letterSpacing: 0.25,
      color: colorScheme.onSurface,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: colorScheme.surface,
      foregroundColor: colorScheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 2,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colorScheme.surfaceContainerHighest,
      indicatorColor: colorScheme.primaryContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final base = textTheme.labelMedium ?? const TextStyle(fontSize: 12);
        return base.copyWith(
          fontWeight:
              states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
          color:
              states.contains(WidgetState.selected)
                  ? colorScheme.onSurface
                  : colorScheme.onSurfaceVariant,
        );
      }),
    ),
    cardTheme: CardThemeData(
      color: colorScheme.surfaceContainerLow,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colorScheme.surfaceContainerHighest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.primary, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: textTheme.labelLarge,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: textTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: colorScheme.outline),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: textTheme.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: textTheme.labelLarge),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: textTheme.titleLarge,
      contentTextStyle: textTheme.bodyMedium,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colorScheme.surfaceContainerLow,
      modalBackgroundColor: colorScheme.surfaceContainerLow,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colorScheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colorScheme.surfaceContainerHighest,
      selectedColor: colorScheme.primaryContainer,
      labelStyle: textTheme.labelLarge,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colorScheme.inverseSurface,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: colorScheme.onInverseSurface,
      ),
      actionTextColor: colorScheme.inversePrimary,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      iconColor: colorScheme.onSurfaceVariant,
      titleTextStyle: textTheme.titleMedium,
      subtitleTextStyle: textTheme.bodyMedium,
    ),
  );
}

/// The registered app themes in display order (docs/specs/app-theming.md).
/// The first entry is the default ([defaultThemeId]); appending a new
/// definition here is all it takes to expose another palette.
final List<AppThemeDefinition> appThemes = [
  AppThemeDefinition(
    id: 'teal',
    name: 'Teal',
    light: _buildThemeData(brightness: Brightness.light, seedColor: Colors.teal),
    dark: _buildThemeData(brightness: Brightness.dark, seedColor: Colors.teal),
  ),
  AppThemeDefinition(
    id: 'cobalt',
    name: 'Cobalt',
    light: _buildThemeData(
      brightness: Brightness.light,
      seedColor: Color(0xFF2B59C3),
    ),
    dark: _buildThemeData(
      brightness: Brightness.dark,
      seedColor: Color(0xFF2B59C3),
    ),
  ),
  AppThemeDefinition(
    id: 'ember',
    name: 'Ember',
    light: _buildThemeData(
      brightness: Brightness.light,
      seedColor: Color(0xFFD96B27),
    ),
    dark: _buildThemeData(
      brightness: Brightness.dark,
      seedColor: Color(0xFFD96B27),
    ),
  ),
];

/// Resolves [id] to a registered [AppThemeDefinition]. Unknown or stale ids
/// (e.g. a palette removed from the registry) fall back to the first theme
/// instead of crashing (docs/specs/app-theming.md).
AppThemeDefinition resolveAppTheme(String id) =>
    appThemes.where((theme) => theme.id == id).firstOrNull ?? appThemes.first;
