import 'package:anaboliq/app.dart';
import 'package:anaboliq/data/providers.dart';
import 'package:anaboliq/features/style_demo/models/style_demo_config.dart';
import 'package:anaboliq/features/style_demo/providers/style_demo_providers.dart';
import 'package:anaboliq/features/theming/data/theme_preferences_repository.dart';
import 'package:anaboliq/features/theming/models/app_theme.dart';
import 'package:anaboliq/features/theming/providers/theme_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Mounts `AnaboliqApp` on an in-memory database with an
/// [InMemoryThemePreferencesRepository] (same wiring as the Part 1
/// `theme_switcher_test`), returning a teardown closure that unmounts the
/// tree and drains drift's timers.
Future<Future<void> Function()> mountApp(WidgetTester tester) async {
  final db = createTestDatabase();
  addTearDown(db.close);
  final repo = InMemoryThemePreferencesRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        themePreferencesRepositoryProvider.overrideWithValue(repo),
      ],
      child: const AnaboliqApp(),
    ),
  );
  await tester.pumpAndSettle();
  return () => unmountTreeAndDrainTimers(tester);
}

MaterialApp _materialApp(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp));

/// Opens the style demo via the corner switcher's long-press hook.
Future<void> _openStyleDemo(WidgetTester tester) async {
  await tester.longPress(find.byKey(const Key('themeSwitcherButton')));
  await tester.pumpAndSettle();
}

/// Taps [key]'s slider at [fraction] of its track width ([tester.getRect]
/// already returns global coordinates).
Future<void> _tapSlider(WidgetTester tester, Key key, double fraction) async {
  final rect = tester.getRect(find.byKey(key));
  await tester.tapAt(
    Offset(rect.left + rect.width * fraction, rect.center.dy),
  );
}

