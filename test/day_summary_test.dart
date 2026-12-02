import 'package:flutter_test/flutter_test.dart';

import 'package:morci/data/models/entry.dart';
import 'package:morci/data/models/tracker.dart';
import 'package:morci/features/calendar/day_summary.dart';

const caca = Tracker(id: 1, name: 'Caca', emoji: '💩', color: 1, type: TrackerType.yesNo);
const agua = Tracker(id: 2, name: 'Agua', emoji: '💧', color: 1, type: TrackerType.counter);
const energia = Tracker(id: 3, name: 'Energía', emoji: '⚡', color: 1, type: TrackerType.scale);
const siesta = Tracker(id: 4, name: 'Siesta', emoji: '🛌', color: 1, type: TrackerType.duration);
const sueno = Tracker(
  id: 5, name: 'Sueño', emoji: '😴', color: 1, type: TrackerType.options,
  options: [['Bien', 'Mal'], ['Temprano', 'Tarde']],
);
final byId = {for (final t in [caca, agua, energia, siesta, sueno]) t.id!: t};

MorciEntry e(int day, int hour, {int? mood, Map<int, double> logs = const {}}) =>
    MorciEntry(
      date: DateTime(2026, 11, day),
      loggedAt: DateTime(2026, 11, day, hour),
      mood: mood,
      logs: [for (final l in logs.entries) TrackerLog(trackerId: l.key, value: l.value)],
    );

void main() {
  test('el mood del día es la media de las entradas con mood, redondeada', () {
    final days = summarizeDays([
      e(3, 9, mood: 2),
      e(3, 14, mood: 5),
      e(3, 20, logs: {1: 1}), // sin mood: no cuenta en la media
      e(4, 9, logs: {1: 1}),
    ], byId);
    expect(days[DateTime(2026, 11, 3)]!.averageMood, 3.5);
    expect(days[DateTime(2026, 11, 3)]!.moodLevel, 4);
    expect(days[DateTime(2026, 11, 4)]!.moodLevel, isNull,
        reason: 'día sin mood: neutro');
  });

  test('los valores del día se juntan según el tipo', () {
    final day = summarizeDays([
      e(5, 9, logs: {2: 2, 3: 2, 4: 0.5, 5: 1}),
      e(5, 15, logs: {2: 3, 3: 4, 4: 1, 5: 2}),
    ], byId)[DateTime(2026, 11, 5)]!;
    expect(day.values[2], 5, reason: 'contador: suma');
    expect(day.values[4], 1.5, reason: 'duración: suma');
    expect(day.values[3], 4, reason: 'escala: el mayor');
    expect(day.values[5], 2, reason: 'opciones: la última');
  });

  test('cuándo cuenta un tracker para los filtros', () {
    expect(trackerApplies(caca, 1), isTrue);
    expect(trackerApplies(caca, 0), isFalse, reason: 'un «no» antiguo no cuenta');
    expect(trackerApplies(caca, null), isFalse);
    expect(trackerApplies(agua, 0), isFalse, reason: 'contador a 0 no cuenta');
    expect(trackerApplies(agua, 2), isTrue);
    expect(trackerApplies(energia, 1), isTrue);
    expect(trackerApplies(siesta, 0), isTrue, reason: 'cualquier valor');
    expect(trackerApplies(sueno, const OptionChoice(0, 2).encode()), isTrue);
  });

  test('un día cuenta si cumple CUALQUIERA de los filtros', () {
    final day = summarizeDays([e(6, 9, logs: {1: 1})], byId)[DateTime(2026, 11, 6)];
    expect(matchingTrackers(day, [caca, agua]), [caca]);
    expect(matchingTrackers(day, [agua]), isEmpty);
    expect(matchingTrackers(null, [caca]), isEmpty);
  });

  test('intensidad del año: más valor, más color', () {
    expect(trackerIntensity(caca, 1, 0), 1);
    expect(trackerIntensity(energia, 5, 0), 1);
    expect(trackerIntensity(energia, 1, 0), lessThan(trackerIntensity(energia, 3, 0)));
    expect(trackerIntensity(agua, 8, 8), 1);
    expect(trackerIntensity(agua, 2, 8), lessThan(1));
    expect(trackerIntensity(agua, 0, 8), 0);
  });

  test('el mes en rejilla empieza en lunes', () {
    // 1 de diciembre de 2026 es martes: un hueco antes.
    final grid = monthGrid(2026, 12);
    expect(grid.first, isNull);
    expect(grid[1], DateTime(2026, 12, 1));
    expect(grid.length % 7, 0);
    expect(grid.whereType<DateTime>().length, 31);
    // Febrero de 2027 empieza en lunes: sin hueco.
    expect(monthGrid(2027, 2).first, DateTime(2027, 2, 1));
  });
}
