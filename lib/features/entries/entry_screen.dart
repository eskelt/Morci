import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/entry.dart';
import '../../data/models/mood.dart';
import '../../data/models/tracker.dart';
import '../../theme/morci_theme.dart';
import '../../theme/motion.dart';
import '../../theme/palette.dart';
import '../../theme/toast.dart';
import '../stats/stats_logic.dart';
import '../trackers/tracker_management_screen.dart';
import 'entry_composer.dart';
import 'mood_faces.dart';
import 'spanish_date.dart';

/// Pantalla de registro: cara, trackers y nota, con fecha y hora editables.
/// Guardar es dos toques: elegir la cara y tocar «Guardar».
class EntryScreen extends StatefulWidget {
  const EntryScreen({super.key, this.standalone = false});

  /// Abierta desde el calendario (editar, o añadir a un día): con barra de
  /// título, sin la lista de hoy, y al guardar vuelve atrás.
  final bool standalone;

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  late final AppLifecycleListener _lifecycle;
  late final EntryComposer _composer;

  /// La nota sigue al borrador: se vacía al guardar y trae la de la entrada
  /// que se edita.
  final TextEditingController _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Trackers sembrados y lo registrado hoy, al abrir la pantalla.
    _composer = context.read<EntryComposer>();
    _composer.load();
    _note.text = _composer.note;
    _composer.addListener(_syncNote);
    // Al volver a la app: la hora y la lista de hoy se ponen al día.
    _lifecycle = AppLifecycleListener(onResume: _composer.load);
  }

  void _syncNote() {
    if (_note.text != _composer.note) _note.text = _composer.note;
  }

  @override
  void dispose() {
    _composer.removeListener(_syncNote);
    _note.dispose();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final composer = context.watch<EntryComposer>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isToday = composer.date == startOfDay(DateTime.now());
    final dateLabel =
        isToday
            ? 'Hoy, ${spanishDate(composer.date)}'
            : spanishDate(composer.date);

    final standalone = widget.standalone;
    return Scaffold(
      appBar:
          standalone
              ? AppBar(
                title: Text(
                  composer.isEditing ? 'Editar entrada' : 'Nueva entrada',
                ),
              )
              : null,
      // «Guardar» queda fijo abajo: se toca siempre, sin buscarlo en la lista.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: FilledButton(
            key: const ValueKey('save-button'),
            onPressed: () => _save(context, composer),
            child: const Text('Guardar'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        children: [
          _DateBar(
            dateLabel: dateLabel,
            timeLabel: spanishTime(composer.draftDateTime),
            onTapDate: () => _pickDate(context, composer),
            onTapTime: () => _pickTime(context, composer),
          ),
          const SizedBox(height: 20),
          Text(
            '¿Cómo estás hoy?',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          FaceRow(composer: composer),
          const SizedBox(height: 8),
          if (!standalone) ...[
            Text(
              'Guarda con dos toques: toca la cara y luego «Guardar».',
              style: theme.textTheme.bodySmall?.copyWith(
                color: MorciPalette.muted(scheme),
              ),
            ),
            const SizedBox(height: 22),
            TodayList(composer: composer),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Trackers',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('edit-trackers'),
                tooltip: 'Editar trackers',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => openTrackerManagement(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final section in composer.sections)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  section.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: MorciPalette.muted(scheme),
                  ),
                ),
                const SizedBox(height: 4),
                for (final tracker in section.trackers)
                  TrackerRow(
                    key: ValueKey('row-${tracker.id}'),
                    tracker: tracker,
                    composer: composer,
                  ),
                const SizedBox(height: 10),
              ],
            ),
          const SizedBox(height: 6),
          TextField(
            key: const ValueKey('note-field'),
            controller: _note,
            maxLines: 3,
            onChanged: composer.setNote,
            decoration: const InputDecoration(
              labelText: 'Nota (opcional)',
              hintText: '¿Qué pasó hoy?',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save(BuildContext context, EntryComposer composer) async {
    final result = await composer.save();
    if (!context.mounted) return;
    if (widget.standalone && result == ComposeResult.saved) {
      // Vuelve al calendario, que avisa y se refresca.
      Navigator.of(context).pop(true);
      return;
    }
    showMorciToast(context, switch (result) {
      ComposeResult.saved => 'Guardado ✓',
      ComposeResult.futureDate => composer.lastError ?? 'Día futuro.',
      ComposeResult.nothingToSave => composer.lastError ?? 'Nada que guardar.',
    });
  }

  Future<void> _pickDate(BuildContext context, EntryComposer composer) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: composer.date,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    if (!composer.setDate(picked) && context.mounted) {
      showMorciToast(context, composer.lastError ?? 'Día futuro.');
    }
  }

  Future<void> _pickTime(BuildContext context, EntryComposer composer) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: composer.time,
    );
    if (picked == null) return;
    if (!composer.setTime(picked) && context.mounted) {
      showMorciToast(context, composer.lastError ?? 'Hora futura.');
    }
  }
}