void main() {
  group('StyleDemoConfig.toThemeData()', () {
    test('derives the seed color from hue, saturation, and brightness', () {
      const light = StyleDemoConfig();
      expect(light.seedColor, HSLColor.fromAHSL(1.0, 174, 0.72, 0.42).toColor());
      const dark = StyleDemoConfig(brightness: Brightness.dark);
      expect(dark.seedColor, HSLColor.fromAHSL(1.0, 174, 0.72, 0.45).toColor());
    });

    test('reflects the selected brightness', () {
      const config = StyleDemoConfig(brightness: Brightness.dark);
      final theme = config.toThemeData();
      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.brightness, Brightness.dark);
      expect(
        theme.colorScheme.primary,
        ColorScheme.fromSeed(
          seedColor: config.seedColor,
          brightness: Brightness.dark,
        ).primary,
      );
    });

    test('different hues produce different primary colors', () {
      final teal = const StyleDemoConfig(hue: 174).toThemeData();
      final ember = const StyleDemoConfig(hue: 25).toThemeData();
      expect(teal.colorScheme.primary, isNot(ember.colorScheme.primary));
    });

    test('applies corner radius to the card theme', () {
      final theme = const StyleDemoConfig(cornerRadius: 20).toThemeData();
      final shape = theme.cardTheme.shape! as RoundedRectangleBorder;
      expect((shape.borderRadius as BorderRadius).bottomLeft.x, 20.0);
      // Buttons use a slightly tighter radius (cornerRadius - 2).
      final buttonShape =
          theme.filledButtonTheme.style!.shape!.resolve(const <WidgetState>{})!
              as RoundedRectangleBorder;
      expect(
        (buttonShape.borderRadius as BorderRadius).bottomLeft.x,
        18.0,
      );
    });

    test('applies card elevation', () {
      final theme = const StyleDemoConfig(cardElevation: 3).toThemeData();
      expect(theme.cardTheme.elevation, 3.0);
    });

    test('applies the text scale to typography roles', () {
      final theme = const StyleDemoConfig(textScale: 1.2).toThemeData();
      // Material's default bodyMedium is 14px.
      expect(theme.textTheme.bodyMedium!.fontSize, closeTo(14 * 1.2, 0.01));
    });

    test('applies the font family and can clear it back to Default', () {
      var config = const StyleDemoConfig().copyWith(fontFamily: 'serif');
      expect(config.toThemeData().textTheme.bodyMedium!.fontFamily, 'serif');
      config = config.copyWith(clearFontFamily: true);
      expect(config.fontFamily, isNull);
    });

    test('supports equality and hashCode', () {
      expect(const StyleDemoConfig(), const StyleDemoConfig());
      expect(
        const StyleDemoConfig(hue: 25).hashCode,
        const StyleDemoConfig(hue: 25).hashCode,
      );
      expect(
        const StyleDemoConfig(),
        isNot(const StyleDemoConfig(hue: 25)),
      );
    });
  });

  group('StyleDemoConfig.toDartCode()', () {
    test('contains the snippet skeleton and current values', () {
      const config = StyleDemoConfig(
        brightness: Brightness.dark,
        fontFamily: 'serif',
        textScale: 1.05,
        cornerRadius: 20,
        cardElevation: 2,
        useCupertinoIcons: true,
      );
      final code = config.toDartCode();
      expect(code, contains('ThemeData('));
      expect(code, contains('useMaterial3: true'));
      expect(code, contains('Brightness.dark'));
      expect(code, contains('BorderRadius.circular(20.0)'));
      expect(code, contains("fontFamily: 'serif'"));
      expect(code, contains('fontSizeFactor: 1.05'));
      expect(code, contains('elevation: 2.0'));
      expect(code, contains('useCupertinoIcons = true'));
    });

    test('includes the current seed color hex', () {
      const config = StyleDemoConfig(hue: 200, saturation: 0.6);
      final expected =
          '0x${config.seedColor.toARGB32().toRadixString(16).toUpperCase().padLeft(8, '0')}';
      expect(config.toDartCode(), contains('Color($expected)'));
    });
  });

  group('StyleDemoController', () {
    test('starts disabled with defaults', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(styleDemoControllerProvider), const StyleDemoConfig());
    });

    test('setters tune values and flip enabled on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(styleDemoControllerProvider.notifier);

      controller.setHue(25);
      expect(
        container.read(styleDemoControllerProvider),
        const StyleDemoConfig(enabled: true, hue: 25),
      );

      controller.reset();
      expect(container.read(styleDemoControllerProvider), const StyleDemoConfig());

      controller.setSaturation(0.5);
      expect(container.read(styleDemoControllerProvider).saturation, 0.5);
      controller.setBrightness(Brightness.dark);
      expect(
        container.read(styleDemoControllerProvider).brightness,
        Brightness.dark,
      );
      controller.setFontFamily('serif');
      expect(container.read(styleDemoControllerProvider).fontFamily, 'serif');
      controller.setTextScale(1.2);
      expect(container.read(styleDemoControllerProvider).textScale, 1.2);
      controller.setCornerRadius(22);
      expect(container.read(styleDemoControllerProvider).cornerRadius, 22);
      controller.setCardElevation(4);
      expect(container.read(styleDemoControllerProvider).cardElevation, 4);
      controller.setUseCupertinoIcons(true);
      final state = container.read(styleDemoControllerProvider);
      expect(state.enabled, isTrue);
      expect(state.useCupertinoIcons, isTrue);

      controller.reset();
      expect(container.read(styleDemoControllerProvider), const StyleDemoConfig());
    });

    test('setEnabled does not implicitly tune values and reset restores them',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(styleDemoControllerProvider.notifier);

      controller.setCornerRadius(24);
      controller.setEnabled(false);
      final state = container.read(styleDemoControllerProvider);
      expect(state.enabled, isFalse);
      expect(state.cornerRadius, 24);

      controller.reset();
      expect(
        container.read(styleDemoControllerProvider),
        const StyleDemoConfig(),
      );
    });
  });

  group('StyleDemoScreen (mounted through AnaboliqApp)', () {
    testWidgets(
      'long-pressing the corner switcher opens the demo screen with the '
      'enable switch',
      (tester) async {
        final done = await mountApp(tester);
        await _openStyleDemo(tester);

        expect(find.text('Style Demo (Temporary)'), findsOneWidget);
        expect(find.byKey(const Key('styleDemoEnableSwitch')), findsOneWidget);
        expect(find.byKey(const Key('styleDemoHueSlider')), findsOneWidget);
        // Disabled by default: the app still uses its normal themes.
        expect(_materialApp(tester).themeMode, ThemeMode.system);
        expect(
          _materialApp(tester).theme,
          same(resolveAppTheme(defaultThemeId).light),
        );

        await done();
      },
    );

    testWidgets(
      'toggling Dark and adjusting hue / corner radius updates the live '
      'MaterialApp theme and themeMode',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 4000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final done = await mountApp(tester);
        await _openStyleDemo(tester);

        // Hue slider at mid-track -> ~180deg: the demo activates and the
        // light theme's primary follows the tuned hue.
        await _tapSlider(tester, const Key('styleDemoHueSlider'), 0.5);
        await tester.pumpAndSettle();
        var theme = _materialApp(tester).theme!;
        expect(
          theme,
          isNot(same(resolveAppTheme(defaultThemeId).light)),
        );
        expect(
          HSLColor.fromColor(theme.colorScheme.primary).hue,
          closeTo(180, 20),
        );

        // Corner radius at ~95% -> ~26.6: the card radius follows live.
        await _tapSlider(tester, const Key('styleDemoCornerRadiusSlider'), 0.95);
        await tester.pumpAndSettle();
        theme = _materialApp(tester).theme!;
        final shape = theme.cardTheme.shape! as RoundedRectangleBorder;
        expect(
          (shape.borderRadius as BorderRadius).bottomLeft.x,
          closeTo(28 * 0.95, 2.0),
        );

        // Dark toggle -> themeMode goes dark with a dark demo theme.
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('styleDemoBrightnessToggle')),
            matching: find.text('Dark'),
          ),
        );
        await tester.pumpAndSettle();
        expect(_materialApp(tester).themeMode, ThemeMode.dark);
        expect(
          _materialApp(tester).darkTheme!.colorScheme.brightness,
          Brightness.dark,
        );
        expect(
          _materialApp(tester).theme,
          same(_materialApp(tester).darkTheme),
        );

        await done();
      },
    );

    testWidgets(
      'Print ThemeData prints the snippet and shows snackbar feedback',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 4000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final logs = <String>[];
        final originalDebugPrint = debugPrint;
        debugPrint = (String? message, {int? wrapWidth}) {
          if (message != null) logs.add(message);
        };
        addTearDown(() => debugPrint = originalDebugPrint);
        TestDefaultBinaryMessengerBinding
            .instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null),
        );

        final done = await mountApp(tester);
        await _openStyleDemo(tester);

        // Everything is laid out on the tall test surface; the export
        // section (button + live SelectableText snippet) sits at the end.
        await tester.pumpAndSettle();
        expect(find.textContaining('ThemeData('), findsWidgets);

        await tester.tap(find.byKey(const Key('styleDemoPrintButton')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          logs.any(
            (line) => line.contains('ThemeData(') && line.contains('useMaterial3: true'),
          ),
          isTrue,
        );
        expect(find.textContaining('ThemeData printed'), findsOneWidget);

        // Let the snackbar auto-hide so its timer drains before teardown.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        await done();
      },
    );

    testWidgets(
      'Reset restores the demo defaults and the app\u2019s normal themes',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 4000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final done = await mountApp(tester);
        await _openStyleDemo(tester);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(Scaffold).first),
        );
        await _tapSlider(tester, const Key('styleDemoHueSlider'), 0.5);
        await tester.pumpAndSettle();
        expect(container.read(styleDemoControllerProvider).enabled, isTrue);

        await tester.tap(find.text('Reset'));
        await tester.pumpAndSettle();

        expect(
          container.read(styleDemoControllerProvider),
          const StyleDemoConfig(),
        );
        expect(_materialApp(tester).themeMode, ThemeMode.system);
        expect(
          _materialApp(tester).theme,
          same(resolveAppTheme(defaultThemeId).light),
        );

        await done();
      },
    );
  });
}
