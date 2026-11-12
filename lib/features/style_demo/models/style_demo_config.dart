import 'package:flutter/material.dart';

/// Immutable runtime style configuration for the temporary, branch-only
/// live style-design demo (TASK-0031, `feature/style-demo`).
///
/// When [enabled] is `false` the app uses the normal `ThemeController`
/// themes unchanged; tweaking any control in the demo turns
/// [enabled] on, after which [toThemeData] overrides `MaterialApp`'s
/// theme live. [toDartCode] exports the current configuration as a
/// paste-ready `ThemeData(...)` snippet for
/// `lib/features/theming/models/app_theme.dart` on `main`.
class StyleDemoConfig {
  const StyleDemoConfig({
    this.enabled = false,
    this.hue = 174.0,
    this.saturation = 0.72,
    this.brightness = Brightness.light,
    this.fontFamily,
    this.textScale = 1.0,
    this.cornerRadius = 14.0,
    this.cardElevation = 0.0,
    this.useCupertinoIcons = false,
  });

  /// Whether the demo theme overrides the app's normal themes. Set to
  /// `true` by every demo control except the toggle itself.
  final bool enabled;

  /// Seed hue in degrees (`0.0..360.0`).
  final double hue;

  /// Seed saturation (`0.2..1.0`).
  final double saturation;

  /// Base brightness of the generated `ColorScheme`.
  final Brightness brightness;

  /// Font family applied to the text theme (`null` = platform default).
  final String? fontFamily;

  /// Typography scale factor applied to the text theme (`0.8..1.35`).
  final double textScale;

  /// Corner radius in logical pixels for cards, dialogs, chips, and
  /// related surfaces (`0.0..28.0`).
  final double cornerRadius;

  /// Card elevation in logical pixels (`0.0..6.0`).
  final double cardElevation;

  /// Whether Cupertino icon equivalents are swapped in where feasible.
  final bool useCupertinoIcons;

  /// Seed color derived from hue, saturation, and brightness. The lightness
  /// keeps the seed in a mid-tone range that `ColorScheme.fromSeed` turns
  /// into balanced tonal palettes for both brightnesses.
  Color get seedColor => HSLColor.fromAHSL(
    1.0,
    hue.clamp(0.0, 360.0),
    saturation.clamp(0.0, 1.0),
    brightness == Brightness.dark ? 0.45 : 0.42,
  ).toColor();

