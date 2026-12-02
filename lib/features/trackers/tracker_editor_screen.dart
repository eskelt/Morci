import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/tracker.dart';
import '../../data/tracker_colors.dart';
import '../../data/tracker_repository.dart';
import '../../theme/toast.dart';
import 'categories_screen.dart';
import 'emoji_picker.dart';

/// Crear o editar un tracker. El tipo sólo se elige al crearlo (spec): para
/// cambiarlo, se crea uno nuevo y se archiva el viejo.
class TrackerEditorScreen extends StatefulWidget {
  const TrackerEditorScreen({super.key, this.tracker});

  /// `null` para crear uno nuevo.
  final Tracker? tracker;

  @override
  State<TrackerEditorScreen> createState() => _TrackerEditorScreenState();
}

class _TrackerEditorScreenState extends State<TrackerEditorScreen> {
  late final TextEditingController _name = TextEditingController(
    text: widget.tracker?.name ?? '',
  );
  late final TextEditingController _unit = TextEditingController(
    text: widget.tracker?.unit ?? '',
  );
  late final TextEditingController _goalCount = TextEditingController(
    text: widget.tracker?.goal?.count.toString() ?? '',
  );
  late GoalPeriod _goalPeriod = widget.tracker?.goal?.period ?? GoalPeriod.week;
  late String _emoji = widget.tracker?.emoji ?? '✨';
  late int _color = widget.tracker?.color ?? trackerColors.first;
  late TrackerType _type = widget.tracker?.type ?? TrackerType.yesNo;
  late int? _categoryId = widget.tracker?.categoryId;

  /// Opciones editables: dos grupos, cada uno con sus campos.
  late final List<List<TextEditingController>> _options = [
    for (var g = 0; g < maxOptionGroups; g++)
      [
        for (final o
            in (widget.tracker?.options.elementAtOrNull(g) ??
                (g == 0 && widget.tracker == null
                    ? const ['', '']
                    : const <String>[])))
          TextEditingController(text: o),
      ],
  ];

  List<TrackerCategory> _categories = const [];

  bool get _isNew => widget.tracker == null;
  TrackerRepository get _repo => context.read<TrackerRepository>();

