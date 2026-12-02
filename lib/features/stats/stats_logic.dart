import '../../data/models/entry.dart' show startOfDay;
import '../../data/models/tracker.dart';
import '../calendar/day_summary.dart';

/// Periodo del selector de Stats.
enum StatsPeriod { week, month, year }

/// Días que abarca cada periodo, contando hoy.
int periodDays(StatsPeriod period) => switch (period) {
  StatsPeriod.week => 7,
  StatsPeriod.month => 30,
  StatsPeriod.year => 365,
};

/// «los últimos 30 días», para frases.
String periodPhrase(StatsPeriod period) => switch (period) {
  StatsPeriod.week => 'los últimos 7 días',
  StatsPeriod.month => 'los últimos 30 días',
  StatsPeriod.year => 'el último año',
};

/// Primer día del periodo que acaba [today].
DateTime periodStart(StatsPeriod period, DateTime today) =>
    _addDays(startOfDay(today), 1 - periodDays(period));

/// Lunes de la semana de [day].
DateTime startOfWeek(DateTime day) =>
    _addDays(startOfDay(day), 1 - day.weekday);

// Por calendario y no por horas, para que el cambio de hora no descuadre.
DateTime _addDays(DateTime day, int n) =>
    DateTime(day.year, day.month, day.day + n);

bool _inRange(DateTime day, DateTime from, DateTime to) =>
    !day.isBefore(from) && !day.isAfter(to);

/// Un punto de la tendencia: el mood medio desde [start]; `null` es hueco.
class TrendPoint {
  const TrendPoint(this.start, this.mood);

  final DateTime start;
  final double? mood;
}

/// Tendencia del mood: un punto por día en Semana y Mes; en Año, uno por
/// semana (media de sus días), para que la línea no quede apelmazada.
/// Los días sin mood son huecos, no ceros.
List<TrendPoint> moodTrend(
  Map<DateTime, DaySummary> days,
  StatsPeriod period,
  DateTime today,
) {
  final end = startOfDay(today);
  if (period != StatsPeriod.year) {
    final from = periodStart(period, end);
    return [
      for (var i = 0; i < periodDays(period); i++)
        TrendPoint(_addDays(from, i), days[_addDays(from, i)]?.averageMood),
    ];
  }
  final firstWeek = _addDays(startOfWeek(end), -7 * 51);
  return [
    for (var w = 0; w < 52; w++)
      () {
        final start = _addDays(firstWeek, 7 * w);
        final moods = [
          for (var d = 0; d < 7; d++)
            if (days[_addDays(start, d)]?.averageMood case final m?) m,
        ];
        return TrendPoint(
          start,
          moods.isEmpty ? null : moods.reduce((a, b) => a + b) / moods.length,
        );
      }(),
  ];
}

/// Media de los moods de los días de [from] a [to]; `null` si ninguno.
double? averageMood(
  Map<DateTime, DaySummary> days,
  DateTime from,
  DateTime to,
) {
  final moods = [
    for (final MapEntry(key: day, value: s) in days.entries)
      if (_inRange(day, from, to) && s.averageMood != null) s.averageMood!,
  ];
  return moods.isEmpty ? null : moods.reduce((a, b) => a + b) / moods.length;
}

/// Días de [from] a [to] en que [tracker] cuenta (regla del calendario).
int daysApplied(
  Tracker tracker,
  Map<DateTime, DaySummary> days,
  DateTime from,
  DateTime to,
) =>
    days.entries
        .where(
          (e) =>
              _inRange(e.key, from, to) &&
              trackerApplies(tracker, e.value.values[tracker.id]),
        )
        .length;

/// Días que cuenta por día de la semana, de lunes (0) a domingo (6).
List<int> weekdayCounts(
  Tracker tracker,
  Map<DateTime, DaySummary> days,
  DateTime from,
  DateTime to,
) {
  final counts = List<int>.filled(7, 0);
  for (final MapEntry(key: day, value: s) in days.entries) {
    if (_inRange(day, from, to) &&
        trackerApplies(tracker, s.values[tracker.id])) {
      counts[day.weekday - 1]++;
    }
  }
  return counts;
}

/// Racha actual y mejor racha.
class Streak {
  const Streak(this.current, this.best);

  final int current;
  final int best;
}

/// Racha en días seguidos en que [tracker] cuenta. Si hoy aún no cuenta, la
/// racha actual sigue viva desde ayer: el día no ha acabado.
Streak dayStreak(
  Tracker tracker,
  Map<DateTime, DaySummary> days,
  DateTime today,
) {
  bool applies(DateTime d) =>
      trackerApplies(tracker, days[d]?.values[tracker.id]);
  final end = startOfDay(today);

  var current = 0;
  var cursor = applies(end) ? end : _addDays(end, -1);
  while (applies(cursor)) {
    current++;
    cursor = _addDays(cursor, -1);
  }

  final hits = [
    for (final d in days.keys)
      if (!d.isAfter(end) && applies(d)) d,
  ]..sort();
  var best = 0;
  var run = 0;
  DateTime? prev;
  for (final d in hits) {
    run = prev != null && _addDays(prev, 1) == d ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }
  return Streak(current, best);
}