class _DateBar extends StatelessWidget {
  const _DateBar({
    required this.dateLabel,
    required this.timeLabel,
    required this.onTapDate,
    required this.onTapTime,
  });

  final String dateLabel;
  final String timeLabel;
  final VoidCallback onTapDate;
  final VoidCallback onTapTime;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: MorciPalette.card(scheme),
        borderRadius: BorderRadius.circular(MorciRadii.medium),
        border: Border.all(color: MorciPalette.border(scheme)),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: const ValueKey('date-button'),
              onTap: onTapDate,
              borderRadius: BorderRadius.circular(12),
              child: Text(
                dateLabel,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          InkWell(
            key: const ValueKey('time-button'),
            onTap: onTapTime,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              // La hora tiene hueco fijo: la fecha larga no la desborda.
              constraints: const BoxConstraints(minWidth: 56),
              child: Text(
                timeLabel,
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Las cinco caras; la primera toque selecciona, el segundo es «Guardar».
class FaceRow extends StatelessWidget {
  const FaceRow({super.key, required this.composer});

  final EntryComposer composer;

  @override
  Widget build(BuildContext context) {
    // Las cinco caras caben en cualquier ancho: se encogen si hace falta.
    return LayoutBuilder(
      builder: (context, constraints) {
        final size =
            (constraints.maxWidth / Mood.levels.length)
                .clamp(44.0, 72.0)
                .toDouble();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final level in Mood.levels)
              MoodFace(
                key: ValueKey('face-$level'),
                level: level,
                size: size,
                selected: composer.mood == level,
                onTap: () => composer.selectMood(level),
              ),
          ],
        );
      },
    );
  }
}

/// Una fila por tracker: su control rápido según el tipo.
class TrackerRow extends StatelessWidget {
  const TrackerRow({super.key, required this.tracker, required this.composer});

  final Tracker tracker;
  final EntryComposer composer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final id = tracker.id ?? 0;
    final value = composer.draftLogs[id];
    final color = Color(tracker.color);

