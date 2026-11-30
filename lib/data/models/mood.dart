import 'package:flutter/material.dart';

import '../../theme/morci_theme.dart';

/// Los cinco niveles de mood del spec (1..5) con su nombre en español.
class Mood {
  Mood._();

  static const int min = 1;
  static const int max = 5;

  static const List<String> labels = <String>[
    'Mal',
    'Bajo',
    'Normal',
    'Bien',
    'Genial',
  ];

  /// 1..5, en orden.
  static const List<int> levels = <int>[1, 2, 3, 4, 5];

  static String label(int level) => labels[(level - 1).clamp(0, labels.length - 1)];

  static Color color(int level) => MorciColors.moodColor(level);

  static bool isValid(int level) => level >= min && level <= max;
}
