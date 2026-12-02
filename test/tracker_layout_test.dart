import 'package:flutter_test/flutter_test.dart';

import 'package:morci/data/models/tracker.dart';
import 'package:morci/data/tracker_sections.dart';
import 'package:morci/features/trackers/emoji_catalog.dart';
import 'package:morci/features/trackers/tracker_layout.dart';

Tracker t(int id, int? category) => Tracker(
  id: id,
  name: 'T$id',
  emoji: '✨',
  color: 1,
  type: TrackerType.yesNo,
  categoryId: category,
  sortOrder: id,
);

void main() {
  const salud = TrackerCategory(id: 1, name: 'Salud');
  const ocio = TrackerCategory(id: 2, name: 'Ocio');

  // [Salud] 1 2  [Ocio] 3  [Sin categoría] 4
  List<LayoutItem> items() => flattenSections(
    trackerSections(
      [salud, ocio],
      [t(1, 1), t(2, 1), t(3, 2), t(4, null)],
      keepEmpty: true,
    ),
  );

  test('las secciones salen en orden, con «Sin categoría» al final', () {
    final sections = trackerSections([salud, ocio], [t(4, null), t(1, 1)]);
    expect(sections.map((s) => s.title), [
      'Salud',
      'Sin categoría',
    ], reason: 'sin vacías en Hoy');
    expect(
      trackerSections(
        [salud, ocio],
        [t(1, 1)],
        keepEmpty: true,
      ).map((s) => s.title),
      ['Salud', 'Ocio', 'Sin categoría'],
      reason: 'en la gestión salen todas, para poder soltar en ellas',
    );
    expect(
      trackerSections([ocio], [t(1, 1)]).single.title,
      'Sin categoría',
      reason: 'si su categoría no existe, cae en «Sin categoría»',
    );
  });

  test('reordenar dentro de la misma categoría', () {
    // Mover T2 (índice 2) antes de T1 (índice 1).
    final layout = dropTracker(items(), 2, 1);
    expect(layout.order, [2, 1, 3, 4]);
    expect(layout.categories, {1: 1, 2: 1, 3: 2, 4: null});
  });

  test('arrastrar a otra categoría la cambia', () {
    // Índices: 0 [Salud] 1 T1 2 T2 3 [Ocio] 4 T3 5 [Sin] 6 T4.
    // T1 tras T3 (hueco 5, antes de [Sin]).
    final layout = dropTracker(items(), 1, 5);
    expect(layout.order, [2, 3, 1, 4]);
    expect(layout.categories[1], 2, reason: 'T1 pasa a Ocio');

    // T4 de «Sin categoría» al principio de Salud (hueco 1).
    final up = dropTracker(items(), 6, 1);
    expect(up.order.first, 4);
    expect(up.categories[4], 1);

    // T3 al final: «Sin categoría».
    final down = dropTracker(items(), 4, 7);
    expect(down.categories[3], isNull);
  });

  test('soltar antes de la primera cabecera va a la primera categoría', () {
    final layout = dropTracker(items(), 4, 0);
    expect(layout.order.first, 3);
    expect(layout.categories[3], 1);
  });

  test('las cabeceras no se mueven', () {
    final layout = dropTracker(items(), 3, 0);
    expect(layout.order, [1, 2, 3, 4]);
    expect(layout.categories, {1: 1, 2: 1, 3: 2, 4: null});
  });

  group('emojis', () {
    test('se buscan en español, sin tildes y por el principio de palabra', () {
      expect(searchEmojis('cafe').map((e) => e.emoji), contains('☕'));
      expect(searchEmojis('Dormir').map((e) => e.emoji), contains('😴'));
      expect(
        searchEmojis('perro').map((e) => e.emoji),
        containsAll(['🐶', '🐕']),
      );
      expect(searchEmojis('gim').map((e) => e.emoji), contains('🏋️'));
      expect(
        searchEmojis('corazon roto').map((e) => e.emoji),
        ['💔'],
        reason: 'todas las palabras deben estar',
      );
      expect(searchEmojis('xyzzy'), isEmpty);
    });

    test('el catálogo tiene unos cientos y sin repetidos', () {
      expect(emojiCatalog.length, greaterThanOrEqualTo(300));
      expect(
        emojiCatalog.map((e) => e.emoji).toSet().length,
        emojiCatalog.length,
      );
      expect(searchEmojis(''), emojiCatalog);
    });
  });
}
