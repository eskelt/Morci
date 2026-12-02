import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:morci/data/entry_repository.dart';
import 'package:morci/data/models/entry.dart';
import 'package:morci/data/models/tracker.dart';
import 'package:morci/data/tracker_repository.dart';
import 'package:morci/features/entries/entry_composer.dart';

import 'support/test_trackers.dart';

/// El "ahora" fijo del borrador: los días futuros se prueban de verdad.
final DateTime _now = DateTime(2026, 12, 30, 14, 35);

void main() {
  late InMemoryEntryRepository entries;
  late InMemoryTrackerRepository trackers;
  late EntryComposer composer;

  Tracker byName(String name) =>
      composer.activeTrackers.firstWhere((t) => t.name == name);

  setUp(() async {
    entries = InMemoryEntryRepository();
    trackers = InMemoryTrackerRepository();
    await seedWithExtras(trackers);
    composer = EntryComposer(
      entries: entries,
      trackers: trackers,
      clock: () => _now,
    );
    await composer.load();
  });

  test('el progreso de la meta cuenta los días de la semana en curso', () async {
    final gym = byName('Gimnasio');
    await trackers.save(
      gym.copyWith(goal: () => const TrackerGoal(2, GoalPeriod.week)),
    );
    // Lunes 28 (esta semana) y domingo 27 (la anterior).
    for (final day in [28, 27]) {
      await entries.save(
        MorciEntry(
          date: DateTime(2026, 12, day),
          loggedAt: DateTime(2026, 12, day, 9),
          logs: [TrackerLog(trackerId: gym.id!, value: 1)],
        ),
      );
    }
    await composer.load();
    expect(composer.goalProgress(gym.id!), 1);
    expect(composer.goalProgress(byName('Leer').id!), isNull);

    composer.toggleDone(byName('Gimnasio'));
    await composer.save();
    expect(composer.goalProgress(gym.id!), 2);
  });

  test('load siembra los ejemplos y los carga en su orden', () async {
    final active = composer.activeTrackers;
    expect(active.length, 8, reason: '6 ejemplos y 2 de prueba');
    expect(active.first.name, 'Sueño');
    expect(composer.sections.map((s) => s.title), ['Salud', 'Ocio']);
    expect(composer.sections.first.trackers.map((t) => t.name), [
      'Sueño',
      'Energía',
      'Caca',
      'Gimnasio',
      'Caminar',
      'Agua',
      'Siesta',
    ]);
  });

  test('la cara y el toque de guardar: dos toques, una entrada', () async {
    expect(composer.canSave, isFalse);
    expect(await composer.save(), ComposeResult.nothingToSave);
    expect(await entries.count(), 0);

    composer.selectMood(4);
    expect(composer.mood, 4);
    expect(composer.canSave, isTrue);

    expect(await composer.save(), ComposeResult.saved);
    final day = await entries.forDay(DateTime(2026, 12, 30));
    expect(day.length, 1);
    expect(day.first.mood, 4);
    // La hora se guarda automáticamente con la del momento.
    expect(day.first.loggedAt, DateTime(2026, 12, 30, 14, 35));

    // El borrador se limpia tras guardar: el segundo toque no repite la cara.
    expect(composer.mood, isNull);
    expect(composer.draftLogs, isEmpty);
    expect(composer.todayEntries.length, 1);
  });

  test('un tracker sin mood se guarda solo', () async {
    composer.setTrackerValue(byName('Agua').id!, 2);
    expect(composer.mood, isNull);

    expect(await composer.save(), ComposeResult.saved);
    final saved = (await entries.forDay(DateTime(2026, 12, 30))).first;
    expect(saved.mood, isNull);
    expect(saved.logs.length, 1);
    expect(saved.logs.first.value, 2);
  });

  test('la nota es opcional y se guarda limpia', () async {
    composer.setNote('   ');
    composer.selectMood(3);
    expect(await composer.save(), ComposeResult.saved);
    expect((await entries.forDay(DateTime(2026, 12, 30))).first.note, isNull);

    composer.setNote('  paseo largo  ');
    composer.selectMood(5);
    await composer.save();
    final day = await entries.forDay(DateTime(2026, 12, 30));
    expect(day.first.note, 'paseo largo');
    expect(day.first.loggedAt.hour, 14);
  });

  test('sí/no es un interruptor: hecho <-> no registrado', () async {
    final caca = byName('Caca');
    final id = caca.id!;
    expect(composer.draftLogs[id], isNull, reason: 'no registrado al empezar');

    composer.toggleDone(caca);
    expect(composer.draftLogs[id], 1, reason: 'hecho');
    composer.toggleDone(caca);
    expect(composer.draftLogs[id], isNull, reason: 'no hay «no»: se desmarca');

    composer.toggleDone(caca);
    expect(await composer.save(), ComposeResult.saved);
    final logs = (await entries.forDay(DateTime(2026, 12, 30))).first.logs;
    expect(logs.single.value, 1);
  });

  test('cualquier valor se puede desmarcar', () {
    final energia = byName('Energía').id!;
    composer.toggleValue(energia, 3);
    expect(composer.draftLogs[energia], 3);
    composer.toggleValue(energia, 4);
    expect(composer.draftLogs[energia], 4, reason: 'otro valor lo cambia');
    composer.toggleValue(energia, 4);
    expect(composer.draftLogs[energia], isNull, reason: 'el mismo lo quita');

    final agua = byName('Agua').id!;
    composer.bumpCounter(agua, 2);
    composer.setTrackerValue(agua, null);
    expect(composer.draftLogs[agua], isNull, reason: 'la ✕ del contador');
    expect(composer.canSave, isFalse);
  });

  test('el cero de un contador no es "no registrado"', () async {
    final agua = byName('Agua');
    final id = agua.id!;

    composer.bumpCounter(id, -1);
    expect(composer.draftLogs[id], 0, reason: '0 vasos registrado se queda 0');
    expect(composer.canSave, isTrue);

    composer.setTrackerValue(id, null);
    expect(composer.draftLogs[id], isNull);
    expect(
      composer.canSave,
      isFalse,
      reason: 'volver a no registrado no guarda',
    );

    composer.bumpCounter(id, 3);
    expect(composer.draftLogs[id], 3);
    composer.bumpCounter(id, -3);
    expect(composer.draftLogs[id], 0);
  });

  test('la escala se queda en 1..5 y la duración en medias horas y 0..24', () {
    final energia = byName('Energía');
    composer.setTrackerValue(energia.id!, 6);
    expect(composer.draftLogs[energia.id!], 5);
    composer.setTrackerValue(energia.id!, 0);
    expect(
      composer.draftLogs[energia.id!],
      1,
      reason: 'la escala empieza en 1: 0 no es un valor de escala',
    );

    final sueno = byName('Siesta');
    composer.bumpDuration(sueno.id!, 1);
    expect(composer.draftLogs[sueno.id!], 1.0);
    composer.bumpDuration(sueno.id!, 0.5);
    expect(composer.draftLogs[sueno.id!], 1.5, reason: 'pasos de media hora');
    composer.bumpDuration(sueno.id!, 40);
    expect(
      composer.draftLogs[sueno.id!],
      24.0,
      reason: 'el día tiene 24 horas',
    );
    composer.bumpDuration(sueno.id!, -40);
    expect(composer.draftLogs[sueno.id!], 0.0);
  });

  test('los días futuros se rechazan y avisan', () async {
    expect(composer.setDate(DateTime(2026, 12, 31)), isFalse);
    expect(composer.lastError, 'No se puede registrar un día futuro.');
    expect(composer.date, DateTime(2026, 12, 30), reason: 'la fecha no cambia');

    // Ayer sí se puede: la fecha y la hora se editan.
    expect(composer.setDate(DateTime(2026, 12, 29)), isTrue);
    expect(composer.lastError, isNull);
    expect(composer.setDate(DateTime(2026, 12, 29, 20, 30)), isTrue);
    expect(composer.date, DateTime(2026, 12, 29));

    composer.selectMood(2);
    expect(await composer.save(), ComposeResult.saved);
    final saved = (await entries.forDay(DateTime(2026, 12, 29))).first;
    expect(
      saved.loggedAt,
      DateTime(2026, 12, 29, 14, 35),
      reason: 'la hora elegida se guarda con la fecha editada',
    );
  });

  test('una hora futura se rechaza', () {
    expect(composer.setTime(const TimeOfDay(hour: 15, minute: 0)), isFalse);
    expect(composer.lastError, 'No se puede registrar un día futuro.');
    expect(composer.time, const TimeOfDay(hour: 14, minute: 35));

    expect(composer.setTime(const TimeOfDay(hour: 8, minute: 10)), isTrue);
    expect(composer.draftDateTime, DateTime(2026, 12, 30, 8, 10));
  });

  test('el borrador se guarda con la fecha y hora editadas', () async {
    composer.setDate(DateTime(2026, 12, 20));
    composer.setTime(const TimeOfDay(hour: 21, minute: 45));
    composer.selectMood(1);
    await composer.save();

    expect(await entries.forDay(DateTime(2026, 12, 20)), hasLength(1));
    expect(
      (await entries.forDay(DateTime(2026, 12, 20))).first.loggedAt,
      DateTime(2026, 12, 20, 21, 45),
    );
    expect(await entries.forDay(DateTime(2026, 12, 30)), isEmpty);
  });

  test('varias entradas el mismo día, y borrar una deja las demás', () async {
    composer.selectMood(3);
    await composer.save();
    composer.setTime(const TimeOfDay(hour: 9, minute: 0));
    composer.setTrackerValue(byName('Agua').id!, 1);
    await composer.save();

    expect(composer.todayEntries, hasLength(2));
    expect(
      composer.todayEntries.first.loggedAt.hour,
      14,
      reason: 'la más reciente primero',
    );

    // Se borra la que se creó primero (la de las 14:00): queda la otra.
    final creadaPrimera = composer.todayEntries.first.id!;
    await composer.deleteEntry(creadaPrimera);
    expect(composer.todayEntries, hasLength(1));
    expect(
      composer.todayEntries.first.loggedAt.hour,
      9,
      reason: 'queda la entrada restante',
    );
    expect(await entries.count(), 1);
  });

  test('el tracker archivado deja de estar disponible', () async {
    final caca = byName('Caca');
    await trackers.archive(caca.id!, true);
    await composer.load();

    expect(composer.activeTrackers.map((t) => t.name), isNot(contains('Caca')));
    expect(composer.sections.map((s) => s.title), ['Salud', 'Ocio']);
    expect(composer.sections.first.trackers.length, 6);
  });

  test('la entrada en la base conserva fecha, hora, mood y trackers', () async {
    composer.selectMood(5);
    composer.setTrackerValue(byName('Energía').id!, 4);
    composer.bumpDuration(byName('Siesta').id!, 1);
    composer.setNote('tarde tranquila');
    await composer.save();

    final saved = (await entries.forDay(DateTime(2026, 12, 30))).first;
    expect(saved.date, DateTime(2026, 12, 30));
    expect(dayKey(saved.date), '2026-12-30');
    expect(saved.mood, 5);
    expect(saved.note, 'tarde tranquila');
    expect(saved.logs.length, 2);
    expect(saved.hasContent, isTrue);
    expect(trackerValueLabel(byName('Agua'), 3), '3 vasos');
    expect(trackerValueLabel(byName('Siesta'), 7.5), '7.5 h');
    expect(trackerValueLabel(byName('Caca'), 1), 'hecho');
    expect(trackerValueLabel(byName('Caca'), 0), 'no hecho',
        reason: 'un «no» antiguo se lee como no hecho');
    expect(trackerValueLabel(byName('Energía'), 4), '4');
  });

  group('la fecha y hora siguen al reloj', () {
    late DateTime now;
    late EntryComposer live;

    setUp(() async {
      now = DateTime(2026, 12, 30, 10, 0);
      live = EntryComposer(
        entries: entries,
        trackers: trackers,
        clock: () => now,
      );
      await live.load();
    });

    test('sin tocar la hora, se guarda con el momento de guardar', () async {
      now = DateTime(2026, 12, 30, 18, 15);
      live.selectMood(4);
      await live.save();
      expect(
        (await entries.forDay(DateTime(2026, 12, 30))).single.loggedAt,
        DateTime(2026, 12, 30, 18, 15),
      );
    });

    test(
      'con la app abierta de un día a otro, se guarda en el día nuevo',
      () async {
        now = DateTime(2026, 12, 31, 9, 0);
        live.selectMood(3);
        await live.save();
        expect(await entries.forDay(DateTime(2026, 12, 30)), isEmpty);
        expect((await entries.forDay(DateTime(2026, 12, 31))).single.mood, 3);
      },
    );

    test(
      'tras guardar una hora editada, la siguiente vuelve a ser "ahora"',
      () async {
        expect(live.setTime(const TimeOfDay(hour: 8, minute: 0)), isTrue);
        live.selectMood(2);
        await live.save();
        expect(
          (await entries.forDay(DateTime(2026, 12, 30))).single.loggedAt,
          DateTime(2026, 12, 30, 8, 0),
        );

        now = DateTime(2026, 12, 30, 12, 30);
        live.selectMood(5);
        await live.save();
        expect(
          (await entries.forDay(DateTime(2026, 12, 30))).first.loggedAt,
          DateTime(2026, 12, 30, 12, 30),
        );
        expect(live.time, const TimeOfDay(hour: 12, minute: 30));
      },
    );

    test('guardar en un día anterior no cambia la lista de hoy', () async {
      expect(live.setDate(DateTime(2026, 12, 29)), isTrue);
      live.selectMood(4);
      await live.save();
      expect(live.todayEntries, isEmpty, reason: 'la lista es la de hoy');
      expect(live.date, DateTime(2026, 12, 30));
    });
  });

  group('editar una entrada', () {
    test('cargar, cambiar y guardar actualiza la misma entrada', () async {
      composer.selectMood(2);
      composer.toggleDone(byName('Caca'));
      composer.setNote('antes');
      await composer.save();
      final original = (await entries.forDay(DateTime(2026, 12, 30))).single;

      final editor = EntryComposer(
        entries: entries,
        trackers: trackers,
        clock: () => _now,
      )..startEditing(original);
      await editor.load();
      expect(editor.isEditing, isTrue);
      expect(editor.mood, 2);
      expect(editor.note, 'antes');
      expect(editor.draftLogs, {byName('Caca').id!: 1});

      editor.selectMood(4);
      editor.setNote('después');
      expect(await editor.save(), ComposeResult.saved);

      final after = await entries.forDay(DateTime(2026, 12, 30));
      expect(after, hasLength(1), reason: 'actualiza, no crea otra');
      expect(after.single.id, original.id);
      expect(after.single.mood, 4);
      expect(after.single.note, 'después');
      expect(after.single.loggedAt, original.loggedAt, reason: 'la hora se queda');
    });

    test('lo registrado en un tracker archivado no se pierde al editar',
        () async {
      final caca = byName('Caca');
      composer.toggleDone(caca);
      composer.selectMood(3);
      await composer.save();
      await trackers.archive(caca.id!, true);
      final original = (await entries.forDay(DateTime(2026, 12, 30))).single;

      final editor = EntryComposer(
        entries: entries,
        trackers: trackers,
        clock: () => _now,
      )..startEditing(original);
      await editor.load();
      expect(editor.activeTrackers.map((t) => t.name), contains('Caca'));
      editor.selectMood(5);
      await editor.save();
      expect((await entries.forDay(DateTime(2026, 12, 30))).single.logs,
          [TrackerLog(trackerId: caca.id!, value: 1)]);
    });

    test('añadir a un día pasado usa ese día', () async {
      final editor = EntryComposer(
        entries: entries,
        trackers: trackers,
        clock: () => _now,
      )..startOnDay(DateTime(2026, 12, 20));
      await editor.load();
      expect(editor.isEditing, isFalse);
      editor.selectMood(3);
      await editor.save();
      expect(await entries.forDay(DateTime(2026, 12, 20)), hasLength(1));
    });
  });
}
