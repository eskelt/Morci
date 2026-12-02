import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/tracker.dart';
import '../../data/tracker_repository.dart';
import '../../data/tracker_sections.dart';
import '../../theme/palette.dart';
import '../entries/entry_composer.dart';
import 'categories_screen.dart';
import 'tracker_editor_screen.dart';
import 'tracker_layout.dart';

/// Abre la gestión de trackers (desde Hoy y desde Ajustes). Al volver, Hoy
/// recarga trackers y categorías.
Future<void> openTrackerManagement(BuildContext context) async {
  final composer = context.read<EntryComposer>();
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const TrackerManagementScreen()),
  );
  await composer.load();
}

/// Trackers por categoría: arrastrar para reordenar, también entre
/// categorías. Los archivados van aparte, plegados, y se pueden desarchivar.
class TrackerManagementScreen extends StatefulWidget {
  const TrackerManagementScreen({super.key});

  @override
  State<TrackerManagementScreen> createState() =>
      _TrackerManagementScreenState();
}

class _TrackerManagementScreenState extends State<TrackerManagementScreen> {
  List<TrackerCategory> _categories = const [];
  List<Tracker> _all = const [];
  bool _loaded = false;

  TrackerRepository get _repo => context.read<TrackerRepository>();

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final categories = await _repo.categories();
    final all = await _repo.all();
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _all = all;
      _loaded = true;
    });
  }

  List<LayoutItem> get _items => flattenSections(
    trackerSections(_categories, [
      for (final t in _all)
        if (!t.archived) t,
    ], keepEmpty: true),
  );

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final items = _items;
    if (items[oldIndex] is! TrackerItem) return;
    final layout = dropTracker(items, oldIndex, newIndex);
    final changed = [
      for (final t in _all)
        if (!t.archived && layout.categories[t.id] != t.categoryId) t.id!,
    ];
    // Se pinta ya, sin esperar a la base: el arrastre no "salta".
    setState(() {
      final byId = {for (final t in _all) t.id!: t};
      final moved = [
        for (var i = 0; i < layout.order.length; i++)
          byId[layout.order[i]]!.copyWith(
            sortOrder: i,
            categoryId: () => layout.categories[layout.order[i]],
          ),
      ];
      _all = [
        ...moved,
        for (final t in _all)
          if (t.archived) t,
      ];
    });
    for (final id in changed) {
      await _repo.move(id, layout.categories[id]);
    }
    await _repo.reorder(layout.order);
    await _reload();
  }

  Future<void> _edit([Tracker? tracker]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TrackerEditorScreen(tracker: tracker),
      ),
    );
    await _reload();
  }

  Future<void> _categoriesScreen() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CategoriesScreen()));
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = _items;
    final archived = [
      for (final t in _all)
        if (t.archived) t,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trackers'),
        actions: [
          TextButton.icon(
            key: const ValueKey('open-categories'),
            onPressed: _categoriesScreen,
            icon: const Icon(Icons.folder_outlined),
            label: const Text('Categorías'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('new-tracker'),
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo tracker'),
      ),
      body:
          !_loaded
              ? const Center(child: CircularProgressIndicator())
              : ReorderableListView.builder(
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: items.length,
                onReorder: _onReorder,
                footer:
                    archived.isEmpty
                        ? null
                        : ExpansionTile(
                          key: const ValueKey('archived-section'),
                          tilePadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          title: Text('Archivados (${archived.length})'),
                          children: [
                            for (final t in archived)
                              ListTile(
                                key: ValueKey('archived-${t.id}'),
                                leading: Text(
                                  t.emoji,
                                  style: const TextStyle(fontSize: 22),
                                ),
                                title: Text(t.name),
                                onTap: () => _edit(t),
                                trailing: TextButton(
                                  key: ValueKey('unarchive-${t.id}'),
                                  onPressed: () async {
                                    await _repo.archive(t.id!, false);
                                    await _reload();
                                  },
                                  child: const Text('Desarchivar'),
                                ),
                              ),
                          ],
                        ),
                itemBuilder:
                    (context, index) => switch (items[index]) {
                      SectionHeader(:final section) => Padding(
                        key: ValueKey('section-${section.category?.id}'),
                        padding: const EdgeInsets.only(
                          top: 14,
                          bottom: 6,
                          left: 4,
                        ),
                        child: Text(
                          section.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: MorciPalette.muted(scheme),
                          ),
                        ),
                      ),
                      TrackerItem(:final tracker) => Card(
                        key: ValueKey('manage-${tracker.id}'),
                        margin: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Color(
                              tracker.color,
                            ).withValues(alpha: 0.35),
                            child: Text(tracker.emoji),
                          ),
                          title: Text(tracker.name),
                          subtitle: Text(trackerTypeLabel(tracker.type)),
                          onTap: () => _edit(tracker),
                          trailing: ReorderableDragStartListener(
                            index: index,
                            child: const Padding(
                              padding: EdgeInsets.all(12),
                              child: Icon(Icons.drag_handle),
                            ),
                          ),
                        ),
                      ),
                    },
              ),
    );
  }
}
