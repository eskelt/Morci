import 'package:flutter/material.dart';

import 'morci_theme.dart';

/// Radios del spec: grandes para tarjetas y botones, medianos para rellenos
/// pequeños.
class MorciRadii {
  MorciRadii._();

  static const double large = MorciTheme.radius;
  static const double medium = MorciTheme.radius / 2;
}

/// Rellenos y tintas derivados del `ColorScheme`, para que las pantallas no
/// repitan los mismos valores.
class MorciPalette {
  MorciPalette._();

  static Color card(ColorScheme scheme) => scheme.surfaceContainer;
  static Color border(ColorScheme scheme) => scheme.outlineVariant;
  static Color ink(ColorScheme scheme) => scheme.onSurface;
  static Color muted(ColorScheme scheme) =>
      scheme.onSurface.withValues(alpha: 0.7);
}
