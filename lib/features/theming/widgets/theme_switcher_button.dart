import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_theme.dart';
import '../providers/theme_providers.dart';

/// Temporary corner switcher (TASK-0028 moves it into a Settings screen):
/// a subtle compact palette icon overlaid on the navigation bar's right
/// corner that opens a popup menu to pick the brightness mode (System /
/// Light / Dark) and the theme palette without disturbing the tab layout
/// (docs/specs/app-theming.md, ADR-0006).
class ThemeSwitcherButton extends ConsumerWidget {
  const ThemeSwitcherButton({super.key, this.onLongPress});

  /// Optional long-press hook for future extension (e.g. a quick-cycle
  /// gesture); currently unused by the shell.
  final VoidCallback? onLongPress;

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
      ],
    );
    if (selection == null || !context.mounted) return;
    final controller = ref.read(themeControllerProvider.notifier);
    switch (selection) {
      case final ThemeMode mode:
        await controller.setThemeMode(mode);
      case final String themeId:
        await controller.setThemeId(themeId);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final button = IconButton(
      key: const Key('themeSwitcherButton'),
      onPressed: () => _openMenu(context, ref),
      icon: const Icon(Icons.palette_outlined, size: 18),
      tooltip: 'Theme',
      visualDensity: VisualDensity.compact,
      color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(
        alpha: 0.72,
      ),
    );
    return onLongPress == null
        ? button
        : GestureDetector(onLongPress: onLongPress, child: button);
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
