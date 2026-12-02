import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/entry_repository.dart';
import '../../data/models/entry.dart';
import '../../data/models/tracker.dart';
import '../../data/tracker_repository.dart';
import '../../theme/morci_theme.dart';
import '../../theme/palette.dart';
import '../entries/entry_composer.dart';
import '../entries/mood_faces.dart';
import '../entries/spanish_date.dart';
import 'day_sheet.dart';
import 'day_summary.dart';

enum CalendarMode { month, year }

/// Calendario: mes (caras del mood medio, filtros por tracker) y año en
/// píxeles (por mood o por un tracker). Tocar un día abre sus entradas.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this.clock});

  /// "Ahora" para los tests; en la app, el reloj.
  final DateTime Function()? clock;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  CalendarMode _mode = CalendarMode.month;
  late DateTime _month; // día 1 del mes visible
  late int _year;

  /// Filtros del mes (ids de tracker). Empiezan vacíos cada vez (spec).
  final Set<int> _filters = <int>{};

  /// Año en píxeles: `null` colorea por mood; si no, por ese tracker.
  int? _colorBy;

  Map<DateTime, DaySummary> _days = const {};
  List<Tracker> _active = const [];
  Map<int, Tracker> _all = const {};
  int? _loadedYear;

  DateTime _now() => (widget.clock ?? DateTime.now)();
  DateTime get _today => startOfDay(_now());

  @override
  void initState() {
    super.initState();
    _month = DateTime(_today.year, _today.month);
    _year = _today.year;
    _load();
  }

  int get _visibleYear => _mode == CalendarMode.month ? _month.year : _year;

  Future<void> _load() async {
    final year = _visibleYear;
    final entryRepo = context.read<EntryRepository>();
    final trackerRepo = context.read<TrackerRepository>();
    final entries = await entryRepo.inRange(
      DateTime(year),
      DateTime(year, 12, 31),
    );
    final all = await trackerRepo.all();
    if (!mounted) return;
    final byId = {for (final t in all) t.id!: t};
    setState(() {
      _all = byId;
      _active = [for (final t in all) if (!t.archived) t];
      _filters.removeWhere((id) => !_active.any((t) => t.id == id));
      if (_colorBy != null && !byId.containsKey(_colorBy)) _colorBy = null;
      _days = summarizeDays(entries, byId);
      _loadedYear = year;
    });
  }

  /// Tras editar en la hoja: recarga el calendario y la lista de Hoy.
  void _changed() {
    _load();
    context.read<EntryComposer>().load();
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    if (next.isAfter(DateTime(_today.year, _today.month))) return;
    setState(() => _month = next);
    if (next.year != _loadedYear) _load();
  }

  void _shiftYear(int delta) {
    final next = _year + delta;
    if (next > _today.year) return;
    setState(() => _year = next);
    _load();
  }

  void _openDay(DateTime day) {
    if (day.isAfter(_today)) return;
    showDaySheet(context, day: day, onChanged: _changed, clock: widget.clock);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Center(
          child: SegmentedButton<CalendarMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: CalendarMode.month,
                label: Text('Mes', key: ValueKey('mode-month')),
              ),
              ButtonSegment(
                value: CalendarMode.year,
                label: Text('Año', key: ValueKey('mode-year')),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (s) {
              setState(() {
                _mode = s.first;
                if (_mode == CalendarMode.year) _year = _month.year;
              });
              if (_visibleYear != _loadedYear) _load();
            },
          ),
        ),
        const SizedBox(height: 12),
        if (_mode == CalendarMode.month) ..._monthView() else ..._yearView(),
      ],
    );
  }

  Widget _header(String title, VoidCallback onPrev, VoidCallback? onNext) {
    final theme = Theme.of(context);
    return Row(
      children: [
        IconButton(
          key: const ValueKey('prev'),
          tooltip: 'Anterior',
          icon: const Icon(Icons.chevron_left),
          onPressed: onPrev,
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('next'),
          tooltip: 'Siguiente',
          icon: const Icon(Icons.chevron_right),
          onPressed: onNext,
        ),
      ],
    );
  }

  // ───────────────────────── Mes ─────────────────────────

  List<Widget> _monthView() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final atCurrent =
        _month.year == _today.year && _month.month == _today.month;
    final filters = [
      for (final t in _active)
        if (_filters.contains(t.id)) t,
    ];
    final title = spanishMonth(_month.year, _month.month);
    return [
      _header(
        title[0].toUpperCase() + title.substring(1),
        () => _shiftMonth(-1),
        atCurrent ? null : () => _shiftMonth(1),
      ),
      if (_active.isNotEmpty)
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final t in _active)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    key: ValueKey('filter-${t.id}'),
                    label: Text('${t.emoji} ${t.name}'),
                    selected: _filters.contains(t.id),
                    showCheckmark: false,
                    selectedColor: Color(t.color),
                    labelStyle:
                        _filters.contains(t.id)
                            ? const TextStyle(color: MorciColors.tardeText)
                            : null,
                    onSelected:
                        (on) => setState(
                          () => on ? _filters.add(t.id!) : _filters.remove(t.id),
                        ),
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      Row(
        children: [
          for (final d in spanishWeekdayInitials)
            Expanded(
              child: Center(
                child: Text(
                  d,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: MorciPalette.muted(scheme),
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 4),
      // Deslizar cambia de mes.
      GestureDetector(
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -200) _shiftMonth(1);
          if (v > 200) _shiftMonth(-1);
        },
        child: GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 0.8,
          children: [
            for (final day in monthGrid(_month.year, _month.month))
              day == null
                  ? const SizedBox.shrink()
                  : _DayCell(
                    key: ValueKey('day-${dayKey(day)}'),
                    day: day,
                    summary: _days[day],
                    filters: filters,
                    isToday: day == _today,
                    isFuture: day.isAfter(_today),
                    onTap: () => _openDay(day),
                  ),
          ],
        ),
      ),
    ];
  }

  // ───────────────────────── Año ─────────────────────────

  List<Widget> _yearView() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tracker = _colorBy == null ? null : _all[_colorBy];
    // El mayor del año, para la intensidad de contador y duración.
    final maxOfYear = tracker == null
        ? 0.0
        : _days.values
            .map((d) => d.values[tracker.id] ?? 0)
            .fold<double>(0, (a, b) => a > b ? a : b);

    Color? pixel(DateTime day) {
      final s = _days[day];
      if (s == null) return null;
      if (tracker == null) {
        final level = s.moodLevel;
        return level == null ? null : MorciColors.moodColor(level);
      }
      final v = s.values[tracker.id];
      if (v == null) return null;
      final k = trackerIntensity(tracker, v, maxOfYear);
      return k == 0 ? null : Color(tracker.color).withValues(alpha: k);
    }

    return [
      _header(
        '$_year',
        () => _shiftYear(-1),
        _year >= _today.year ? null : () => _shiftYear(1),
      ),
      Row(
        children: [
          Text('Colorear por', style: theme.textTheme.bodyMedium),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButton<int?>(
              key: const ValueKey('color-by'),
              isExpanded: true,
              value: _colorBy,
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('Mood')),
                for (final t in _active)
                  DropdownMenuItem<int?>(
                    value: t.id,
                    child: Text('${t.emoji} ${t.name}'),
                  ),
              ],
              onChanged: (v) => setState(() => _colorBy = v),
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      // Leyenda: en un píxel no cabe un emoji, así que va aquí.
      Wrap(
        spacing: 10,
        runSpacing: 4,
        children:
            tracker == null
                ? [
                  for (var l = 1; l <= 5; l++)
                    _Legend(color: MorciColors.moodColor(l), label: '$l'),
                ]
                : [
                  _Legend(
                    color: Color(tracker.color),
                    label: '${tracker.emoji} ${tracker.name}',
                  ),
                ],
      ),
      const SizedBox(height: 10),
      // Meses en columnas y días en filas: el año llena el alto de la
      // pantalla en vez de quedarse en una franja.
      LayoutBuilder(
        builder: (context, box) {
          const labelW = 20.0;
          final cellW = ((box.maxWidth - labelW) / 12).floorToDouble();
          final cellH = (cellW * 0.6).clamp(10.0, 18.0).floorToDouble();
          final label = theme.textTheme.labelSmall?.copyWith(
            color: MorciPalette.muted(scheme),
          );
          return Column(
            children: [
              Row(
                children: [
                  const SizedBox(width: labelW),
                  for (var m = 1; m <= 12; m++)
                    SizedBox(
                      width: cellW,
                      child: Text(
                        spanishMonthInitial(m),
                        textAlign: TextAlign.center,
                        style: label,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              for (var d = 1; d <= 31; d++)
                Row(
                  children: [
                    SizedBox(
                      width: labelW,
                      height: cellH,
                      child:
                          d == 1 || d % 5 == 0
                              ? FittedBox(
                                alignment: Alignment.centerLeft,
                                fit: BoxFit.scaleDown,
                                child: Text('$d', style: label),
                              )
                              : null,
                    ),
                    for (var m = 1; m <= 12; m++)
                      _pixelCell(m, d, cellW, cellH, pixel, scheme),
                  ],
                ),
            ],
          );
        },
      ),
    ];
  }

  Widget _pixelCell(
    int month,
    int day,
    double width,
    double height,
    Color? Function(DateTime) pixel,
    ColorScheme scheme,
  ) {
    final days = DateTime(_year, month + 1, 0).day;
    if (day > days) return SizedBox(width: width, height: height);
    final date = DateTime(_year, month, day);
    final future = date.isAfter(_today);
    final color = future ? null : pixel(date);
    return GestureDetector(
      key: ValueKey('pixel-${dayKey(date)}'),
      onTap: future ? null : () => _openDay(date),
      child: Container(
        width: width,
        height: height,
        padding: const EdgeInsets.all(1),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color:
                color ??
                MorciPalette.border(
                  scheme,
                ).withValues(alpha: future ? 0.15 : 0.45),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 4),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}

/// Un día del mes: número y cara del mood medio; con filtros, los emojis de
/// los trackers que cuentan, y atenuado si no cuenta ninguno.
class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.summary,
    required this.filters,
    required this.isToday,
    required this.isFuture,
    required this.onTap,
  });

  final DateTime day;
  final DaySummary? summary;
  final List<Tracker> filters;
  final bool isToday;
  final bool isFuture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final level = summary?.moodLevel;
    final matching = matchingTrackers(summary, filters);
    final filtering = filters.isNotEmpty;
    final dimmed = isFuture || (filtering && matching.isEmpty);

    Widget content;
    if (filtering && matching.isNotEmpty) {
      content = FittedBox(
        child: Text(
          matching.map((t) => t.emoji).join(),
          key: ValueKey('emojis-${dayKey(day)}'),
          style: const TextStyle(fontSize: 18),
        ),
      );
    } else if (level != null) {
      content = MoodFace(
        key: ValueKey('face-${dayKey(day)}'),
        level: level,
        size: 30,
        selected: true,
        strokeWidth: 1.8,
      );
    } else {
      content = const SizedBox(height: 30);
    }

    return Semantics(
      button: !isFuture,
      label: spanishDate(day),
      child: InkWell(
        onTap: isFuture ? null : onTap,
        borderRadius: BorderRadius.circular(MorciRadii.medium),
        child: AnimatedOpacity(
          opacity: dimmed ? 0.3 : 1,
          duration: const Duration(milliseconds: 200),
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color:
                  level != null && !(filtering && matching.isNotEmpty)
                      ? MorciColors.moodColor(level).withValues(alpha: 0.25)
                      : null,
              borderRadius: BorderRadius.circular(MorciRadii.medium),
              border:
                  isToday ? Border.all(color: scheme.primary, width: 2) : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${day.day}', style: theme.textTheme.labelSmall),
                const SizedBox(height: 2),
                Flexible(child: content),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
