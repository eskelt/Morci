import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:morci/data/database.dart';
import 'package:morci/data/entry_repository.dart';
import 'package:morci/data/models/entry.dart';
import 'package:morci/data/models/tracker.dart';
import 'package:morci/data/tracker_repository.dart';

void main() {
  sqfliteFfiInit();

  group('sqflite', () {
    late Directory dir;
    late Database db;
    late TrackerRepository trackers;
    late EntryRepository entries;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('morci-trackers-test');
      db = await MorciDatabase.open(
        p.join(dir.path, 'morci.db'),
        factory: databaseFactoryFfi,
      );
      trackers = SqfliteTrackerRepository(db);
      entries = SqfliteEntryRepository(db);
    });
    tearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });

    Future<String> readType(int id) async =>
        (await db.rawQuery('SELECT type FROM trackers WHERE id = ?', [
              id,
            ])).first['type']
            as String;

    sharedTrackerTests(() => trackers, () => entries, readType);

    test('un tracker con registros no se puede borrar de la base', () async {
      // Sin borrado en la app (spec): la base lo impide aunque se intente.
      await trackers.ensureSeeded();
      final caca = (await trackers.active()).firstWhere(
        (t) => t.name == 'Caca',
      );
      await entries.save(
        MorciEntry(
          date: DateTime(2026, 12, 30),
          loggedAt: DateTime(2026, 12, 30, 9),
          logs: [TrackerLog(trackerId: caca.id!, value: 1)],
        ),
      );
      await expectLater(
        db.delete('trackers', where: 'id = ?', whereArgs: [caca.id]),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('la meta se guarda, se cambia y se quita', () async {
      final saved = await trackers.save(
        const Tracker(
          name: 'Gimnasio',
          emoji: '🏋️',
          color: 0xFF8FA68A,
          type: TrackerType.yesNo,
          goal: TrackerGoal(3, GoalPeriod.week),
        ),
      );
      expect(
        (await trackers.all()).single.goal,
        const TrackerGoal(3, GoalPeriod.week),
      );
      await trackers.save(
        saved.copyWith(goal: () => const TrackerGoal(10, GoalPeriod.month)),
      );
      expect(
        (await trackers.all()).single.goal,
        const TrackerGoal(10, GoalPeriod.month),
      );
      await trackers.save(saved.copyWith(goal: () => null));
      expect((await trackers.all()).single.goal, isNull);
    });

    test('las opciones se guardan y se leen igual', () async {
      await trackers.ensureSeeded();
      final sueno = (await trackers.active()).firstWhere(
        (t) => t.name == 'Sueño',
      );
      expect(await readType(sueno.id!), 'options');
      expect(sueno.options, [
        ['Bien', 'Regular', 'Mal'],
        ['Temprano', 'Tarde'],
      ]);
    });

    test('archivar conserva el histórico de registros', () async {
      await trackers.ensureSeeded();
      final caca = (await trackers.active()).firstWhere(
        (t) => t.name == 'Caca',
      );
      await entries.save(
        MorciEntry(
          date: DateTime(2026, 12, 30),
          loggedAt: DateTime(2026, 12, 30, 9),
          logs: [TrackerLog(trackerId: caca.id!, value: 1)],
        ),
      );

      await trackers.archive(caca.id!, true);
      expect(
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM entry_logs'),
        ),
        1,
        reason: 'archivar no borra lo registrado',
      );
    });

    test(
      'los tipos del spec se guardan con su nombre y se leen igual',
      () async {
        final nuevos = <Tracker>[];
        for (final tipo in TrackerType.values) {
          nuevos.add(
            await trackers.save(
              Tracker(
                name: 'Prueba ${tipo.name}',
                emoji: '✨',
                color: 0xFFA8C3A0,
                type: tipo,
              ),
            ),
          );
        }
        for (var i = 0; i < TrackerType.values.length; i++) {
          final tipo = TrackerType.values[i];
          final id = nuevos[i].id!;
          expect(
            await readType(id),
            tipo.name,
            reason: '${tipo.name} se guarda como ${tipo.name}',
          );
          expect(
            (await trackers.all()).firstWhere((t) => t.id == id).type,
            tipo,
            reason: 'y se lee como ${tipo.name}',
          );
        }
      },
    );
  });

  group('memoria', () {
    late TrackerRepository trackers;
    late EntryRepository entries;

    setUp(() {
      trackers = InMemoryTrackerRepository();
      entries = InMemoryEntryRepository();
    });

    sharedTrackerTests(() => trackers, () => entries, null);
  });
}

