import 'models/tracker.dart';

/// Trackers con ejemplos razonables en el primer arranque; todos editables.
List<Tracker> defaultTrackers() => <Tracker>[
      const Tracker(
        name: 'Caca',
        emoji: '💩',
        color: 0xFFA5715A,
        type: TrackerType.yesNo,
        group: 'Salud',
      ),
      const Tracker(
        name: 'Agua',
        emoji: '💧',
        color: 0xFF7B83B5,
        type: TrackerType.counter,
        group: 'Salud',
        unit: 'vasos',
      ),
      const Tracker(
        name: 'Sueño',
        emoji: '😴',
        color: 0xFFA79AC7,
        type: TrackerType.duration,
        group: 'Salud',
        unit: 'h',
      ),
      const Tracker(
        name: 'Energía',
        emoji: '⚡',
        color: 0xFFA8C3A0,
        type: TrackerType.scale,
        group: 'Salud',
      ),
      const Tracker(
        name: 'Caminar',
        emoji: '🚶',
        color: 0xFF8FA68A,
        type: TrackerType.duration,
        group: 'Ocio',
        unit: 'h',
      ),
      const Tracker(
        name: 'Leer',
        emoji: '📚',
        color: 0xFFF2A98F,
        type: TrackerType.duration,
        group: 'Ocio',
        unit: 'h',
      ),
      const Tracker(
        name: 'Domino',
        emoji: '🎲',
        color: 0xFFA79AC7,
        type: TrackerType.counter,
        group: 'Ocio',
        unit: 'partidas',
      ),
      const Tracker(
        name: 'Ordenar',
        emoji: '🧺',
        color: 0xFF8FA68A,
        type: TrackerType.yesNo,
        group: 'Casa',
      ),
    ];
