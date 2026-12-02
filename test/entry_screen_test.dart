import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:morci/app.dart';
import 'package:morci/data/entry_repository.dart';
import 'package:morci/data/models/tracker.dart';
import 'package:morci/data/tracker_repository.dart';
import 'package:morci/features/entries/entry_composer.dart';
import 'package:morci/features/entries/entry_screen.dart';
import 'package:morci/features/entries/mood_faces.dart';
import 'package:morci/features/settings/settings_controller.dart';
import 'package:morci/features/update/update_check_store.dart';
import 'package:morci/features/update/update_checker.dart';
import 'package:morci/features/update/update_coordinator.dart';
import 'package:morci/features/update/update_controller.dart';
import 'package:morci/features/update/version_source.dart';

import 'support/test_trackers.dart';

/// El "ahora" del borrador, fijo: los días futuros se prueban de verdad.
class TestClock {
  DateTime now = DateTime(2026, 11, 25, 10, 0);
}

Future<MorciApp> buildApp({
  required EntryRepository entries,
  required TrackerRepository trackers,
  required EntryComposer composer,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsController(SharedPreferencesSettingsStore(prefs));
  await settings.load();

  const versionSource = FixedVersionSource('1.0.0');
  final updates = UpdateController(
    coordinator: UpdateCoordinator(
      checker: UpdateChecker(MockClient((_) async => http.Response('{}', 200))),
      versionSource: versionSource,
      store: MemoryUpdateCheckStore(),
    ),
    versionSource: versionSource,
  );

  return MorciApp(
    settings: settings,
    updates: updates,
    entries: entries,
    trackers: trackers,
    composer: composer,
  );
}

void main() {
  late InMemoryEntryRepository entries;
  late InMemoryTrackerRepository trackers;
  late TestClock clock;
  late EntryComposer composer;

  setUp(() async {
    entries = InMemoryEntryRepository();
    trackers = InMemoryTrackerRepository();
    await seedWithExtras(trackers);
    clock = TestClock();
    composer = EntryComposer(
      entries: entries,
      trackers: trackers,
      clock: () => clock.now,
    );
  });

  /// Abre la pantalla en una pantalla de teléfono alta y estrecha (360x800).
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      await buildApp(entries: entries, trackers: trackers, composer: composer),
    );
    await tester.pumpAndSettle();
  }

  double pixels(WidgetTester tester, Finder scrollable) =>
      tester.state<ScrollableState>(scrollable).position.pixels;

  /// La lista es perezosa: lo que está fuera se descarta. Se vuelve arriba del
  /// todo y se baja en pasos de casi una pantalla, y lo encontrado se deja justo
  /// dentro del área visible (sin mandarlo al borde de arriba, que descartaría
  /// las filas que la prueba necesita ver después).
  Future<Finder> reveal(WidgetTester tester, Finder target) async {
    final scrollable = find.byType(Scrollable).first;
    final viewport = tester.getRect(scrollable);
    final step = viewport.height - 40;

    for (var i = 0; i < 20; i++) {
      if (pixels(tester, scrollable) == 0) break;
      await tester.drag(scrollable, Offset(0, step));
      await tester.pumpAndSettle();
    }

    for (var i = 0; i < 20; i++) {
      if (target.evaluate().isNotEmpty) {
        final rect = tester.getRect(target);
        if (rect.top >= viewport.top && rect.bottom <= viewport.bottom) {
          return target;
        }
        final dy =
            rect.bottom > viewport.bottom
                ? viewport.bottom - rect.bottom
                : viewport.top - rect.top;
        await tester.drag(scrollable, Offset(0, dy));
        await tester.pumpAndSettle();
        continue;
      }
      final before = pixels(tester, scrollable);
      await tester.drag(scrollable, Offset(0, -step));
      await tester.pumpAndSettle();
      if (pixels(tester, scrollable) == before) break; // fondo
    }
    return target;
  }

  /// Acerca un texto y devuelve su finder, listo para comprobarlo.
  Future<Finder> revealText(WidgetTester tester, String text) =>
      reveal(tester, find.text(text));

  Future<void> tapKey(WidgetTester tester, String key) async {
    final target = await reveal(tester, find.byKey(ValueKey(key)));
    await tester.tap(target);
    await tester.pump();
  }

  /// Toca «Guardar» y deja ver el aviso; luego lo quita para seguir limpio.
  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('save-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> clearToast(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'la pantalla arranca con las cinco caras, los grupos y los ejemplos',
    (tester) async {
      await open(tester);

      for (final level in [1, 2, 3, 4, 5]) {
        expect(
          find.byKey(ValueKey('face-$level')),
          findsOneWidget,
          reason: 'la cara $level está en la pantalla',
        );
      }
      expect(find.textContaining('dos toques'), findsOneWidget);
      expect(find.textContaining('Hoy'), findsOneWidget);
      expect(find.textContaining('25 de noviembre de 2026'), findsOneWidget);
      expect(find.text('10:00'), findsOneWidget);

      // Todo empieza en "no registrado", y hoy está vacío.
      expect(find.text('Todavía no hay nada registrado hoy.'), findsOneWidget);
      expect(await entries.count(), 0, reason: 'nada registrado al abrir');

      // Trackers sembrados: grupos y ejemplos, todos en la pantalla.
      for (final group in ['Salud', 'Ocio']) {
        await reveal(tester, find.text(group));
        expect(
          find.text(group),
          findsOneWidget,
          reason: 'el grupo $group se ve',
        );
      }
      const seeded = <int, String>{
        1: 'Sueño',
        2: 'Energía',
        3: 'Caca',
        4: 'Gimnasio',
        5: 'Caminar',
        6: 'Leer',
        7: 'Agua',
        8: 'Siesta',
      };
      for (final entry in seeded.entries) {
        final row = find.byKey(ValueKey('row-${entry.key}'));
        await reveal(tester, row);
        expect(
          find.descendant(of: row, matching: find.text(entry.value)),
          findsOneWidget,
          reason: 'el tracker ${entry.value} está sembrado',
        );
        expect(
          find.descendant(of: row, matching: find.text('No registrado')),
          findsOneWidget,
          reason: 'la fila ${entry.value} empieza en "no registrado"',
        );
      }

      await reveal(tester, find.byKey(const ValueKey('note-field')));
      expect(find.text('Nota (opcional)'), findsOneWidget);
    },
  );

  testWidgets('la cara se elige con el primer toque y se marca', (
    tester,
  ) async {
    await open(tester);

    await tapKey(tester, 'face-3');

    expect(composer.mood, 3);
    expect(
      tester.widget<MoodFace>(find.byKey(const ValueKey('face-3'))).selected,
      isTrue,
    );
    expect(
      tester.widget<MoodFace>(find.byKey(const ValueKey('face-4'))).selected,
      isFalse,
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('face-3'))),
      containsSemantics(label: 'Normal'),
      reason: 'la cara se nombra en español',
    );
    expect(
      find.textContaining('Guardado ✓'),
      findsNothing,
      reason: 'la cara sola no guarda: son dos toques',
    );
    expect(await entries.count(), 0);

    await reveal(tester, find.text('Todavía no hay nada registrado hoy.'));
    expect(find.text('Todavía no hay nada registrado hoy.'), findsOneWidget);
  });

  testWidgets('el segundo toque («Guardar») registra la cara', (tester) async {
    await open(tester);

    await tapKey(tester, 'face-4');
    await save(tester);

    expect(find.text('Guardado ✓'), findsOneWidget);
    expect(await entries.count(), 1);
    final saved = (await entries.forDay(DateTime(2026, 11, 25))).first;
    expect(saved.mood, 4);
    expect(
      saved.loggedAt,
      DateTime(2026, 11, 25, 10, 0),
      reason: 'la fecha y la hora se guardan solas',
    );

    await clearToast(tester);
    await revealText(tester, 'Hoy: 1 entrada');
    expect(find.text('Hoy: 1 entrada'), findsOneWidget);
    expect(
      find.text('10:00'),
      findsWidgets,
      reason: 'la hora registrada se ve',
    );
    expect(find.text('sin trackers'), findsOneWidget);

    // El borrador se limpia: la cara queda desmarcada para la siguiente.
    expect(composer.mood, isNull);
    final face = await reveal(tester, find.byKey(const ValueKey('face-4')));
    expect(tester.widget<MoodFace>(face).selected, isFalse);
  });

  testWidgets('guardar sin nada avisa, y no crea entrada', (tester) async {
    await open(tester);
    await save(tester);

    expect(find.text('Toca una cara o un tracker primero.'), findsOneWidget);
    expect(await entries.count(), 0);
    await clearToast(tester);
  });

  testWidgets('un tracker solo se guarda sin cara', (tester) async {
    await open(tester);

    await tapKey(tester, 'inc-7');
    expect(find.text('1 vasos'), findsOneWidget);

    await save(tester);
    expect(find.text('Guardado ✓'), findsOneWidget);
    final saved = (await entries.forDay(DateTime(2026, 11, 25))).first;
    expect(saved.mood, isNull, reason: 'el mood es opcional');
    expect(saved.logs, [TrackerLog(trackerId: 7, value: 1)]);

    await clearToast(tester);
    await revealText(tester, 'Hoy: 1 entrada');
    expect(find.text('Hoy: 1 entrada'), findsOneWidget);
    expect(find.text('1 tracker'), findsOneWidget);
  });

  testWidgets('sí/no: tocar la fila la marca y la resalta; otra vez, la '
      'desmarca', (tester) async {
    await open(tester);

    final row = await reveal(tester, find.byKey(const ValueKey('log-3')));
    expect(find.descendant(of: row, matching: find.text('No registrado')),
        findsOneWidget);

    await tester.tap(row);
    await tester.pump();
    expect(composer.draftLogs[3], 1);
    expect(find.descendant(of: row, matching: find.text('hecho')),
        findsOneWidget);
    expect(find.descendant(of: row, matching: find.byIcon(Icons.check_circle)),
        findsOneWidget);

    await tester.tap(row);
    await tester.pump();
    expect(composer.draftLogs[3], isNull, reason: 'sin «no»: se desmarca');
    expect(find.descendant(of: row, matching: find.text('No registrado')),
        findsOneWidget);
  });

  testWidgets('escala, valor rápido y contador se pueden desmarcar', (
    tester,
  ) async {
    await open(tester);

    await tapKey(tester, 'scale-2-4');
    expect(composer.draftLogs[2], 4);
    await tapKey(tester, 'scale-2-4');
    expect(composer.draftLogs[2], isNull, reason: 'otra vez el mismo: se quita');

    await tapKey(tester, 'quick-8-2.0');
    expect(composer.draftLogs[8], 2);
    await tapKey(tester, 'quick-8-2.0');
    expect(composer.draftLogs[8], isNull);

    await tapKey(tester, 'inc-7');
    expect(find.byKey(const ValueKey('clear-7')), findsOneWidget);
    await tapKey(tester, 'clear-7');
    expect(composer.draftLogs[7], isNull);
    expect(find.byKey(const ValueKey('clear-7')), findsNothing);
  });

  testWidgets(
    'el cero de un contador se ve como cero, no como "No registrado"',
    (tester) async {
      await open(tester);

      await tapKey(tester, 'dec-7');

      expect(composer.draftLogs[7], 0);
      expect(find.text('0 vasos'), findsOneWidget);

      await save(tester);
      expect(find.text('Guardado ✓'), findsOneWidget);
      final saved = (await entries.forDay(DateTime(2026, 11, 25))).first;
      expect(
        saved.logs.single.value,
        0,
        reason: 'el cero registrado se guarda',
      );
      await clearToast(tester);
    },
  );

  testWidgets('la escala 1..5 se elige tocando los puntos', (tester) async {
    await open(tester);

    await reveal(tester, find.byKey(const ValueKey('scale-2-3')));
    for (var i = 1; i <= 5; i++) {
      final size = tester.getSize(find.byKey(ValueKey('scale-2-$i')));
      expect(
        size.height,
        greaterThanOrEqualTo(48),
        reason: 'área táctil mínima de Android: 48 dp',
      );
      expect(size.width, greaterThanOrEqualTo(48));
    }

    await tapKey(tester, 'scale-2-3');
    expect(composer.draftLogs[2], 3);

    await tapKey(tester, 'scale-2-5');
    expect(composer.draftLogs[2], 5, reason: 'un toque cambia el valor');

    await save(tester);
    expect(
      (await entries.forDay(DateTime(2026, 11, 25))).first.logs.single.value,
      5,
    );
    await clearToast(tester);
  });

  testWidgets(
    'la duración: valores rápidos de un toque y ajuste de media hora',
    (tester) async {
      await open(tester);

      await tapKey(tester, 'quick-8-8.0');
      expect(composer.draftLogs[8], 8, reason: 'un toque: 8 h');

      await tapKey(tester, 'dec-8');
      expect(composer.draftLogs[8], 7.5);

      await tapKey(tester, 'inc-8');
      await tapKey(tester, 'inc-8');
      expect(composer.draftLogs[8], 8.5);
      final row = find.byKey(const ValueKey('row-8'));
      expect(
        find.descendant(of: row, matching: find.text('8.5 h')),
        findsOneWidget,
      );
    },
  );

  testWidgets('opciones: una por grupo, los grupos se combinan', (
    tester,
  ) async {
    await open(tester);

    await tapKey(tester, 'option-1-0-0'); // Bien
    await tapKey(tester, 'option-1-1-0'); // Temprano
    final row = find.byKey(const ValueKey('row-1'));
    expect(
      find.descendant(of: row, matching: find.text('Bien · Temprano')),
      findsOneWidget,
    );

    await tapKey(tester, 'option-1-0-1'); // Regular sustituye a Bien
    expect(
      find.descendant(of: row, matching: find.text('Regular · Temprano')),
      findsOneWidget,
    );

    await tapKey(tester, 'option-1-1-0'); // quitar Temprano
    expect(
      find.descendant(of: row, matching: find.text('Regular')),
      findsWidgets,
    );

    await save(tester);
    final saved = (await entries.forDay(DateTime(2026, 11, 25))).first;
    expect(
      saved.logs.single,
      TrackerLog(trackerId: 1, value: const OptionChoice(2, 0).encode()),
    );
    await clearToast(tester);
  });

  testWidgets('el lápiz de Trackers abre la gestión', (tester) async {
    await open(tester);
    await tapKey(tester, 'edit-trackers');
    await tester.pumpAndSettle();
    expect(find.text('Nuevo tracker'), findsOneWidget);
  });

  testWidgets('la nota es opcional y se guarda con la entrada', (tester) async {
    await open(tester);

    await tapKey(tester, 'face-5');
    final note = await reveal(tester, find.byKey(const ValueKey('note-field')));
    await tester.enterText(note, 'tarde tranquila');
    await save(tester);

    final saved = (await entries.forDay(DateTime(2026, 11, 25))).first;
    expect(saved.note, 'tarde tranquila');

    await clearToast(tester);
    await revealText(tester, 'Hoy: 1 entrada');
    expect(find.text('Hoy: 1 entrada'), findsOneWidget);
    expect(
      find.text('tarde tranquila'),
      findsOneWidget,
      reason: 'la nota se ve en la lista de hoy',
    );
  });

  testWidgets('la fecha se edita con el selector, y un día futuro se rechaza', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('date-button')));
    await tester.pumpAndSettle();
    expect(
      find.byType(DatePickerDialog),
      findsOneWidget,
      reason: 'la fecha es editable con el selector',
    );

    // Ayer (24 de noviembre) sí se puede: la fecha cambia.
    await tester.tap(find.text('24'));
    await tester.pump();
    await tester.tap(find.text('ACEPTAR'));
    await tester.pumpAndSettle();

    expect(composer.date, DateTime(2026, 11, 24));
    expect(find.textContaining('24 de noviembre de 2026'), findsOneWidget);

    // Un día futuro al reloj del borrador se rechaza y avisa: la fecha no cambia.
    await tester.tap(find.byKey(const ValueKey('date-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('26'));
    await tester.pump();
    await tester.tap(find.text('ACEPTAR'));
    await tester.pump();
    expect(find.text('No se puede registrar un día futuro.'), findsOneWidget);
    await clearToast(tester);

    expect(composer.date, DateTime(2026, 11, 24));
    expect(await entries.count(), 0);
  });

  testWidgets('la hora se edita con el selector, y una hora futura se rechaza', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('time-button')));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(composer.time, const TimeOfDay(hour: 10, minute: 0));

    // Una hora futura al reloj del borrador se rechaza igual que un día futuro.
    expect(composer.setTime(const TimeOfDay(hour: 11, minute: 0)), isFalse);
    expect(composer.setTime(const TimeOfDay(hour: 9, minute: 30)), isTrue);
    expect(composer.draftDateTime, DateTime(2026, 11, 25, 9, 30));
  });

  testWidgets('lo registrado hoy se ve con su hora, y se puede borrar', (
    tester,
  ) async {
    await open(tester);

    await tapKey(tester, 'face-2');
    await save(tester);
    await clearToast(tester);

    await revealText(tester, 'Hoy: 1 entrada');
    expect(find.text('Hoy: 1 entrada'), findsOneWidget);
    expect(find.text('10:00'), findsWidgets);

    final del = await reveal(tester, find.byKey(const ValueKey('delete-1')));
    await tester.tap(del);
    await tester.pumpAndSettle();

    expect(await entries.count(), 0);
    await revealText(tester, 'Todavía no hay nada registrado hoy.');
    expect(find.text('Todavía no hay nada registrado hoy.'), findsOneWidget);
    expect(find.byKey(const ValueKey('delete-1')), findsNothing);
  });

  testWidgets(
    'varias entradas el mismo día se listan de la más reciente a la más antigua',
    (tester) async {
      await open(tester);

      await tapKey(tester, 'face-3');
      await save(tester);
      await clearToast(tester);

      composer.setTime(const TimeOfDay(hour: 9, minute: 0));
      composer.selectMood(5);
      await save(tester);
      await clearToast(tester);

      await revealText(tester, 'Hoy: 2 entradas');
      expect(find.text('Hoy: 2 entradas'), findsOneWidget);
      expect(composer.todayEntries.map((e) => e.loggedAt.hour), [10, 9]);
      expect(find.text('10:00'), findsWidgets);
      expect(find.text('09:00'), findsWidgets);
    },
  );

  testWidgets('la pantalla de hoy es la primera de la navegación', (
    tester,
  ) async {
    await open(tester);
    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.byType(MoodFace), findsNWidgets(5));
    expect(find.text('¿Cómo estás hoy?'), findsOneWidget);
  });
}
