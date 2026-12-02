import 'package:morci/data/models/tracker.dart';
import 'package:morci/data/tracker_repository.dart';

/// Los ejemplos (ids 1..6: Sueño, Energía, Caca, Gimnasio, Caminar, Leer)
/// más un contador y una duración, que ya no están entre los ejemplos pero
/// la app los soporta: Agua (id 7, «vasos») y Siesta (id 8, horas).
Future<void> seedWithExtras(TrackerRepository trackers) async {
  await trackers.ensureSeeded();
  final salud = (await trackers.categories()).first.id;
  await trackers.save(
    Tracker(
      name: 'Agua',
      emoji: '💧',
      color: 0xFF9DBEE0,
      type: TrackerType.counter,
      categoryId: salud,
      unit: 'vasos',
    ),
  );
  await trackers.save(
    Tracker(
      name: 'Siesta',
      emoji: '🛌',
      color: 0xFFB8A1E3,
      type: TrackerType.duration,
      categoryId: salud,
      unit: 'h',
    ),
  );
}
