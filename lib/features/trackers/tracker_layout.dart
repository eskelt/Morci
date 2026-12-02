import '../../data/models/tracker.dart';
import '../../data/tracker_sections.dart';

/// Un elemento de la lista arrastrable: cabecera de sección o tracker.
sealed class LayoutItem {
  const LayoutItem();
}

class SectionHeader extends LayoutItem {
  const SectionHeader(this.section);
  final TrackerSection section;
}

class TrackerItem extends LayoutItem {
  const TrackerItem(this.tracker);
  final Tracker tracker;
}

/// Lista plana: cada sección es su cabecera seguida de sus trackers.
List<LayoutItem> flattenSections(List<TrackerSection> sections) => [
  for (final section in sections) ...[
    SectionHeader(section),
    for (final tracker in section.trackers) TrackerItem(tracker),
  ],
];

/// Resultado de soltar un tracker: el orden nuevo de todos los trackers y la
/// categoría de cada uno (`null`: «Sin categoría»).
typedef TrackerLayout = ({List<int> order, Map<int, int?> categories});

/// Mueve el elemento [oldIndex] a [newIndex] (índices de
/// `ReorderableListView.onReorder`, donde [newIndex] cuenta el hueco antes de
/// quitar el elemento). Sólo los trackers se arrastran. Cada tracker queda en
/// la sección de la cabecera que tiene encima; si se suelta antes de la
/// primera cabecera, va a la primera sección.
TrackerLayout dropTracker(List<LayoutItem> items, int oldIndex, int newIndex) {
  final list = List<LayoutItem>.of(items);
  if (list[oldIndex] is TrackerItem) {
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, moved);
  }
  final firstHeader = list.whereType<SectionHeader>().firstOrNull;
  int? current = firstHeader?.section.category?.id;
  final order = <int>[];
  final categories = <int, int?>{};
  for (final item in list) {
    switch (item) {
      case SectionHeader(:final section):
        current = section.category?.id;
      case TrackerItem(:final tracker):
        order.add(tracker.id!);
        categories[tracker.id!] = current;
    }
  }
  return (order: order, categories: categories);
}
