import '../../data/models/entry.dart';
import '../../data/models/tracker.dart';

/// Lo de un día, juntando sus entradas.
class DaySummary {
  const DaySummary({this.averageMood, this.values = const <int, double>{}});

  /// Media de los moods de las entradas que tienen mood; `null` si ninguna.
  final double? averageMood;

  /// Valor del día por tracker: contador y duración se suman; sí/no y escala
  /// se quedan con el mayor; opciones, con la última elegida.
  final Map<int, double> values;

  /// Cara (1..5) del mood medio, redondeado.
  int? get moodLevel => averageMood?.round().clamp(1, 5);
}

/// Junta [entries] por día (`MorciEntry.date`).
Map<DateTime, DaySummary> summarizeDays(
  List<MorciEntry> entries,
  Map<int, Tracker> trackers,
) {
  final byDay = <DateTime, List<MorciEntry>>{};
  for (final e in entries) {
    byDay.putIfAbsent(startOfDay(e.date), () => []).add(e);
  }
  return {
    for (final MapEntry(key: day, value: list) in byDay.entries)
      day: _summarize(list, trackers),
  };
}

DaySummary _summarize(List<MorciEntry> entries, Map<int, Tracker> trackers) {
  final moods = [for (final e in entries) if (e.mood != null) e.mood!];
  final values = <int, double>{};
  for (final e in entries) {
    for (final log in e.logs) {
      final type = trackers[log.trackerId]?.type;
      final prev = values[log.trackerId];
      values[log.trackerId] = switch (type) {
        _ when prev == null => log.value,
        TrackerType.counter || TrackerType.duration => prev + log.value,
        TrackerType.options => log.value,
        _ => prev > log.value ? prev : log.value,
      };
    }
  }
  return DaySummary(
    averageMood:
        moods.isEmpty ? null : moods.reduce((a, b) => a + b) / moods.length,
    values: values,
  );
}

/// Si el tracker «cuenta» ese día (spec): sí/no hecho, contador > 0, y
/// escala, duración u opciones con cualquier valor.
bool trackerApplies(Tracker tracker, double? value) {
  if (value == null) return false;
  return switch (tracker.type) {
    TrackerType.yesNo => value >= 0.5,
    TrackerType.counter => value > 0,
    TrackerType.options => !OptionChoice.decode(value).isEmpty,
    TrackerType.scale || TrackerType.duration => true,
  };
}

/// Intensidad 0..1 del color en el año en píxeles: más valor, más color.
/// Sí/no y opciones, pleno; contador y duración respecto al mayor del año.
double trackerIntensity(Tracker tracker, double value, double maxOfYear) {
  if (!trackerApplies(tracker, value)) return 0;
  return switch (tracker.type) {
    TrackerType.scale => 0.35 + 0.65 * (value - 1) / 4,
    TrackerType.counter || TrackerType.duration =>
      maxOfYear <= 0 ? 1 : 0.35 + 0.65 * (value / maxOfYear).clamp(0, 1),
    _ => 1,
  };
}

/// Trackers de [filters] que cuentan ese día, en el orden de [filters].
List<Tracker> matchingTrackers(DaySummary? day, List<Tracker> filters) => [
      for (final t in filters)
        if (trackerApplies(t, day?.values[t.id])) t,
    ];

/// Días del mes en rejilla de semanas que empiezan en lunes: `null` son
/// huecos antes del día 1 y tras el último.
List<DateTime?> monthGrid(int year, int month) {
  final first = DateTime(year, month);
  final days = DateTime(year, month + 1, 0).day;
  final lead = first.weekday - 1;
  final cells = <DateTime?>[
    for (var i = 0; i < lead; i++) null,
    for (var d = 1; d <= days; d++) DateTime(year, month, d),
  ];
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  return cells;
}