    final isToggle = tracker.type == TrackerType.yesNo;
    final highlighted = isToggle && _done(value);
    final row = Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color:
              highlighted
                  ? color.withValues(alpha: 0.28)
                  : MorciPalette.card(scheme).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(MorciRadii.medium),
          border: Border.all(
            color:
                value == null
                    ? MorciPalette.border(scheme)
                    : color.withValues(alpha: 0.6),
          ),
        ),
        // La escala va en su propia línea, a todo el ancho: cinco botones con
        // área táctil de 48 dp no caben junto al nombre en 360 px.
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: value == null ? 0.12 : 0.3),
                    shape: BoxShape.circle,
                  ),
                  child: Text(tracker.emoji),
                ),
                const SizedBox(width: 10),
                Expanded(
                  // El nombre y el valor van en dos líneas: la fila entra entera
                  // en una pantalla estrecha, y el control queda a la derecha.
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tracker.name,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        value == null
                            ? 'No registrado'
                            : trackerValueLabel(tracker, value),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color:
                              value == null
                                  ? MorciPalette.muted(
                                    scheme,
                                  ).withValues(alpha: 0.8)
                                  : MorciPalette.ink(scheme),
                        ),
                      ),
                      if (tracker.goal case final goal?)
                        if (composer.goalProgress(id) case final done?)
                          Text(
                            goalProgressLabel(goal, done),
                            key: ValueKey('goal-$id'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: MorciPalette.muted(scheme),
                            ),
                          ),
                    ],
                  ),
                ),
                if (!_wide) _control(id, value),
              ],
            ),
            if (_wide) _control(id, value),
          ],
        ),
      );
    return Semantics(
      value:
          value == null ? 'no registrado' : trackerValueLabel(tracker, value),
      button: isToggle,
      toggled: isToggle ? highlighted : null,
      child:
          isToggle
              ? InkWell(
                key: ValueKey('log-$id'),
                borderRadius: BorderRadius.circular(MorciRadii.medium),
                onTap: () => composer.toggleDone(tracker),
                child: row,
              )
              : row,
    );
  }

  static bool _done(double? value) => (value ?? 0) >= 0.5;

  /// ✕: vuelve a «no registrado».
  Widget _clear(int id, Color color) => _Pill(
        key: ValueKey('clear-$id'),
        label: '✕',
        filled: false,
        color: color,
        onPressed: () => composer.setTrackerValue(id, null),
      );

  /// Controles que van en su propia línea, a todo el ancho.
  bool get _wide =>
      tracker.type == TrackerType.scale ||
      tracker.type == TrackerType.options ||
      tracker.type == TrackerType.duration;

  Widget _control(int id, double? value) {
    final color = Color(tracker.color);
    switch (tracker.type) {
      case TrackerType.yesNo:
        // Toda la fila es el interruptor; esto sólo lo indica.
        return Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            _done(value) ? Icons.check_circle : Icons.circle_outlined,
            color: color,
          ),
        );
      case TrackerType.counter:
        return Row(
          children: [
            _Pill(
              key: ValueKey('dec-$id'),
              label: '–',
              filled: false,
              color: color,
              onPressed: () => composer.bumpCounter(id, -1),
            ),
            const SizedBox(width: 4),
            _Pill(
              key: ValueKey('inc-$id'),
              label: '+',
              filled: value != null,
              color: color,
              onPressed: () => composer.bumpCounter(id, 1),
            ),
            if (value != null) ...[
              const SizedBox(width: 4),
              _clear(id, color),
            ],
          ],
        );
      case TrackerType.scale:
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              for (var i = 1; i <= 5; i++)
                Expanded(
                  child: _ScaleButton(
                    key: ValueKey('scale-$id-$i'),
                    level: i,
                    // Se rellenan los niveles hasta el elegido.
                    filled: value != null && i <= value,
                    selected: value == i.toDouble(),
                    color: color,
                    onTap: () => composer.toggleValue(id, i.toDouble()),
                  ),
                ),
            ],
          ),
        );
      case TrackerType.duration:
        // Valores rápidos de un toque y ajuste fino de media hora.
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final quick in quickDurations)
                _Chip(
                  key: ValueKey('quick-$id-$quick'),
                  label: trackerValueLabel(tracker, quick),
                  selected: value == quick,
                  color: color,
                  onTap: () => composer.toggleValue(id, quick),
                ),
              _Pill(
                key: ValueKey('dec-$id'),
                label: '−½',
                filled: false,
                color: color,
                onPressed: () => composer.bumpDuration(id, -0.5),
              ),
              _Pill(
                key: ValueKey('inc-$id'),
                label: '+½',
                filled: value != null,
                color: color,
                onPressed: () => composer.bumpDuration(id, 0.5),
              ),
              if (value != null) _clear(id, color),
            ],
          ),
        );
      case TrackerType.options:
        final choice =
            value == null ? OptionChoice.none : OptionChoice.decode(value);
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var g = 0; g < tracker.options.length; g++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (var i = 0; i < tracker.options[g].length; i++)
                        _Chip(
                          key: ValueKey('option-$id-$g-$i'),
                          label: tracker.options[g][i],
                          selected: choice.of(g) == i + 1,
                          color: color,
                          onTap: () => composer.toggleOption(id, g, i),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
    }
  }
}

