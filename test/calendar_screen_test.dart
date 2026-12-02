import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:morci/data/entry_repository.dart';
import 'package:morci/data/models/entry.dart';
import 'package:morci/data/models/tracker.dart';
import 'package:morci/data/tracker_repository.dart';
import 'package:morci/features/calendar/calendar_screen.dart';
import 'package:morci/features/entries/entry_composer.dart';
import 'package:morci/features/entries/mood_faces.dart';

import 'support/test_trackers.dart';

/// Ahora fijo: 25 de noviembre de 2026 (miércoles), 10:00.
DateTime now() => DateTime(2026, 11, 25, 10);

void main() {
  late InMemoryEntryRepository entries;
  late InMemoryTrackerRepository trackers;

  // Ids de ejemplo: 1 Sueño, 2 Energía, 3 Caca, 4 Gimnasio, 5 Caminar,
  // 6 Leer, 7 Agua, 8 Siesta.
  setUp(() async {
    entries = InMemoryEntryRepository();
    trackers = InMemoryTrackerRepository();
    await seedWithExtras(trackers);
    Future<void> add(int day, {int? mood, Map<int, double> logs = const {}}) =>
        entries.save(MorciEntry(
          date: DateTime(2026, 11, day),
          loggedAt: DateTime(2026, 11, day, 9),
          mood: mood,
          logs: [
            for (final l in logs.entries)
              TrackerLog(trackerId: l.key, value: l.value),
          ],
        ));
    await add(3, mood: 5, logs: {3: 1});
    await add(10, mood: 1);
    await add(12, logs: {4: 1});
    await add(1, mood: 2); // 1 de noviembre
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final composer = EntryComposer(entries: entries, trackers: trackers, clock: now);
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<EntryRepository>.value(value: entries),
        Provider<TrackerRepository>.value(value: trackers),
        ChangeNotifierProvider<EntryComposer>.value(value: composer),
      ],
      child: const MaterialApp(home: Scaffold(body: CalendarScreen(clock: now))),
    ));
    await tester.pumpAndSettle();
  }

  Finder cell(String day) => find.byKey(ValueKey('day-$day'));

  testWidgets('el mes muestra la cara del mood medio de cada día', (tester) async {
    await open(tester);
    expect(find.text('Noviembre de 2026'), findsOneWidget);
    final face = tester.widget<MoodFace>(find.byKey(const ValueKey('face-2026-11-03')));
    expect(face.level, 5);
    expect(tester.widget<MoodFace>(find.byKey(const ValueKey('face-2026-11-10'))).level, 1);
    expect(find.byKey(const ValueKey('face-2026-11-12')), findsNothing,
        reason: 'sin mood: neutro');
  });

  testWidgets('no se avanza más allá del mes actual; se vuelve atrás',
      (tester) async {
    await open(tester);
    expect(tester.widget<IconButton>(find.byKey(const ValueKey('next'))).onPressed,
        isNull);
    await tester.tap(find.byKey(const ValueKey('prev')));
    await tester.pumpAndSettle();
    expect(find.text('Octubre de 2026'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    expect(find.text('Noviembre de 2026'), findsOneWidget);
  });

  testWidgets('filtros: los días que cumplen muestran emojis; el resto se '
      'atenúa', (tester) async {
    await open(tester);
    // La fila de filtros se desplaza en horizontal.
    final chips = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right);
    for (final key in ['filter-3', 'filter-4']) { // Caca, Gimnasio
      await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 80,
          scrollable: chips);
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    expect(find.byKey(const ValueKey('emojis-2026-11-03')), findsOneWidget);
    expect(find.text('💩'), findsOneWidget);
    expect(find.text('🏋️'), findsOneWidget, reason: 'CUALQUIER filtro vale');

    double opacityOf(String day) => tester
        .widget<AnimatedOpacity>(find.descendant(
            of: cell(day), matching: find.byType(AnimatedOpacity)))
        .opacity;
    expect(opacityOf('2026-11-03'), 1);
    expect(opacityOf('2026-11-10'), lessThan(1), reason: 'no cumple: atenuado');
  });

  testWidgets('los días futuros no se abren', (tester) async {
    await open(tester);
    await tester.tap(cell('2026-11-28'));
    await tester.pumpAndSettle();
    expect(find.text('Añadir entrada a este día'), findsNothing);
  });

  testWidgets('tocar un día abre sus entradas; editar cambia el mood',
      (tester) async {
    await open(tester);
    await tester.tap(cell('2026-11-03'));
    await tester.pumpAndSettle();
    expect(find.text('martes 3 de noviembre de 2026'), findsOneWidget);
    expect(find.textContaining('💩 hecho'), findsOneWidget);

    final entry = (await entries.forDay(DateTime(2026, 11, 3))).single;
    await tester.tap(find.byKey(ValueKey('day-entry-${entry.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Editar entrada'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('face-3')));
    await tester.tap(find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();

    final after = (await entries.forDay(DateTime(2026, 11, 3))).single;
    expect(after.id, entry.id);
    expect(after.mood, 3);
    expect(after.logs, entry.logs, reason: 'los trackers se conservan');
    expect(find.text('Editar entrada'), findsNothing, reason: 'vuelve atrás');
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('borrar una entrada del día pide confirmación', (tester) async {
    await open(tester);
    await tester.tap(cell('2026-11-10'));
    await tester.pumpAndSettle();
    final entry = (await entries.forDay(DateTime(2026, 11, 10))).single;
    await tester.tap(find.byKey(ValueKey('delete-day-entry-${entry.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-delete-entry')));
    await tester.pumpAndSettle();
    expect(await entries.forDay(DateTime(2026, 11, 10)), isEmpty);
    expect(find.text('Nada registrado este día.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('añadir una entrada a un día pasado', (tester) async {
    await open(tester);
    await tester.tap(cell('2026-11-20'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-entry-day')));
    await tester.pumpAndSettle();
    expect(find.text('Nueva entrada'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('face-4')));
    await tester.tap(find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();
    final saved = await entries.forDay(DateTime(2026, 11, 20));
    expect(saved.single.mood, 4);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('año en píxeles: por mood y por tracker', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('mode-year')));
    await tester.pumpAndSettle();
    expect(find.text('2026'), findsOneWidget);

    Color? colorOf(String day) {
      final box = tester.widget<DecoratedBox>(find.descendant(
          of: find.byKey(ValueKey('pixel-$day')),
          matching: find.byType(DecoratedBox)));
      return (box.decoration as BoxDecoration).color;
    }

    expect(colorOf('2026-11-03'), const Color(0xFF8DC99B), reason: 'mood 5');
    expect(colorOf('2026-11-10'), const Color(0xFFE8908A), reason: 'mood 1');

    await tester.tap(find.byKey(const ValueKey('color-by')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🏋️ Gimnasio').last);
    await tester.pumpAndSettle();
    final gym = (await trackers.all()).firstWhere((t) => t.name == 'Gimnasio');
    expect(colorOf('2026-11-12'), Color(gym.color));
    expect(colorOf('2026-11-03'), isNot(Color(gym.color)),
        reason: 'sin gimnasio: vacío');
    expect(find.text('🏋️ Gimnasio'), findsWidgets, reason: 'emoji en la leyenda');
  });
}