  /// Returns a copy with the given fields replaced. Pass
  /// [clearFontFamily] to reset [fontFamily] back to `null` (the
  /// `fontFamily` argument alone cannot express that because `null` is the
  /// valid "Default" value).
  StyleDemoConfig copyWith({
    bool? enabled,
    double? hue,
    double? saturation,
    Brightness? brightness,
    Object? fontFamily = _sentinel,
    bool clearFontFamily = false,
    double? textScale,
    double? cornerRadius,
    double? cardElevation,
    bool? useCupertinoIcons,
  }) {
    final String? resolvedFontFamily;
    if (clearFontFamily) {
      resolvedFontFamily = null;
    } else if (identical(fontFamily, _sentinel)) {
      resolvedFontFamily = this.fontFamily;
    } else {
      resolvedFontFamily = fontFamily as String?;
    }
    return StyleDemoConfig(
      enabled: enabled ?? this.enabled,
      hue: hue ?? this.hue,
      saturation: saturation ?? this.saturation,
      brightness: brightness ?? this.brightness,
      fontFamily: resolvedFontFamily,
      textScale: textScale ?? this.textScale,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      cardElevation: cardElevation ?? this.cardElevation,
      useCupertinoIcons: useCupertinoIcons ?? this.useCupertinoIcons,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StyleDemoConfig &&
      other.enabled == enabled &&
      other.hue == hue &&
      other.saturation == saturation &&
      other.brightness == brightness &&
      other.fontFamily == fontFamily &&
      other.textScale == textScale &&
      other.cornerRadius == cornerRadius &&
      other.cardElevation == cardElevation &&
      other.useCupertinoIcons == useCupertinoIcons;

  @override
  int get hashCode => Object.hash(
    enabled,
    hue,
    saturation,
    brightness,
    fontFamily,
    textScale,
    cornerRadius,
    cardElevation,
    useCupertinoIcons,
  );

  /// Builds a comprehensive Material 3 [ThemeData] from the current
  /// configuration: seed color, brightness, font family, text scale,
  /// corner rounding, and card elevation, with the same component themes
  /// (`appTheme.dart`'s `_buildThemeData`) so the demo previews what the
  /// exported code will look like on `main`.
  ThemeData toThemeData() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
    );

    final baseTextTheme = ThemeData(brightness: brightness).textTheme.apply(
      fontFamily: fontFamily,
      // NOTE: fontSizeFactor must stay 1.0 on this Flutter version — the
      // default text theme styles carry no explicit fontSize (sizes are
      // resolved by inheritance), and TextStyle.apply asserts when scaling
      // a null fontSize. The demo therefore scales the roles it restyles
      // explicitly below (using the canonical Material 3 base sizes).
      fontSizeFactor: 1.0,
    );
    final factor = textScale.clamp(0.8, 1.35);
    final textTheme = baseTextTheme.copyWith(
      headlineSmall: _styledRole(
        baseTextTheme.headlineSmall,
        baseSize: 24,
        factor: factor,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: colorScheme.onSurface,
      ),
      titleLarge: _styledRole(
        baseTextTheme.titleLarge,
        baseSize: 22,
        factor: factor,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: colorScheme.onSurface,
      ),
      titleMedium: _styledRole(
        baseTextTheme.titleMedium,
        baseSize: 16,
        factor: factor,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.15,
        color: colorScheme.onSurface,
      ),
      titleSmall: _styledRole(
        baseTextTheme.titleSmall,
        baseSize: 14,
        factor: factor,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: colorScheme.onSurface,
      ),
      labelLarge: _styledRole(
        baseTextTheme.labelLarge,
        baseSize: 14,
        factor: factor,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: colorScheme.primary,
      ),
      bodyMedium: _styledRole(
        baseTextTheme.bodyMedium,
        baseSize: 14,
        factor: factor,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.25,
        color: colorScheme.onSurface,
      ),
    );

    final radius = cornerRadius.clamp(0.0, 28.0);
    final buttonRadius = (cornerRadius - 2).clamp(0.0, 28.0);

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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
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
        elevation: cardElevation.clamp(0.0, 6.0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        modalBackgroundColor: colorScheme.surfaceContainerLow,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onInverseSurface,
        ),
        actionTextColor: colorScheme.inversePrimary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
        ),
        iconColor: colorScheme.onSurfaceVariant,
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodyMedium,
      ),
    );
  }

  /// Formats a double for the exported Dart snippet: whole numbers get one
  /// decimal (`14.0`), fractional values keep their natural precision.
  String _num(double value) =>
      value == value.roundToDouble()
          ? value.toStringAsFixed(1)
          : value.toString();

  /// Builds one demo-typography role from its Material 3 base size, scaled
  /// by the demo's text-scale factor, with the demo's weight, letter
  /// spacing, and color (see [toThemeData]'s note about why font sizes are
  /// set explicitly instead of via `TextTheme.apply`).
  TextStyle _styledRole(
    TextStyle? style, {
    required double baseSize,
    required double factor,
    required FontWeight fontWeight,
    required double letterSpacing,
    required Color color,
  }) => (style ?? const TextStyle()).copyWith(
    fontSize: baseSize * factor,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    color: color,
  );

  /// Renders the current configuration as a paste-ready `ThemeData(...)`
  /// Dart snippet reflecting the seed color hex, brightness, font family,
  /// text scale, corner radius, and card elevation — plus a note about the
  /// demo's icon style — so finalized values can be pasted straight into
  /// `lib/features/theming/models/app_theme.dart` on `main`.
  String toDartCode() {
    final hex =
        '0x${seedColor.toARGB32().toRadixString(16).toUpperCase().padLeft(8, '0')}';
    final radius = cornerRadius.clamp(0.0, 28.0);
    final buttonRadius = (cornerRadius - 2).clamp(0.0, 28.0);
    final fontFamilyPart =
        fontFamily == null ? '' : ",\n      fontFamily: '$fontFamily'";

    return '''
// Generated by the temporary style demo (feature/style-demo).
// Paste into lib/features/theming/models/app_theme.dart on `main`
// (adapt inside _buildThemeData / AppThemeDefinition entries).
// Icon style in the demo: ${useCupertinoIcons ? 'Cupertino icons (useCupertinoIcons = true)' : 'Material icons (useCupertinoIcons = false)'}.
ThemeData buildExportedTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: Color($hex),
    brightness: $brightness,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    textTheme: ThemeData(brightness: $brightness)
        .textTheme
        .apply(fontSizeFactor: ${_num(textScale.clamp(0.8, 1.35))}$fontFamilyPart),
    cardTheme: CardThemeData(
      elevation: ${_num(cardElevation.clamp(0.0, 6.0))},
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(${_num(radius)}),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(${_num(buttonRadius)}),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(${_num(buttonRadius)}),
        borderSide: BorderSide(color: colorScheme.primary, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(${_num(buttonRadius)}),
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(${_num(buttonRadius)}),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(${_num(buttonRadius)}),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(${_num(radius)}),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(${_num(radius)}),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(${_num(buttonRadius)}),
      ),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(${_num(buttonRadius)}),
      ),
    ),
  );
}''';
  }
}

/// Private sentinel distinguishing "fontFamily not provided" from an
/// explicit `null` in [StyleDemoConfig.copyWith].
const Object _sentinel = _Sentinel();

class _Sentinel {
  const _Sentinel();
}