  @override
  void initState() {
    super.initState();
    _repo.categories().then((c) {
      if (mounted) setState(() => _categories = c);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _goalCount.dispose();
    for (final group in _options) {
      for (final c in group) {
        c.dispose();
      }
    }
    super.dispose();
  }

  List<List<String>> get _cleanOptions => [
    for (final group in _options)
      [
        for (final c in group)
          if (c.text.trim().isNotEmpty) c.text.trim(),
      ],
  ]..removeWhere((g) => g.isEmpty);

  /// Mensaje de lo que falta, o `null` si se puede guardar.
  String? _problem() {
    if (_name.text.trim().isEmpty) return 'Ponle un nombre.';
    final goal = _goalCount.text.trim();
    if (goal.isNotEmpty) {
      final n = int.tryParse(goal);
      final max = _goalPeriod == GoalPeriod.week ? 7 : 31;
      if (n == null || n < 1 || n > max) {
        return 'La meta va de 1 a $max días.';
      }
    }
    if (_type == TrackerType.options) {
      final options = _cleanOptions;
      if (options.isEmpty || options.any((g) => g.length < 2)) {
        return 'Cada grupo necesita al menos dos opciones.';
      }
    }
    return null;
  }

  Future<void> _save() async {
    final problem = _problem();
    if (problem != null) {
      showMorciToast(context, problem);
      return;
    }
    final hasUnit =
        _type == TrackerType.counter || _type == TrackerType.duration;
    final base =
        widget.tracker ??
        Tracker(name: '', emoji: _emoji, color: _color, type: _type);
    await _repo.save(
      base.copyWith(
        name: _name.text.trim(),
        emoji: _emoji,
        color: _color,
        categoryId: () => _categoryId,
        unit: hasUnit ? _unit.text.trim() : '',
        options: _type == TrackerType.options ? _cleanOptions : const [],
        goal: () {
          final n = int.tryParse(_goalCount.text.trim());
          return n == null ? null : TrackerGoal(n, _goalPeriod);
        },
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _archive(bool archived) async {
    await _repo.archive(widget.tracker!.id!, archived);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _newCategory() async {
    final name = await askCategoryName(context);
    if (name == null) return;
    final created = await _repo.saveCategory(TrackerCategory(name: name));
    final categories = await _repo.categories();
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _categoryId = created.id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tracker = widget.tracker;
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'Nuevo tracker' : 'Editar tracker')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            key: const ValueKey('save-tracker'),
            onPressed: _save,
            child: const Text('Guardar'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              InkWell(
                key: const ValueKey('pick-emoji'),
                borderRadius: BorderRadius.circular(32),
                onTap: () async {
                  final emoji = await pickEmoji(context);
                  if (emoji != null) setState(() => _emoji = emoji);
                },
                child: CircleAvatar(
                  radius: 30,
                  backgroundColor: Color(_color).withValues(alpha: 0.45),
                  child: Text(_emoji, style: const TextStyle(fontSize: 28)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  key: const ValueKey('tracker-name'),
                  controller: _name,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Color', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in trackerColors)
                Semantics(
                  button: true,
                  selected: c == _color,
                  label: 'Color',
                  child: InkResponse(
                    key: ValueKey('color-$c'),
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color:
                              c == _color
                                  ? theme.colorScheme.onSurface
                                  : Colors.transparent,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Categoría', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final c in [..._categories, null])
                ChoiceChip(
                  key: ValueKey('category-chip-${c?.id}'),
                  label: Text(c?.name ?? TrackerCategory.noneName),
                  selected: _categoryId == c?.id,
                  onSelected: (_) => setState(() => _categoryId = c?.id),
                ),
              ActionChip(
                key: const ValueKey('add-category'),
                avatar: const Icon(Icons.add, size: 18),
                label: const Text('Nueva'),
                onPressed: _newCategory,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Tipo', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          if (_isNew)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final t in TrackerType.values)
                  ChoiceChip(
                    key: ValueKey('type-${t.name}'),
                    label: Text(trackerTypeLabel(t)),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
              ],
            )
          else
            Text(
              '${trackerTypeLabel(_type)}. El tipo no se puede cambiar: '
              'crea un tracker nuevo y archiva este.',
              key: const ValueKey('type-locked'),
              style: theme.textTheme.bodyMedium,
            ),
          if (_type == TrackerType.counter ||
              _type == TrackerType.duration) ...[
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('tracker-unit'),
              controller: _unit,
              decoration: InputDecoration(
                labelText: 'Unidad (opcional)',
                hintText:
                    _type == TrackerType.counter ? 'vasos, páginas…' : 'h',
              ),
            ),
          ],
          if (_type == TrackerType.options) ...[
            const SizedBox(height: 16),
            Text(
              'Dentro de un grupo se elige una opción; los grupos se combinan. '
              'Cada opción puede ser un texto o un emoji.',
              style: theme.textTheme.bodySmall,
            ),
            for (var g = 0; g < maxOptionGroups; g++)
              if (g == 0 || _options[g - 1].isNotEmpty) _optionGroup(g),
          ],
          const SizedBox(height: 20),
          Text('Meta (opcional)', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 72,
                child: TextField(
                  key: const ValueKey('goal-count'),
                  controller: _goalCount,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(hintText: '—'),
                ),
              ),
              const SizedBox(width: 8),
              const Text('veces'),
              const SizedBox(width: 12),
              Expanded(
                child: SegmentedButton<GoalPeriod>(
                  key: const ValueKey('goal-period'),
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: GoalPeriod.week,
                      label: Text('por semana'),
                    ),
                    ButtonSegment(
                      value: GoalPeriod.month,
                      label: Text('al mes'),
                    ),
                  ],
                  selected: {_goalPeriod},
                  onSelectionChanged:
                      (s) => setState(() => _goalPeriod = s.first),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Cuenta los días en que lo registras. Vacío, sin meta.',
            style: theme.textTheme.bodySmall,
          ),
          if (tracker != null) ...[
            const SizedBox(height: 28),
            OutlinedButton.icon(
              key: const ValueKey('archive-tracker'),
              onPressed: () => _archive(!tracker.archived),
              icon: Icon(
                tracker.archived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
              ),
              label: Text(tracker.archived ? 'Desarchivar' : 'Archivar'),
            ),
            const SizedBox(height: 4),
            Text(
              'Archivado no sale en Hoy ni en los filtros; lo registrado se '
              'conserva.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  Widget _optionGroup(int g) {
    final group = _options[g];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Grupo ${g + 1}', style: Theme.of(context).textTheme.labelLarge),
          for (var i = 0; i < group.length; i++)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: ValueKey('option-field-$g-$i'),
                    controller: group[i],
                    decoration: InputDecoration(hintText: 'Opción ${i + 1}'),
                  ),
                ),
                IconButton(
                  tooltip: 'Quitar',
                  icon: const Icon(Icons.close),
                  // Sin dispose: el campo sigue montado hasta el próximo frame.
                  onPressed: () => setState(() => group.removeAt(i)),
                ),
              ],
            ),
          if (group.length < maxOptionsPerGroup)
            TextButton.icon(
              key: ValueKey('add-option-$g'),
              onPressed:
                  () => setState(() => group.add(TextEditingController())),
              icon: const Icon(Icons.add),
              label: Text(group.isEmpty ? 'Añadir grupo' : 'Añadir opción'),
            ),
        ],
      ),
    );
  }
}
