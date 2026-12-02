import 'package:flutter/material.dart';

import '../../data/models/tracker.dart';
import '../../theme/palette.dart';
import '../calendar/day_summary.dart';
import 'stats_logic.dart';

/// Ficha de un tracker: frecuencia, rachas y días de la semana.
class TrackerStatsScreen extends StatefulWidget {
  const TrackerStatsScreen({
    super.key,
    required this.tracker,
    required this.days,
    required this.today,
    required this.initialPeriod,
  });

  final Tracker tracker;
  final Map<DateTime, DaySummary> days;
  final DateTime today;
  final StatsPeriod initialPeriod;

  @override
  State<TrackerStatsScreen> createState() => _TrackerStatsScreenState();
}

class _TrackerStatsScreenState extends State<TrackerStatsScreen> {
  late StatsPeriod _period = widget.initialPeriod;

  static const _weekdays = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final t = widget.tracker;
    final from = periodStart(_period, widget.today);
    final count = daysApplied(t, widget.days, from, widget.today);
    final total = periodDays(_period);
    final streak = dayStreak(t, widget.days, widget.today);
    final goal = t.goal;
    final goalRun =
        goal == null ? null : goalStreak(t, widget.days, widget.today);
    final weekdays = weekdayCounts(t, widget.days, from, widget.today);
    final maxDay = weekdays.reduce((a, b) => a > b ? a : b);
    final color = Color(t.color);
    String days(int n) => '$n ${n == 1 ? 'día' : 'días'}';
    String periods(int n) =>
        goal!.period == GoalPeriod.week
            ? '$n ${n == 1 ? 'semana' : 'semanas'}'
            : '$n ${n == 1 ? 'mes' : 'meses'}';

    return Scaffold(
      appBar: AppBar(title: Text('${t.emoji} ${t.name}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Center(
            child: SegmentedButton<StatsPeriod>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: StatsPeriod.week, label: Text('Semana')),
                ButtonSegment(value: StatsPeriod.month, label: Text('Mes')),
                ButtonSegment(value: StatsPeriod.year, label: Text('Año')),
              ],
              selected: {_period},
              onSelectionChanged: (s) => setState(() => _period = s.first),
            ),
          ),
          const SizedBox(height: 16),
          _Stat(
            key: const ValueKey('frequency'),
            title: 'Frecuencia',
            value: '${days(count)} de los últimos $total',
            detail: '${(100 * count / total).round()} %',
          ),
          _Stat(
            key: const ValueKey('streak'),
            title: 'Racha',
            value: 'Ahora: ${days(streak.current)}',
            detail: 'Mejor: ${days(streak.best)}',
          ),
          if (goal != null && goalRun != null)
            _Stat(
              key: const ValueKey('goal-streak'),
              title: 'Meta: ${goal.label}',
              value: 'Seguidas: ${periods(goalRun.current)}',
              detail: 'Mejor: ${periods(goalRun.best)}',
            ),
          const SizedBox(height: 12),
          Text(
            'Por día de la semana',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 140,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Column(
                      key: ValueKey('weekday-$i'),
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '${weekdays[i]}',
                          style: theme.textTheme.labelSmall,
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height:
                              maxDay == 0 ? 2 : 2 + 90 * weekdays[i] / maxDay,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color:
                                weekdays[i] == 0
                                    ? MorciPalette.border(scheme)
                                    : color,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _weekdays[i],
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: MorciPalette.muted(scheme),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    super.key,
    required this.title,
    required this.value,
    required this.detail,
  });

  final String title;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(
          title,
          style: theme.textTheme.bodySmall?.copyWith(
            color: MorciPalette.muted(theme.colorScheme),
          ),
        ),
        subtitle: Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        trailing: Text(detail, style: theme.textTheme.bodyMedium),
      ),
    );
  }
}
