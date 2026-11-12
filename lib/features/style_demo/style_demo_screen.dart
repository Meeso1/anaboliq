import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/style_demo_config.dart';
import 'providers/style_demo_providers.dart';

/// Temporary, branch-only live style-design panel (TASK-0031,
/// `feature/style-demo`): tweaks seed color, brightness, typography, corner
/// rounding, card elevation, and icon style live across the app, and
/// exports the resulting `ThemeData(...)` as paste-ready Dart code.
///
/// Never merged to `main`; do not build feature work on top of this.
class StyleDemoScreen extends ConsumerWidget {
  const StyleDemoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(styleDemoControllerProvider);
    final controller = ref.read(styleDemoControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Style Demo (Temporary)'),
        actions: [
          TextButton(
            onPressed: controller.reset,
            child: const Text('Reset'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // Branch-only warning + master switch for the live override.
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    'TEMPORARY BRANCH-ONLY DEMO — changes apply live across '
                    'the app',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                SwitchListTile(
                  key: const Key('styleDemoEnableSwitch'),
                  value: config.enabled,
                  onChanged: controller.setEnabled,
                  title: const Text('Enable live style override'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Live preview: reflects every tuned parameter immediately.
          _LivePreviewCard(config: config),
          const SizedBox(height: 8),

          // Seed color: hue slider + swatch + quick presets.
          _SectionCard(
            title: 'Seed color',
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: config.seedColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Slider(
                      key: const Key('styleDemoHueSlider'),
                      min: 0.0,
                      max: 360.0,
                      value: config.hue.clamp(0.0, 360.0),
                      onChanged: controller.setHue,
                    ),
                  ),
                  Text(
                    '${config.hue.toStringAsFixed(0)}°',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final (hue, label) in const [
                    (174.0, 'Teal'),
                    (25.0, 'Ember'),
                    (225.0, 'Cobalt'),
                    (280.0, 'Violet'),
                    (340.0, 'Rose'),
                  ])
                    ActionChip(
                      label: Text(label),
                      onPressed: () => controller.setHue(hue),
                    ),
                ],
              ),
              _SliderRow(
                label: 'Saturation',
                valueText: config.saturation.toStringAsFixed(2),
                sliderKey: const Key('styleDemoSaturationSlider'),
                min: 0.2,
                max: 1.0,
                value: config.saturation,
                onChanged: controller.setSaturation,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Brightness & typography.
          _SectionCard(
            title: 'Brightness & typography',
            children: [
              SegmentedButton<Brightness>(
                key: const Key('styleDemoBrightnessToggle'),
                segments: const [
                  ButtonSegment(
                    value: Brightness.light,
                    label: Text('Light'),
                  ),
                  ButtonSegment(value: Brightness.dark, label: Text('Dark')),
                ],
                selected: {config.brightness},
                onSelectionChanged: (selection) =>
                    controller.setBrightness(selection.first),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final (value, label) in const [
                    (null, 'Default'),
                    ('sans-serif', 'Sans-Serif'),
                    ('sans-serif-condensed', 'Condensed'),
                    ('serif', 'Serif'),
                    ('monospace', 'Monospace'),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: config.fontFamily == value,
                      onSelected: (_) => controller.setFontFamily(value),
                    ),
                ],
              ),
              _SliderRow(
                label: 'Text scale',
                valueText: '×${config.textScale.toStringAsFixed(2)}',
                sliderKey: const Key('styleDemoTextScaleSlider'),
                min: 0.8,
                max: 1.35,
                value: config.textScale,
                onChanged: controller.setTextScale,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Shape & surfaces.
          _SectionCard(
            title: 'Shape & surfaces',
            children: [
              _SliderRow(
                label: 'Corner radius',
                valueText: config.cornerRadius.toStringAsFixed(1),
                sliderKey: const Key('styleDemoCornerRadiusSlider'),
                min: 0.0,
                max: 28.0,
                value: config.cornerRadius,
                onChanged: controller.setCornerRadius,
              ),
              _SliderRow(
                label: 'Card elevation',
                valueText: config.cardElevation.toStringAsFixed(1),
                sliderKey: const Key('styleDemoElevationSlider'),
                min: 0.0,
                max: 6.0,
                value: config.cardElevation,
                onChanged: controller.setCardElevation,
              ),
              SwitchListTile(
                key: const Key('styleDemoCupertinoIconsSwitch'),
                value: config.useCupertinoIcons,
                onChanged: controller.setUseCupertinoIcons,
                title: const Text('Use CupertinoIcons where feasible'),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Export: print + copy the current configuration as Dart code.
          _SectionCard(
            title: 'Export ThemeData',
            children: [
              FilledButton.icon(
                key: const Key('styleDemoPrintButton'),
                onPressed: () => _exportThemeData(context, config),
                icon: const Icon(Icons.print),
                label: const Text('Print ThemeData'),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  config.toDartCode(),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Prints the snippet to the debug console, copies it to the clipboard,
  /// and confirms with a snackbar.
  void _exportThemeData(BuildContext context, StyleDemoConfig config) {
    final code = config.toDartCode();
    debugPrint(code);
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('ThemeData printed to console & copied to clipboard'),
        ),
      );
  }
}

/// Section wrapper: titled card with a vertical list of controls.
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// A labeled slider row with the current value at the end.
class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueText,
    required this.sliderKey,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final Key sliderKey;
  final double min;
  final double max;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        Expanded(
          child: Slider(
            key: sliderKey,
            min: min,
            max: max,
            value: value.clamp(min, max),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 48,
          child: Text(
            valueText,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
      ],
    );
  }
}

/// Live showcase of the components the tuned theme restyles: cards, list
/// tiles, buttons, chip, text field, and typography roles.
class _LivePreviewCard extends StatelessWidget {
  const _LivePreviewCard({required this.config});

  final StyleDemoConfig config;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Live preview', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                config.useCupertinoIcons
                    ? CupertinoIcons.flame
                    : Icons.fitness_center,
              ),
              title: const Text('Push day — Bench press'),
              subtitle: const Text('4 × 8 @ 60 kg'),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: () {},
                  child: const Text('Filled'),
                ),
                OutlinedButton(
                  onPressed: () {},
                  child: const Text('Outlined'),
                ),
                TextButton(onPressed: () {}, child: const Text('Text')),
                const Chip(label: Text('Chip')),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Exercise name',
                hintText: 'e.g. Squat',
              ),
            ),
            const SizedBox(height: 12),
            Text('Title Large', style: Theme.of(context).textTheme.titleLarge),
            Text('Body Medium', style: Theme.of(context).textTheme.bodyMedium),
            Text('Label Large', style: Theme.of(context).textTheme.labelLarge),
          ],
        ),
      ),
    );
  }
}