/// Mismo contrato para las dos implementaciones.
void sharedTrackerTests(
  TrackerRepository Function() trackers,
  EntryRepository Function() entries,
  Future<String> Function(int id)? readType,
) {
  Future<Tracker> named(String name) async =>
      (await trackers().all()).firstWhere((t) => t.name == name);

  test('los ejemplos se siembran una sola vez, con sus categorías', () async {
    await trackers().ensureSeeded();
    await trackers().ensureSeeded();
    final all = await trackers().all();
    expect(all.map((t) => t.name), [
      'Sueño',
      'Energía',
      'Caca',
      'Gimnasio',
      'Caminar',
      'Leer',
    ], reason: 'sembrar dos veces no duplica');
    final categories = await trackers().categories();
    expect(categories.map((c) => c.name), ['Salud', 'Ocio']);
    final salud = categories.first.id, ocio = categories.last.id;
    expect(all.where((t) => t.categoryId == salud).length, 5);
    expect((await named('Leer')).categoryId, ocio);
    expect((await named('Sueño')).type, TrackerType.options);
    expect((await named('Energía')).type, TrackerType.scale);
    for (final name in ['Caca', 'Gimnasio', 'Caminar', 'Leer']) {
      expect((await named(name)).type, TrackerType.yesNo, reason: name);
    }
    for (final tracker in all) {
      expect(tracker.emoji, isNotEmpty);
      expect(tracker.id, isNotNull);
      expect(tracker.color, greaterThan(0xFF000000));
    }
  });

  test('active está en su orden y excluye los archivados', () async {
    await trackers().ensureSeeded();
    final active = await trackers().active();
    expect(
      active.map((t) => t.sortOrder),
      List.generate(active.length, (i) => i),
    );

    final caca = await named('Caca');
    await trackers().archive(caca.id!, true);

    final after = await trackers().active();
    expect(after.length, active.length - 1);
    expect(after.map((t) => t.name), isNot(contains('Caca')));
    final all = await trackers().all();
    expect(all.length, active.length, reason: 'archivado: sigue en `all`');
    expect((await named('Caca')).archived, isTrue);

    await trackers().archive(caca.id!, false);
    expect(
      (await trackers().active()).length,
      active.length,
      reason: 'desarchivar lo devuelve',
    );
  });

  test('crear y editar un tracker: todo editable menos el tipo', () async {
    await trackers().ensureSeeded();
    final ocio = (await trackers().categories()).last;
    final created = await trackers().save(
      Tracker(
        name: 'Agua',
        emoji: '💧',
        color: 0xFF9DBEE0,
        type: TrackerType.counter,
        categoryId: ocio.id,
        unit: 'vasos',
      ),
    );
    expect(created.id, isNotNull);
    expect(
      (await trackers().active()).last.name,
      'Agua',
      reason: 'entra al final',
    );

    final edited = await trackers().save(
      created.copyWith(
        name: 'Agüita',
        emoji: '🥤',
        color: 0xFF8FC79A,
        categoryId: () => null,
        unit: 'botellas',
        type: TrackerType.yesNo,
      ),
    );
    final read = await named('Agüita');
    expect(read.emoji, '🥤');
    expect(read.color, 0xFF8FC79A);
    expect(read.categoryId, isNull, reason: 'a «Sin categoría»');
    expect(read.unit, 'botellas');
    expect(read.type, TrackerType.counter, reason: 'el tipo no cambia');
    expect(edited.type, TrackerType.counter);
    expect((await trackers().all()).length, 7, reason: 'se añade uno, no dos');
  });

  test('reordenar y mover de categoría', () async {
    await trackers().ensureSeeded();
    final ids = (await trackers().active()).map((t) => t.id!).toList();
    final moved = [ids[3], ...ids.sublist(0, 3), ...ids.sublist(4)];

    await trackers().reorder(moved);
    expect((await trackers().active()).map((t) => t.id), moved);
    expect(
      (await trackers().active()).map((t) => t.sortOrder),
      List.generate(moved.length, (i) => i),
    );

    final ocio = (await trackers().categories()).last;
    final caca = await named('Caca');
    await trackers().move(caca.id!, ocio.id);
    expect((await named('Caca')).categoryId, ocio.id);
    await trackers().move(caca.id!, null);
    expect((await named('Caca')).categoryId, isNull);
  });

  test('categorías: crear, renombrar, reordenar', () async {
    await trackers().ensureSeeded();
    final casa = await trackers().saveCategory(
      const TrackerCategory(name: 'Casa'),
    );
    expect((await trackers().categories()).map((c) => c.name), [
      'Salud',
      'Ocio',
      'Casa',
    ], reason: 'entra al final');

    await trackers().saveCategory(casa.copyWith(name: 'Hogar'));
    final cats = await trackers().categories();
    expect(cats.map((c) => c.name), ['Salud', 'Ocio', 'Hogar']);

    await trackers().reorderCategories([cats[2].id!, cats[0].id!, cats[1].id!]);
    expect((await trackers().categories()).map((c) => c.name), [
      'Hogar',
      'Salud',
      'Ocio',
    ]);
  });

  test('borrar una categoría no toca sus trackers ni sus registros', () async {
    await trackers().ensureSeeded();
    final salud = (await trackers().categories()).first;
    final caca = await named('Caca');
    await entries().save(
      MorciEntry(
        date: DateTime(2026, 12, 30),
        loggedAt: DateTime(2026, 12, 30, 9),
        logs: [TrackerLog(trackerId: caca.id!, value: 1)],
      ),
    );
    final before = await trackers().all();

    await trackers().deleteCategory(salud.id!);
    expect((await trackers().categories()).map((c) => c.name), ['Ocio']);
    final after = await trackers().all();
    expect(after.length, before.length, reason: 'ningún tracker se borra');
    for (final t in before.where((t) => t.categoryId == salud.id)) {
      final now = after.firstWhere((a) => a.id == t.id);
      expect(now.categoryId, isNull, reason: '${t.name}: «Sin categoría»');
      expect(now.name, t.name);
      expect(now.type, t.type);
    }
    expect(
      (await entries().forDay(DateTime(2026, 12, 30))).single.logs.single,
      TrackerLog(trackerId: caca.id!, value: 1),
    );
  });

  test('normalizar deja el valor en el rango del tipo', () {
    const escala = Tracker(
      id: 1,
      name: 'E',
      emoji: '⚡',
      color: 1,
      type: TrackerType.scale,
    );
    const cuenta = Tracker(
      id: 2,
      name: 'A',
      emoji: '💧',
      color: 1,
      type: TrackerType.counter,
    );
    const horas = Tracker(
      id: 3,
      name: 'H',
      emoji: '⏱️',
      color: 1,
      type: TrackerType.duration,
    );
    const opciones = Tracker(
      id: 4,
      name: 'Sueño',
      emoji: '😴',
      color: 1,
      type: TrackerType.options,
      options: [
        ['Bien', 'Regular', 'Mal'],
        ['Temprano', 'Tarde'],
      ],
    );
    expect(normalizeTrackerValue(escala, 6), 5);
    expect(normalizeTrackerValue(escala, 0), 1);
    expect(normalizeTrackerValue(escala, 2.4), 2);
    expect(normalizeTrackerValue(cuenta, -2), 0);
    expect(normalizeTrackerValue(cuenta, 2.6), 3, reason: 'contador entero');
    expect(normalizeTrackerValue(horas, 30), 24.0);
    expect(normalizeTrackerValue(horas, 2.3), 2.5, reason: 'media hora');
    expect(normalizeTrackerValue(horas, -1), 0.0);
    // Opciones: 3 en el primer grupo existe; 4 no (sólo hay 3), ni 3 en el
    // segundo (sólo hay 2).
    expect(
      normalizeTrackerValue(opciones, const OptionChoice(3, 2).encode()),
      const OptionChoice(3, 2).encode(),
    );
    expect(
      normalizeTrackerValue(opciones, const OptionChoice(4, 3).encode()),
      OptionChoice.none.encode(),
    );
  });

  test('las opciones: una por grupo, los grupos se combinan', () {
    const sueno = Tracker(
      name: 'Sueño',
      emoji: '😴',
      color: 1,
      type: TrackerType.options,
      options: [
        ['Bien', 'Regular', 'Mal'],
        ['Temprano', 'Tarde'],
      ],
    );
    var c = OptionChoice.none.toggle(0, 0); // Bien
    expect(trackerValueLabel(sueno, c.encode()), 'Bien');
    c = c.toggle(1, 0); // + Temprano
    expect(trackerValueLabel(sueno, c.encode()), 'Bien · Temprano');
    c = c.toggle(0, 1); // Regular sustituye a Bien
    expect(trackerValueLabel(sueno, c.encode()), 'Regular · Temprano');
    c = c.toggle(0, 1); // tocar otra vez la quita
    expect(
      trackerValueLabel(sueno, c.encode()),
      'Temprano',
      reason: 'un grupo puede quedar sin elegir',
    );
    c = c.toggle(1, 0);
    expect(c.isEmpty, isTrue);
    for (var a = 0; a <= 4; a++) {
      for (var b = 0; b <= 4; b++) {
        expect(
          OptionChoice.decode(OptionChoice(a, b).encode()),
          OptionChoice(a, b),
        );
      }
    }
  });
}