/// Valores rápidos de duración, en horas.
const List<double> quickDurations = <double>[0.5, 1, 2, 4, 8];

/// Etiqueta seleccionable de un toque, con área táctil de 48 dp.
class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: color,
      // Sobre el relleno pleno, texto oscuro en los dos temas.
      labelStyle:
          selected ? const TextStyle(color: MorciColors.tardeText) : null,
      side: BorderSide(color: color, width: 1.4),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: (_) => onTap(),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.label,
    required this.filled,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final bool filled;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size(34, 34),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        backgroundColor:
            filled ? color.withValues(alpha: 0.25) : Colors.transparent,
        foregroundColor: MorciPalette.ink(Theme.of(context).colorScheme),
      ),
      // Etiqueta de texto: se lee igual en pantalla y en los tests.
      icon: Text(label, style: const TextStyle(fontSize: 13)),
    );
  }
}

/// Un nivel de la escala: número dentro de un círculo de 40 px, con área
/// táctil de 48 dp (mínimo recomendado por Android).
class _ScaleButton extends StatelessWidget {
  const _ScaleButton({
    super.key,
    required this.level,
    required this.filled,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final int level;
  final bool filled;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Nivel $level',
      child: InkResponse(
        onTap: onTap,
        radius: 26,
        child: SizedBox(
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration:
                  MorciMotion.reduceMotion ? Duration.zero : MorciMotion.quick,
              curve: MorciMotion.curve,
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    selected
                        ? color
                        : filled
                        ? color.withValues(alpha: 0.35)
                        : Colors.transparent,
                border: Border.all(color: color, width: 1.6),
              ),
              child: Text(
                '$level',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  // Sobre el relleno pleno, texto oscuro en los dos temas.
                  color:
                      selected
                          ? MorciColors.tardeText
                          : MorciPalette.ink(scheme),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lo registrado hoy, con la hora y la nota.
class TodayList extends StatelessWidget {
  const TodayList({super.key, required this.composer});

  final EntryComposer composer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final entries = composer.todayEntries;
    if (entries.isEmpty) {
      return Text(
        'Todavía no hay nada registrado hoy.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: MorciPalette.muted(scheme),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hoy: ${entries.length} '
          '${entries.length == 1 ? 'entrada' : 'entradas'}',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        for (final entry in entries)
          Card(
            color: MorciPalette.card(scheme),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MorciRadii.medium),
              side: BorderSide(color: MorciPalette.border(scheme)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
              child: Row(
                children: [
                  if (entry.hasMood)
                    MoodFace(
                      level: entry.mood!,
                      size: 40,
                      strokeWidth: 2.4,
                      selected: true,
                    )
                  else
                    const Text('·'),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          spanishTime(entry.loggedAt),
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (entry.note != null && entry.note!.isNotEmpty)
                          Text(entry.note!, style: theme.textTheme.bodySmall),
                        Text(
                          entry.logs.isEmpty
                              ? 'sin trackers'
                              : '${entry.logs.length} '
                                  '${entry.logs.length == 1 ? 'tracker' : 'trackers'}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: MorciPalette.muted(scheme),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: ValueKey('delete-${entry.id}'),
                    icon: const Icon(Icons.close),
                    iconSize: 18,
                    onPressed: () => composer.deleteEntry(entry.id!),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