/// Inicio del periodo de la meta que contiene [day].
DateTime goalPeriodStart(GoalPeriod period, DateTime day) =>
    period == GoalPeriod.week
        ? startOfWeek(day)
        : DateTime(day.year, day.month);

DateTime _nextPeriod(GoalPeriod period, DateTime start) =>
    period == GoalPeriod.week
        ? _addDays(start, 7)
        : DateTime(start.year, start.month + 1);

DateTime _previousPeriod(GoalPeriod period, DateTime start) =>
    period == GoalPeriod.week
        ? _addDays(start, -7)
        : DateTime(start.year, start.month - 1);

/// Días que cuenta [tracker] en el periodo de su meta que contiene [today].
int goalDone(
  Tracker tracker,
  GoalPeriod period,
  Map<DateTime, DaySummary> days,
  DateTime today,
) {
  final from = goalPeriodStart(period, today);
  return daysApplied(
    tracker,
    days,
    from,
    _addDays(_nextPeriod(period, from), -1),
  );
}

/// Racha en semanas (o meses) con la meta cumplida. El periodo en curso
/// suma si ya se cumplió y, si no, no rompe nada: aún queda tiempo.
Streak goalStreak(
  Tracker tracker,
  Map<DateTime, DaySummary> days,
  DateTime today,
) {
  final goal = tracker.goal;
  if (goal == null) return const Streak(0, 0);
  bool met(DateTime start) =>
      daysApplied(
        tracker,
        days,
        start,
        _addDays(_nextPeriod(goal.period, start), -1),
      ) >=
      goal.count;

  final now = goalPeriodStart(goal.period, today);
  final hits = [
    for (final d in days.keys)
      if (!d.isAfter(today) &&
          trackerApplies(tracker, days[d]!.values[tracker.id]))
        d,
  ];
  if (hits.isEmpty) return const Streak(0, 0);
  final first = goalPeriodStart(
    goal.period,
    hits.reduce((a, b) => a.isBefore(b) ? a : b),
  );

  var current = 0;
  var cursor = met(now) ? now : _previousPeriod(goal.period, now);
  while (!cursor.isBefore(first) && met(cursor)) {
    current++;
    cursor = _previousPeriod(goal.period, cursor);
  }

  var best = 0;
  var run = 0;
  for (var p = first; !p.isAfter(now); p = _nextPeriod(goal.period, p)) {
    if (met(p)) {
      run++;
      if (run > best) best = run;
    } else if (p != now) {
      run = 0;
    }
  }
  return Streak(current, best);
}

/// Una fila de «Qué acompaña a un buen día».
class GoodDayRow {
  const GoodDayRow({
    required this.tracker,
    required this.withDays,
    required this.withoutDays,
    this.withMood,
    this.withoutMood,
  });

  final Tracker tracker;
  final int withDays;
  final int withoutDays;
  final double? withMood;
  final double? withoutMood;

  /// Mínimo de días con mood a cada lado para comparar (spec).
  static const int minDays = 5;

  bool get enough => withDays >= minDays && withoutDays >= minDays;

  /// Mood medio con menos sin; 0 si faltan datos.
  double get difference => enough ? withMood! - withoutMood! : 0;
}

/// Mood medio de los días en que cada tracker cuenta frente a los días en que
/// no, entre los días con mood de [from] a [to]. Primero los comparables,
/// por diferencia; después los que no tienen datos suficientes.
List<GoodDayRow> goodDayRows(
  List<Tracker> trackers,
  Map<DateTime, DaySummary> days,
  DateTime from,
  DateTime to,
) {
  final withMood = [
    for (final MapEntry(key: day, value: s) in days.entries)
      if (_inRange(day, from, to) && s.averageMood != null) s,
  ];
  double? mean(List<double> xs) =>
      xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;

  final rows = [
    for (final t in trackers)
      () {
        final yes = <double>[];
        final no = <double>[];
        for (final s in withMood) {
          (trackerApplies(t, s.values[t.id]) ? yes : no).add(s.averageMood!);
        }
        return GoodDayRow(
          tracker: t,
          withDays: yes.length,
          withoutDays: no.length,
          withMood: mean(yes),
          withoutMood: mean(no),
        );
      }(),
  ];
  final ready =
      rows.where((r) => r.enough).toList()
        ..sort((a, b) => b.difference.compareTo(a.difference));
  return [...ready, ...rows.where((r) => !r.enough)];
}

/// «2 de 3 esta semana», o el aviso amable si ya se cumplió.
String goalProgressLabel(TrackerGoal goal, int done) {
  final week = goal.period == GoalPeriod.week;
  if (done >= goal.count) {
    return week
        ? '¡Meta de la semana cumplida! 🌱'
        : '¡Meta del mes cumplida! 🌱';
  }
  return '$done de ${goal.count} ${week ? 'esta semana' : 'este mes'}';
}
