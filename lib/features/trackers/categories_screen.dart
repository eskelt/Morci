import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/tracker.dart';
import '../../data/tracker_repository.dart';

/// Categorías: crear, renombrar, reordenar arrastrando y borrar. Borrar una
/// categoría no toca sus trackers: pasan a «Sin categoría».
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<TrackerCategory> _categories = const [];

  TrackerRepository get _repo => context.read<TrackerRepository>();

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final categories = await _repo.categories();
    if (mounted) setState(() => _categories = categories);
  }

  Future<void> _rename([TrackerCategory? category]) async {
    final name = await askCategoryName(context, initial: category?.name);
    if (name == null) return;
    await _repo.saveCategory(
      category == null
          ? TrackerCategory(name: name)
          : category.copyWith(name: name),
    );
    await _reload();
  }

  Future<void> _delete(TrackerCategory category) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('¿Borrar «${category.name}»?'),
            content: const Text(
              'Sus trackers no se borran: pasan a «Sin categoría», '
              'con todo lo registrado.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                key: const ValueKey('confirm-delete-category'),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Borrar'),
              ),
            ],
          ),
    );
    if (ok != true) return;
    await _repo.deleteCategory(category.id!);
    await _reload();
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final list = List<TrackerCategory>.of(_categories);
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, moved);
    setState(() => _categories = list);
    await _repo.reorderCategories([for (final c in list) c.id!]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categorías')),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('new-category'),
        onPressed: () => _rename(),
        icon: const Icon(Icons.add),
        label: const Text('Nueva categoría'),
      ),
      body: ReorderableListView.builder(
        buildDefaultDragHandles: false,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: _categories.length,
        onReorder: _onReorder,
        footer: ListTile(
          title: const Text(TrackerCategory.noneName),
          subtitle: const Text('Siempre existe; no se puede borrar.'),
          leading: const Icon(Icons.inbox_outlined),
        ),
        itemBuilder: (context, index) {
          final category = _categories[index];
          return Card(
            key: ValueKey('category-${category.id}'),
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              title: Text(category.name),
              onTap: () => _rename(category),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: ValueKey('delete-category-${category.id}'),
                    tooltip: 'Borrar',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(category),
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.drag_handle),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Pide el nombre de una categoría. `null` si se cancela o queda vacío.
Future<String?> askCategoryName(BuildContext context, {String? initial}) async {
  final controller = TextEditingController(text: initial);
  final name = await showDialog<String>(
    context: context,
    builder:
        (context) => AlertDialog(
          title: Text(
            initial == null ? 'Nueva categoría' : 'Renombrar categoría',
          ),
          content: TextField(
            key: const ValueKey('category-name'),
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nombre'),
            onSubmitted: (value) => Navigator.pop(context, value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const ValueKey('save-category'),
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Guardar'),
            ),
          ],
        ),
  );
  // Sin dispose aquí: el campo sigue en pantalla durante la animación de
  // cierre del diálogo, y el controlador se libera con el recolector.
  final trimmed = name?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}
