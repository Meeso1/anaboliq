import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/style_demo_config.dart';

part 'style_demo_providers.g.dart';

/// Branch-only (TASK-0031, `feature/style-demo`) runtime style controller:
/// holds the [StyleDemoConfig] that `AnaboliqApp` applies as a live theme
/// override whenever `enabled` is `true`. Not persisted — a demo state for
/// `flutter run` sessions only.
///
/// Every tuning setter flips `enabled` on, so touching any control in the
/// demo immediately activates the override app-wide; only the explicit
/// enable/disable switch (and [reset]) control `enabled` directly.
@Riverpod(keepAlive: true)
class StyleDemoController extends _$StyleDemoController {
  @override
  StyleDemoConfig build() => const StyleDemoConfig();

  /// Toggles the live theme override without touching any tuned value.
  void setEnabled(bool enabled) => state = state.copyWith(enabled: enabled);

  void setHue(double hue) => state = state.copyWith(enabled: true, hue: hue);

  void setSaturation(double saturation) =>
      state = state.copyWith(enabled: true, saturation: saturation);

  void setBrightness(Brightness brightness) =>
      state = state.copyWith(enabled: true, brightness: brightness);

  void setFontFamily(String? fontFamily) =>
      state = state.copyWith(enabled: true, fontFamily: fontFamily);

  void setTextScale(double textScale) =>
      state = state.copyWith(enabled: true, textScale: textScale);

  void setCornerRadius(double cornerRadius) =>
      state = state.copyWith(enabled: true, cornerRadius: cornerRadius);

  void setCardElevation(double cardElevation) =>
      state = state.copyWith(enabled: true, cardElevation: cardElevation);

  void setUseCupertinoIcons(bool value) =>
      state = state.copyWith(enabled: true, useCupertinoIcons: value);

  /// Restores the demo defaults (and thereby the app's normal themes).
  void reset() => state = const StyleDemoConfig();
}
