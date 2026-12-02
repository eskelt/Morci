import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:morci/data/entry_repository.dart';
import 'package:morci/data/models/entry.dart';
import 'package:morci/data/models/tracker.dart';
import 'package:morci/data/tracker_repository.dart';
import 'package:morci/features/entries/entry_composer.dart';
import 'package:morci/features/stats/stats_screen.dart';

import 'support/test_trackers.dart';

/// Ahora fijo: miércoles 25 de noviembre de 2026, 10:00.
DateTime now() => DateTime(2026, 11, 25, 10);

void main() {
  late InMemoryEntryRepository entries;
  late InMemoryTrackerRepository trackers;

  // Ids: 1 Sueño, 2 Energía, 3 Caca, 4 Gimnasio, 5 Caminar, 6 Leer,
  // 7 Agua, 8 Siesta.
  setUp(() async {
    entries = InMemoryEntryRepository();
    trackers = InMemoryTrackerRepository();
    await seedWithExtras(trackers);
    final gym = (await trackers.all()).firstWhere((t) => t.id == 4);
    await trackers.save(
      gym.copyWith(goal: () => const TrackerGoal(3, GoalPeriod.week)),
    );
    Future<void> add(int day, {int? mood, Map<int, double> logs = const {}}) =>
        entries.save(
          MorciEntry(
            date: DateTime(2026, 11, day),
            loggedAt: DateTime(2026, 11, day, 9),
            mood: mood,
            logs: [
              for (final l in logs.entries)
                TrackerLog(trackerId: l.key, value: l.value),
            ],
          ),
        );
    // Caminar (5) los días buenos; los otros, sin caminar.
    for (var d = 10; d <= 14; d++) {
      await add(d, mood: 5, logs: {5: 1});
    }
    for (var d = 15; d <= 19; d++) {
      await add(d, mood: 2);
    }
    await add(23, mood: 4, logs: {4: 1});
    await add(24, logs: {4: 1});
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<EntryRepository>.value(value: entries),
          Provider<TrackerRepository>.value(value: trackers),
          ChangeNotifierProvider<EntryComposer>.value(
            value: EntryComposer(
              entries: entries,
              trackers: trackers,
              clock: now,
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: StatsScreen(clock: now)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<Finder> shown(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    // Las filas van dentro de tarjetas: ya existen aunque estén fuera.
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    return finder;
  }

  testWidgets('mood medio del periodo y cambio de periodo', (tester) async {
    await open(tester);
    expect(find.byKey(const ValueKey('mood-trend')), findsOneWidget);
    expect(find.text('Media de los últimos 30 días: 3,5'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('period-week')));
    await tester.pumpAndSettle();
    expect(find.text('Media de los últimos 7 días: 3,0'), findsOneWidget);
  });

  testWidgets('la meta muestra su progreso', (tester) async {
    await open(tester);
    await shown(tester, find.byKey(const ValueKey('stats-goal-4')));
    expect(find.text('2 de 3 esta semana'), findsOneWidget);
    expect(find.text('3 veces por semana'), findsOneWidget);
  });

  testWidgets('qué acompaña a un buen día, sin afirmar causas', (
    tester,
  ) async {
    await open(tester);
    await shown(tester, find.byKey(const ValueKey('good-day-5')));
    expect(find.textContaining('no causas'), findsOneWidget);
    expect(find.text('con 5,0 · sin 2,3'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('good-day-3')),
        matching: find.text('Faltan datos'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('la ficha de un tracker: frecuencia, rachas y semana', (
    tester,
  ) async {
    await open(tester);
    final tile = await shown(
      tester,
      find.byKey(const ValueKey('stats-tracker-4')),
    );
    expect(
      find.descendant(of: tile, matching: find.text('2 días de los últimos 30')),
      findsOneWidget,
    );
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('2 días de los últimos 30'), findsOneWidget);
    expect(find.text('Ahora: 2 días'), findsOneWidget);
    expect(find.text('Meta: 3 veces por semana'), findsOneWidget);
    expect(find.byKey(const ValueKey('weekday-0')), findsOneWidget);
  });
}
