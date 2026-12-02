import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/entry_repository.dart';
import '../../data/models/entry.dart';
import '../../data/models/tracker.dart';
import '../../data/tracker_repository.dart';
import '../../theme/palette.dart';
import '../calendar/day_summary.dart';
import 'mood_trend_chart.dart';
import 'stats_logic.dart';
import 'tracker_stats_screen.dart';

/// Stats: tendencia del mood, metas, «qué acompaña a un buen día» y el
/// detalle de cada tracker. Todo en tono amable: muestra, no juzga.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, this.clock});

  /// "Ahora" para los tests; en la app, el reloj.
  final DateTime Function()? clock;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsPeriod _period = StatsPeriod.month;
  Map<DateTime, DaySummary> _days = const {};
  List<Tracker> _trackers = const [];
  bool _loaded = false;

  DateTime get _today => startOfDay((widget.clock ?? DateTime.now)());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entryRepo = context.read<EntryRepository>();
    final trackerRepo = context.read<TrackerRepository>();
    // Todo el historial: las rachas y la mejor racha lo necesitan.
    final entries = await entryRepo.inRange(DateTime(2000), _today);
    final all = await trackerRepo.all();
    if (!mounted) return;
    setState(() {
      _trackers = [
        for (final t in all)
          if (!t.archived) t,
      ];
      _days = summarizeDays(entries, {for (final t in all) t.id!: t});
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();
    final from = periodStart(_period, _today);
    final withGoal = [
      for (final t in _trackers)
        if (t.goal != null) t,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Center(
          child: SegmentedButton<StatsPeriod>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: StatsPeriod.week,
                label: Text('Semana', key: ValueKey('period-week')),
              ),
              ButtonSegment(
                value: StatsPeriod.month,
                label: Text('Mes', key: ValueKey('period-month')),
              ),
              ButtonSegment(
                value: StatsPeriod.year,
                label: Text('Año', key: ValueKey('period-year')),
              ),
            ],
            selected: {_period},
            onSelectionChanged: (s) => setState(() => _period = s.first),
          ),
        ),
        const SizedBox(height: 12),
        _MoodCard(days: _days, period: _period, today: _today),
        if (withGoal.isNotEmpty) ...[
          const _SectionTitle('Metas'),
          _Card(
            children: [
              for (final t in withGoal)
                _GoalRow(
                  tracker: t,
                  done: goalDone(t, t.goal!.period, _days, _today),
                ),
            ],
          ),
        ],
        const _SectionTitle('Qué acompaña a un buen día'),
        _GoodDayCard(
          rows: goodDayRows(_trackers, _days, from, _today),
          period: _period,
        ),
        const _SectionTitle('Tus trackers'),
        _Card(
          children: [
            for (final t in _trackers)
              _TrackerTile(
                tracker: t,
                count: daysApplied(t, _days, from, _today),
                period: _period,
                onTap:
                    () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder:
                            (_) => TrackerStatsScreen(
                              tracker: t,
                              days: _days,
                              today: _today,
                              initialPeriod: _period,
                            ),
                      ),
                    ),
              ),
          ],
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

class _MoodCard extends StatelessWidget {
  const _MoodCard({
    required this.days,
    required this.period,
    required this.today,
  });

  final Map<DateTime, DaySummary> days;
  final StatsPeriod period;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final points = moodTrend(days, period, today);
    final mean = averageMood(days, periodStart(period, today), today);
    return _Card(
      children: [
        Text(
          'Tu mood',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          mean == null
              ? 'Aún no hay moods en ${periodPhrase(period)}.'
              : 'Media de ${periodPhrase(period)}: '
                  '${mean.toStringAsFixed(1).replaceAll('.', ',')}',
          key: const ValueKey('mood-average'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: MorciPalette.muted(scheme),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 160,
          child: MoodTrendChart(
            key: const ValueKey('mood-trend'),
            points: points,
          ),
        ),
      ],
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({required this.tracker, required this.done});

  final Tracker tracker;
  final int done;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final goal = tracker.goal!;
    final color = Color(tracker.color);
    return Padding(
      key: ValueKey('stats-goal-${tracker.id}'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${tracker.emoji} ${tracker.name}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                goal.label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: MorciPalette.muted(scheme),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (done / goal.count).clamp(0, 1),
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.2),
            ),
          ),
          const SizedBox(height: 4),
          Text(goalProgressLabel(goal, done), style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _GoodDayCard extends StatelessWidget {
  const _GoodDayCard({required this.rows, required this.period});

  final List<GoodDayRow> rows;
  final StatsPeriod period;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = MorciPalette.muted(scheme);
    String fmt(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
    return _Card(
      children: [
        Text(
          'Mood medio los días con cada tracker y sin él, en '
          '${periodPhrase(period)}. Esto muestra coincidencias, no causas.',
          key: const ValueKey('good-day-disclaimer'),
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: 8),
        for (final r in rows)
          Padding(
            key: ValueKey('good-day-${r.tracker.id}'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Text(r.tracker.emoji),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    r.tracker.name,
                    overflow: TextOverflow.ellipsis,
                    style: r.enough ? null : TextStyle(color: muted),
                  ),
                ),
                Text(
                  r.enough
                      ? 'con ${fmt(r.withMood!)} · sin ${fmt(r.withoutMood!)}'
                      : 'Faltan datos',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: r.enough ? null : muted,
                    fontWeight: r.enough ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TrackerTile extends StatelessWidget {
  const _TrackerTile({
    required this.tracker,
    required this.count,
    required this.period,
    required this.onTap,
  });

  final Tracker tracker;
  final int count;
  final StatsPeriod period;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = periodDays(period);
    return ListTile(
      key: ValueKey('stats-tracker-${tracker.id}'),
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: Color(tracker.color).withValues(alpha: 0.3),
        child: Text(tracker.emoji),
      ),
      title: Text(tracker.name),
      subtitle: Text(
        '$count ${count == 1 ? 'día' : 'días'} de los últimos $total',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${(100 * count / total).round()} %',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
