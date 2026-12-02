import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:morci/data/entry_repository.dart';
import 'package:morci/data/models/tracker.dart';
import 'package:morci/data/tracker_repository.dart';
import 'package:morci/features/entries/entry_composer.dart';
import 'package:morci/features/trackers/tracker_management_screen.dart';

void main() {
  late InMemoryTrackerRepository trackers;

  setUp(() async {
    trackers = InMemoryTrackerRepository();
    await trackers.ensureSeeded();
  });

  Future<void> open(WidgetTester tester) async {
    // Pantalla alta: el editor entero cabe y los toques no caen bajo «Guardar».
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final composer = EntryComposer(
      entries: InMemoryEntryRepository(),
      trackers: trackers,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<TrackerRepository>.value(value: trackers),
          ChangeNotifierProvider<EntryComposer>.value(value: composer),
        ],
        child: MaterialApp(
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () => openTrackerManagement(context),
                      child: const Text('abrir'),
                    ),
                  ),
                ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  /// Baja hasta el elemento (las listas son perezosas) y lo devuelve.
  Future<Finder> shown(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    return finder;
  }

  Future<void> type(WidgetTester tester, String key, String text) async =>
      tester.enterText(await shown(tester, key), text);

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(await shown(tester, key));
    await tester.pumpAndSettle();
  }

  Future<Tracker> named(String name) async =>
      (await trackers.all()).firstWhere((t) => t.name == name);

  testWidgets('lista los trackers por categoría, con «Sin categoría»', (
    tester,
  ) async {
    await open(tester);
    for (final text in ['Salud', 'Ocio', 'Sin categoría', 'Sueño', 'Leer']) {
      expect(find.text(text), findsWidgets, reason: text);
    }
  });

  testWidgets('crear un tracker de opciones con dos grupos', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('new-tracker')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('tracker-name')), 'Café');
    await tap(tester, 'type-options');
    await type(tester, 'option-field-0-0', 'Uno');
    await type(tester, 'option-field-0-1', 'Dos');
    await tap(tester, 'add-option-1');
    await tap(tester, 'add-option-1');
    await type(tester, 'option-field-1-0', '☀️');
    await type(tester, 'option-field-1-1', '🌙');
    await tester.tap(find.byKey(const ValueKey('save-tracker')));
    await tester.pumpAndSettle();

    final cafe = await named('Café');
    expect(cafe.type, TrackerType.options);
    expect(cafe.options, [
      ['Uno', 'Dos'],
      ['☀️', '🌙'],
    ]);
    expect(find.text('Café'), findsOneWidget, reason: 'sale en la lista');
  });

  testWidgets('sin nombre o con una sola opción no se guarda', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('new-tracker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-tracker')));
    await tester.pump();
    expect(find.text('Ponle un nombre.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));

    await tester.enterText(find.byKey(const ValueKey('tracker-name')), 'X');
    await tap(tester, 'type-options');
    await type(tester, 'option-field-0-0', 'Solo');
    await tester.tap(find.byKey(const ValueKey('save-tracker')));
    await tester.pump();
    expect(
      find.text('Cada grupo necesita al menos dos opciones.'),
      findsOneWidget,
    );
    expect((await trackers.all()).length, 6, reason: 'no se creó');
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('al editar, el tipo está bloqueado; se puede archivar y '
      'desarchivar', (tester) async {
    await open(tester);
    await tester.tap(find.text('Caca'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('type-locked')), findsOneWidget);
    expect(find.byKey(const ValueKey('type-options')), findsNothing);

    await tap(tester, 'archive-tracker');
    expect((await named('Caca')).archived, isTrue);
    expect(find.text('Archivados (1)'), findsOneWidget);

    await tester.tap(find.text('Archivados (1)'));
    await tester.pumpAndSettle();
    final caca = await named('Caca');
    await tester.tap(find.byKey(ValueKey('unarchive-${caca.id}')));
    await tester.pumpAndSettle();
    expect((await named('Caca')).archived, isFalse);
    expect(find.textContaining('Archivados'), findsNothing);
  });

  testWidgets('poner, validar y quitar una meta', (tester) async {
    await open(tester);
    await tester.tap(find.text('Gimnasio'));
    await tester.pumpAndSettle();
    await type(tester, 'goal-count', '9');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('La meta va de 1 a 7 días.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));

    await type(tester, 'goal-count', '3');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect((await named('Gimnasio')).goal, const TrackerGoal(3, GoalPeriod.week));

    await tester.tap(find.text('Gimnasio'));
    await tester.pumpAndSettle();
    await shown(tester, 'goal-period');
    await tester.tap(find.text('al mes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect((await named('Gimnasio')).goal, const TrackerGoal(3, GoalPeriod.month));

    await tester.tap(find.text('Gimnasio'));
    await tester.pumpAndSettle();
    await type(tester, 'goal-count', '');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect((await named('Gimnasio')).goal, isNull);
  });

  testWidgets('elegir emoji buscando en español', (tester) async {
    await open(tester);
    await tester.tap(find.text('Leer'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-emoji')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('emoji-search')), 'cafe');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('emoji-☕')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-tracker')));
    await tester.pumpAndSettle();
    expect((await named('Leer')).emoji, '☕');
  });

  testWidgets('crear categoría desde el editor y mover el tracker a ella', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Leer'));
    await tester.pumpAndSettle();
    await tap(tester, 'add-category');
    await tester.enterText(find.byKey(const ValueKey('category-name')), 'Casa');
    await tester.tap(find.byKey(const ValueKey('save-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-tracker')));
    await tester.pumpAndSettle();

    final casa = (await trackers.categories()).last;
    expect(casa.name, 'Casa');
    expect((await named('Leer')).categoryId, casa.id);
  });

  testWidgets('borrar una categoría pide confirmación y no borra trackers', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('open-categories')));
    await tester.pumpAndSettle();
    final ocio = (await trackers.categories()).last;
    await tester.tap(find.byKey(ValueKey('delete-category-${ocio.id}')));
    await tester.pumpAndSettle();
    expect(find.textContaining('no se borran'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-category')));
    await tester.pumpAndSettle();

    expect((await trackers.categories()).map((c) => c.name), ['Salud']);
    expect((await named('Leer')).categoryId, isNull);
    expect((await trackers.all()).length, 6);
  });
}
