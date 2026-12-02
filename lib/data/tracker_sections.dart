import 'models/tracker.dart';

/// Una sección de la lista: una categoría (o «Sin categoría», `category`
/// null) con sus trackers en orden.
class TrackerSection {
  const TrackerSection(this.category, this.trackers);

  final TrackerCategory? category;
  final List<Tracker> trackers;

  String get title => category?.name ?? TrackerCategory.noneName;
}

/// Agrupa [trackers] por categoría, en el orden de [categories], con «Sin
/// categoría» al final. Un tracker cuya categoría ya no existe cae en «Sin
/// categoría». Con [keepEmpty] salen también las secciones vacías (la
/// pantalla de gestión las necesita para poder soltar trackers en ellas).
List<TrackerSection> trackerSections(
  List<TrackerCategory> categories,
  List<Tracker> trackers, {
  bool keepEmpty = false,
}) {
  final known = {for (final c in categories) c.id};
  final sections = [
    for (final c in categories)
      TrackerSection(c, [
        for (final t in trackers)
          if (t.categoryId == c.id) t,
      ]),
    TrackerSection(null, [
      for (final t in trackers)
        if (t.categoryId == null || !known.contains(t.categoryId)) t,
    ]),
  ];
  return keepEmpty
      ? sections
      : [
        for (final s in sections)
          if (s.trackers.isNotEmpty) s,
      ];
}
