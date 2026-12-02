import 'models/tracker.dart';
import 'tracker_colors.dart';

/// Categorías de ejemplo del primer arranque, en su orden.
const List<String> defaultCategoryNames = <String>['Salud', 'Ocio'];

/// Trackers de ejemplo del primer arranque; todos editables. Cada uno va con
/// el nombre de su categoría de [defaultCategoryNames].
List<(String, Tracker)> defaultTrackers() => <(String, Tracker)>[
  (
    'Salud',
    Tracker(
      name: 'Sueño',
      emoji: '😴',
      color: trackerColors[7],
      type: TrackerType.options,
      options: const [
        ['Bien', 'Regular', 'Mal'],
        ['Temprano', 'Tarde'],
      ],
    ),
  ),
  (
    'Salud',
    Tracker(
      name: 'Energía',
      emoji: '⚡',
      color: trackerColors[2],
      type: TrackerType.scale,
    ),
  ),
  (
    'Salud',
    Tracker(
      name: 'Caca',
      emoji: '💩',
      color: trackerColors[9],
      type: TrackerType.yesNo,
    ),
  ),
  (
    'Salud',
    Tracker(
      name: 'Gimnasio',
      emoji: '🏋️',
      color: trackerColors[0],
      type: TrackerType.yesNo,
    ),
  ),
  (
    'Salud',
    Tracker(
      name: 'Caminar',
      emoji: '🚶',
      color: trackerColors[4],
      type: TrackerType.yesNo,
    ),
  ),
  (
    'Ocio',
    Tracker(
      name: 'Leer',
      emoji: '📚',
      color: trackerColors[6],
      type: TrackerType.yesNo,
    ),
  ),
];
