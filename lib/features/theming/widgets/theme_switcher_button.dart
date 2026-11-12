import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../style_demo/style_demo_routes.dart';
import '../models/app_theme.dart';
import '../providers/theme_providers.dart';

/// Temporary corner switcher (TASK-0028 moves it into a Settings screen):
/// a subtle compact palette icon overlaid on the navigation bar's right
/// corner that opens a popup menu to pick the brightness mode (System /
/// Light / Dark) and the theme palette without disturbing the tab layout
/// (docs/specs/app-theming.md, ADR-0006).
class ThemeSwitcherButton extends ConsumerWidget {
  const ThemeSwitcherButton({
    super.key,
    this.onLongPress,
    this.useCupertinoIcon = false,
  });

  /// Optional long-press hook: on the `feature/style-demo` branch this
  /// opens the temporary style-design demo (TASK-0031).
  final VoidCallback? onLongPress;

  /// Demo hook: swaps the palette icon to its Cupertino equivalent while
  /// the style demo's icon toggle is active (TASK-0031).
  final bool useCupertinoIcon;

  /// Sentinel selection value for the debug-only style-demo menu entry
  /// (kept distinct from `ThemeMode` and theme-id `String` values).
  static const _styleDemoSelection = _StyleDemoSelection();

  /// Mode rows shown at the top of the menu, in display order.
  static const _modeEntries = <(ThemeMode, String)>[
    (ThemeMode.system, 'System'),
    (ThemeMode.light, 'Light'),
    (ThemeMode.dark, 'Dark'),
  ];

  /// Opens the switcher popup menu anchored to this button and applies the
  /// picked option through [themeControllerProvider] (which persists it).
  Future<void> _openMenu(BuildContext context, WidgetRef ref) async {
    final preference = ref.read(themeControllerProvider);
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final button = context.findRenderObject()! as RenderBox;
    final position = RelativeRect.fromRect(
      Rect.fromPoints(
        button.localToGlobal(Offset.zero, ancestor: overlay),
        button.localToGlobal(
          button.size.bottomRight(Offset.zero),
          ancestor: overlay,
        ),
      ),
      Offset.zero & overlay.size,
    );

    // Menu values are `ThemeMode` (mode rows) or `String` (theme ids).
    final selection = await showMenu<Object>(
      context: context,
      position: position,
      constraints: const BoxConstraints(minWidth: 200),
      items: [
        for (final (mode, label) in _modeEntries)
          PopupMenuItem<Object>(
            key: Key('themeMode_${mode.name}'),
            value: mode,
            child: _MenuRow(
              label: label,
              checked: mode == preference.themeMode,
            ),
          ),
        const PopupMenuDivider(),
        for (final theme in appThemes)
          PopupMenuItem<Object>(
            key: Key('themePalette_${theme.id}'),
            value: theme.id,
            child: _MenuRow(
              label: theme.name,
              checked: theme.id == preference.themeId,
            ),
          ),
        if (kDebugMode && onLongPress != null) ...[
          const PopupMenuDivider(),
          const PopupMenuItem<Object>(
            key: Key('themePalette_styleDemo'),
            value: _styleDemoSelection,
            child: _MenuRow(label: 'Style Demo (temp)', checked: false),
          ),
        ],
      ],
    );
    if (selection == null || !context.mounted) return;
    final controller = ref.read(themeControllerProvider.notifier);
    switch (selection) {
      case final ThemeMode mode:
        await controller.setThemeMode(mode);
      case final String themeId:
        await controller.setThemeId(themeId);
      case _styleDemoSelection:
        await context.push(styleDemoRoute);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Long-press is wired through IconButton.onLongPress rather than an
    // outer GestureDetector: the button's own tooltip registers a competing
    // long-press recognizer that would otherwise win the gesture arena and
    // starve an outer wrapper (found on the style-demo branch).
    return IconButton(
      key: const Key('themeSwitcherButton'),
      onPressed: () => _openMenu(context, ref),
      onLongPress: onLongPress,
      icon: useCupertinoIcon
          ? const Icon(CupertinoIcons.paintbrush, size: 18)
          : const Icon(Icons.palette_outlined, size: 18),
      tooltip: 'Theme',
      visualDensity: VisualDensity.compact,
      color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(
        alpha: 0.72,
      ),
    );
  }
}

/// One labeled menu row with a check mark when it is the active option.
class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.label, required this.checked});

  final String label;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        SizedBox.square(
          dimension: 20,
          child:
              checked
                  ? Icon(Icons.check, size: 20, color: colorScheme.primary)
                  : null,
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: checked
              ? Theme.of(context).textTheme.titleSmall
              : Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

/// Marker selection value for the debug-only style-demo menu entry
/// (`feature/style-demo`, TASK-0031), kept as a distinct type so it never
/// collides with the `ThemeMode` and theme-id `String` menu values.
class _StyleDemoSelection {
  const _StyleDemoSelection();
}
