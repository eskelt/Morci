import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/entry_repository.dart';
import '../../data/models/entry.dart';
import '../../data/models/tracker.dart';
import '../../data/tracker_repository.dart';
import '../../theme/palette.dart';
import '../../theme/toast.dart';
import '../entries/entry_composer.dart';
import '../entries/entry_screen.dart';
import '../entries/mood_faces.dart';
import '../entries/spanish_date.dart';

/// Abre la pantalla de registro para editar [entry] o, sin ella, para añadir
/// una entrada a [day]. Devuelve `true` si se guardó.
Future<bool> openEntryEditor(
  BuildContext context, {
  MorciEntry? entry,
  DateTime? day,
  DateTime Function()? clock,
}) async {
  final composer = EntryComposer(
    entries: context.read<EntryRepository>(),
    trackers: context.read<TrackerRepository>(),
    clock: clock,
  );
  if (entry != null) {
    composer.startEditing(entry);
  } else {
    composer.startOnDay(day!);
  }
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder:
          (_) => ChangeNotifierProvider<EntryComposer>(
            create: (_) => composer,
            child: const EntryScreen(standalone: true),
          ),
    ),
  );
  return saved ?? false;
}

/// Hoja con las entradas de [day]: editar, borrar y añadir. Al cerrarse,
/// [onChanged] ya se ha llamado tras cada cambio.
Future<void> showDaySheet(
  BuildContext context, {
  required DateTime day,
  required VoidCallback onChanged,
  DateTime Function()? clock,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _DaySheet(day: day, onChanged: onChanged, clock: clock),
);

class _DaySheet extends StatefulWidget {
  const _DaySheet({required this.day, required this.onChanged, this.clock});

  final DateTime day;
  final VoidCallback onChanged;
  final DateTime Function()? clock;

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  List<MorciEntry> _entries = const [];
  Map<int, Tracker> _trackers = const {};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final entryRepo = context.read<EntryRepository>();
    final trackerRepo = context.read<TrackerRepository>();
    final entries = await entryRepo.forDay(widget.day);
    // Todos, también archivados: el historial los sigue mostrando.
    final all = await trackerRepo.all();
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _trackers = {for (final t in all) t.id!: t};
    });
  }

  Future<void> _changed(String message) async {
    await _reload();
    widget.onChanged();
    if (mounted) showMorciToast(context, message);
  }

  Future<void> _edit(MorciEntry? entry) async {
    final saved = await openEntryEditor(
      context,
      entry: entry,
      day: widget.day,
      clock: widget.clock,
    );
    if (saved) await _changed('Guardado ✓');
  }

  Future<void> _delete(MorciEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('¿Borrar esta entrada?'),
            content: Text('Registrada a las ${spanishTime(entry.loggedAt)}.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                key: const ValueKey('confirm-delete-entry'),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Borrar'),
              ),
            ],
          ),
    );
    if (ok != true || !mounted) return;
    await context.read<EntryRepository>().delete(entry.id!);
    await _changed('Entrada borrada');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(
              spanishDate(widget.day),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            if (_entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Nada registrado este día.',
                  style: TextStyle(color: MorciPalette.muted(scheme)),
                ),
              ),
            for (final entry in _entries)
              Card(
                key: ValueKey('day-entry-${entry.id}'),
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: () => _edit(entry),
                  leading:
                      entry.mood == null
                          ? const SizedBox(
                            width: 36,
                            child: Icon(Icons.checklist),
                          )
                          : MoodFace(
                            level: entry.mood!,
                            size: 36,
                            selected: true,
                            strokeWidth: 2,
                          ),
                  title: Text(spanishTime(entry.loggedAt)),
                  subtitle: Text(_describe(entry)),
                  trailing: IconButton(
                    key: ValueKey('delete-day-entry-${entry.id}'),
                    tooltip: 'Borrar',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(entry),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('add-entry-day'),
              onPressed: () => _edit(null),
              icon: const Icon(Icons.add),
              label: const Text('Añadir entrada a este día'),
            ),
          ],
        ),
      ),
    );
  }

  String _describe(MorciEntry entry) {
    final parts = [
      for (final log in entry.logs)
        if (_trackers[log.trackerId] case final t?)
          '${t.emoji} ${trackerValueLabel(t, log.value)}',
      if (entry.note != null) '«${entry.note}»',
    ];
    return parts.isEmpty ? 'Sólo el mood' : parts.join(' · ');
  }
}
