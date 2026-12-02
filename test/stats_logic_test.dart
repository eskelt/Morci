import 'package:flutter_test/flutter_test.dart';

import 'package:morci/data/models/entry.dart';
import 'package:morci/data/models/tracker.dart';
import 'package:morci/features/calendar/day_summary.dart';
import 'package:morci/features/stats/stats_logic.dart';

const gym = Tracker(
  id: 1,
  name: 'Gimnasio',
  emoji: '🏋️',
  color: 1,
  type: TrackerType.yesNo,
  goal: TrackerGoal(2, GoalPeriod.week),
);
const agua = Tracker(
  id: 2,
  name: 'Agua',
  emoji: '💧',
  color: 1,
  type: TrackerType.counter,
);
final byId = {for (final t in [gym, agua]) t.id!: t};

/// Hoy: miércoles 25 de noviembre de 2026; la semana empezó el lunes 23.
final today = DateTime(2026, 11, 25);

MorciEntry e(DateTime day, {int? mood, Map<int, double> logs = const {}}) =>
    MorciEntry(
      date: day,
      loggedAt: day.add(const Duration(hours: 9)),
      mood: mood,
      logs: [
        for (final l in logs.entries)
          TrackerLog(trackerId: l.key, value: l.value),
      ],
    );

DateTime nov(int d) => DateTime(2026, 11, d);

Map<DateTime, DaySummary> days(List<MorciEntry> entries) =>
    summarizeDays(entries, byId);

void main() {
  test('la tendencia tiene un punto por día y huecos sin mood', () {
    final week = moodTrend(
      days([e(nov(25), mood: 4), e(nov(23), mood: 2), e(nov(24))]),
      StatsPeriod.week,
      today,
    );
    expect(week.length, 7);
    expect(week.first.start, nov(19));
    expect(week.last.mood, 4);
    expect(week[4].mood, 2);
    expect(week[5].mood, isNull, reason: 'sin mood: hueco, no cero');
    expect(moodTrend(const {}, StatsPeriod.month, today).length, 30);
  });

  test('en el año la tendencia es semanal y empieza en lunes', () {
    final year = moodTrend(
      days([e(nov(23), mood: 2), e(nov(25), mood: 4)]),
      StatsPeriod.year,
      today,
    );
    expect(year.length, 52);
    expect(year.last.start, nov(23));
    expect(year.last.mood, 3);
    expect(year.every((p) => p.start.weekday == DateTime.monday), isTrue);
  });

  test('frecuencia y días de la semana dentro del periodo', () {
    final d = days([
      e(nov(25), logs: {1: 1}),
      e(nov(23), logs: {1: 1}),
      e(nov(16), logs: {1: 1}),
      e(nov(10), logs: {1: 0}), // un «no» antiguo no cuenta
      e(DateTime(2026, 10, 1), logs: {1: 1}),
    ]);
    final from = periodStart(StatsPeriod.month, today);
    expect(daysApplied(gym, d, from, today), 3);
    expect(
      daysApplied(gym, d, periodStart(StatsPeriod.week, today), today),
      2,
    );
    expect(weekdayCounts(gym, d, from, today), [2, 0, 1, 0, 0, 0, 0]);
  });

  test('la racha de hoy no se rompe hasta que acaba el día', () {
    final d = days([
      e(nov(24), logs: {2: 3}),
      e(nov(23), logs: {2: 1}),
      e(nov(22), logs: {2: 0}), // contador a 0 no cuenta
      e(nov(10), logs: {2: 1}),
      e(nov(11), logs: {2: 1}),
      e(nov(12), logs: {2: 1}),
    ]);
    final streak = dayStreak(agua, d, today);
    expect(streak.current, 2, reason: 'hoy aún sin registrar');
    expect(streak.best, 3);

    final withToday = dayStreak(agua, {...d, ...days([e(nov(25), logs: {2: 1})])}, today);
    expect(withToday.current, 3);
  });

  test('meta semanal: progreso y racha de semanas', () {
    final d = days([
      // Semana del 9: cumplida. Semana del 16: cumplida.
      e(nov(9), logs: {1: 1}),
      e(nov(12), logs: {1: 1}),
      e(nov(16), logs: {1: 1}),
      e(nov(20), logs: {1: 1}),
      // Semana en curso (23): uno de dos.
      e(nov(24), logs: {1: 1}),
    ]);
    expect(goalDone(gym, GoalPeriod.week, d, today), 1);
    final run = goalStreak(gym, d, today);
    expect(run.current, 2, reason: 'la semana en curso aún no rompe');
    expect(run.best, 2);

    final done = {...d, ...days([e(nov(25), logs: {1: 1})])};
    expect(goalDone(gym, GoalPeriod.week, done, today), 2);
    expect(goalStreak(gym, done, today).current, 3);
  });

  test('el texto de la meta es amable', () {
    const goal = TrackerGoal(3, GoalPeriod.week);
    expect(goal.label, '3 veces por semana');
    expect(goalProgressLabel(goal, 2), '2 de 3 esta semana');
    expect(goalProgressLabel(goal, 3), '¡Meta de la semana cumplida! 🌱');
    expect(
      goalProgressLabel(const TrackerGoal(1, GoalPeriod.month), 0),
      '0 de 1 este mes',
    );
  });

  test('qué acompaña a un buen día: con y sin, y faltan datos', () {
    final entries = [
      for (var d = 1; d <= 5; d++) e(nov(d), mood: 5, logs: {1: 1}),
      for (var d = 6; d <= 10; d++) e(nov(d), mood: 3),
      e(nov(11), logs: {1: 1}), // sin mood: no cuenta
      for (var d = 12; d <= 13; d++) e(nov(d), mood: 4, logs: {2: 2}),
    ];
    final rows = goodDayRows([agua, gym], days(entries), nov(1), today);
    expect(rows.first.tracker, gym);
    expect(rows.first.enough, isTrue);
    expect(rows.first.withMood, 5);
    expect(rows.first.withoutMood, closeTo(23 / 7, 1e-9));
    expect(rows.first.withDays, 5);
    expect(rows.last.tracker, agua);
    expect(rows.last.enough, isFalse, reason: 'sólo 2 días con agua');
  });
}
