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
      db = await MorciDatabase.open(p.join(dir.path, 'morci.db'),
          factory: databaseFactoryFfi);
      trackers = SqfliteTrackerRepository(db);
      entries = SqfliteEntryRepository(db);
    });
    tearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });

    Future<String> readType(int id) async => (await db
            .rawQuery('SELECT type FROM trackers WHERE id = ?', [id]))
        .first['type'] as String;

    sharedTrackerTests(() => trackers, () => entries, readType);

    test('borrar un tracker se lleva sus registros', () async {
      await trackers.ensureSeeded();
      final active = await trackers.active();
      final agua = active.firstWhere((t) => t.name == 'Agua');
      await entries.save(MorciEntry(
        date: DateTime(2026, 12, 30),
        loggedAt: DateTime(2026, 12, 30, 9),
        logs: [TrackerLog(trackerId: agua.id!, value: 4)],
      ));
      expect(
        Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM entry_logs')),
        1,
      );

      await trackers.delete(agua.id!);
      expect(
        Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM entry_logs')),
        0,
        reason: 'no quedan registros huérfanos',
      );
      // La entrada del día sigue viva: borrar un tracker no borra el día.
      expect((await entries.forDay(DateTime(2026, 12, 30))).length, 1);
      expect((await entries.forDay(DateTime(2026, 12, 30))).first.logs, isEmpty);
    });

    test('archivar conserva el histórico de registros', () async {
      await trackers.ensureSeeded();
      final caca = (await trackers.active()).firstWhere((t) => t.name == 'Caca');
      await entries.save(MorciEntry(
        date: DateTime(2026, 12, 30),
        loggedAt: DateTime(2026, 12, 30, 9),
        logs: [TrackerLog(trackerId: caca.id!, value: 1)],
      ));

      await trackers.archive(caca.id!, true);
      expect(
        Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM entry_logs')),
        1,
        reason: 'archivar no borra lo registrado',
      );
    });

    test('los tipos del spec se guardan con su nombre y se leen igual', () async {
      final nuevos = <Tracker>[];
      for (final tipo in TrackerType.values) {
        nuevos.add(await trackers.save(Tracker(
          name: 'Prueba ${tipo.name}',
          emoji: '✨',
          color: 0xFFA8C3A0,
          type: tipo,
          group: 'Salud',
        )));
      }
      for (var i = 0; i < TrackerType.values.length; i++) {
        final tipo = TrackerType.values[i];
        final id = nuevos[i].id!;
        expect(await readType(id), tipo.name,
            reason: '${tipo.name} se guarda como ${tipo.name}');
        expect((await trackers.all()).firstWhere((t) => t.id == id).type, tipo,
            reason: 'y se lee como ${tipo.name}');
      }
    });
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
  test('los ejemplos se siembran una sola vez', () async {
    await trackers().ensureSeeded();
    await trackers().ensureSeeded();
    final all = await trackers().all();
    expect(all.length, 8, reason: 'sembrar dos veces no duplica');
    expect(all.map((t) => t.name), ['Caca', 'Agua', 'Sueño', 'Energía',
        'Caminar', 'Leer', 'Domino', 'Ordenar']);
    expect(all.map((t) => t.type).toSet(), TrackerType.values.toSet(),
        reason: 'los cuatro tipos del spec están en los ejemplos');
    expect(all.map((t) => t.group).toSet(), {'Salud', 'Ocio', 'Casa'});
    for (final tracker in all) {
      expect(tracker.emoji, isNotEmpty);
      expect(tracker.id, isNotNull);
      expect(tracker.color, greaterThan(0xFF000000),
          reason: 'un color propio, no negro');
    }
  });

  test('active está en su orden y excluye los archivados', () async {
    await trackers().ensureSeeded();
    final active = await trackers().active();
    expect(active.map((t) => t.sortOrder), List.generate(active.length, (i) => i));

    final caca = active.firstWhere((t) => t.name == 'Caca');
    await trackers().archive(caca.id!, true);

    final after = await trackers().active();
    expect(after.length, active.length - 1);
    expect(after.map((t) => t.name), isNot(contains('Caca')));
    final all = await trackers().all();
    expect(all.length, active.length, reason: 'archivado: sigue en `all`');
    expect(all.firstWhere((t) => t.name == 'Caca').archived, isTrue);

    await trackers().archive(caca.id!, false);
    expect((await trackers().active()).length, active.length,
        reason: 'desarchivar lo devuelve');
  });

  test('crear y editar un tracker: todo editable', () async {
    await trackers().ensureSeeded();
    final created = await trackers().save(const Tracker(
      name: 'Sol',
      emoji: '☀️',
      color: 0xFFF2A98F,
      type: TrackerType.yesNo,
      group: 'Ocio',
    ));
    expect(created.id, isNotNull);
    final active = await trackers().active();
    expect(active.last.name, 'Sol', reason: 'entra al final de su lista');

    await trackers().save(created.copyWith(
      name: 'Solear',
      emoji: '🌞',
      color: 0xFF7B83B5,
      group: 'Casa',
      unit: 'min',
    ));
    final edited = (await trackers().active()).firstWhere((t) => t.id == created.id);
    expect(edited.name, 'Solear');
    expect(edited.emoji, '🌞');
    expect(edited.color, 0xFF7B83B5);
    expect(edited.group, 'Casa');
    expect(edited.unit, 'min');
    expect((await trackers().all()).length, 9, reason: 'se añade uno, no dos');
  });

  test('reordenar cambia el orden de la lista', () async {
    await trackers().ensureSeeded();
    final active = await trackers().active();
    final ids = active.map((t) => t.id!).toList();
    final moved = [ids[3], ...ids.sublist(0, 3), ...ids.sublist(4)];

    await trackers().reorder(moved);
    expect((await trackers().active()).map((t) => t.id), moved);
    expect((await trackers().active()).map((t) => t.sortOrder),
        List.generate(moved.length, (i) => i));
  });

  test('borrar un tracker desaparece de la lista', () async {
    await trackers().ensureSeeded();
    final agua = (await trackers().active()).firstWhere((t) => t.name == 'Agua');
    await trackers().delete(agua.id!);
    expect((await trackers().all()).map((t) => t.name), isNot(contains('Agua')));
    expect((await trackers().active()).length, 7);
  });

  test('el tipo se conserva al leer (contra la base)', () async {
    if (readType == null) return;
    await trackers().ensureSeeded();
    final active = await trackers().active();
    final sueno = active.firstWhere((t) => t.name == 'Sueño');
    expect(await readType(sueno.id!), 'duration');
    expect(sueno.unit, 'h');
    expect(trackerValueLabel(sueno, 8), '8 h');
    expect(trackerValueLabel(sueno, 7.5), '7.5 h');
    expect(trackerValueLabel(active.firstWhere((t) => t.name == 'Agua'), 3),
        '3 vasos');
    expect(trackerValueLabel(active.firstWhere((t) => t.name == 'Caca'), 1), 'sí');
    expect(trackerValueLabel(active.firstWhere((t) => t.name == 'Caca'), 0), 'no');
  });

  test('normalizar deja el valor en el rango del tipo', () {
    const Tracker escala = Tracker(
      id: 1,
      name: 'Energía',
      emoji: '⚡',
      color: 0xFFA8C3A0,
      type: TrackerType.scale,
      group: 'Salud',
    );
    const Tracker cuenta = Tracker(
      id: 2,
      name: 'Agua',
      emoji: '💧',
      color: 0xFF7B83B5,
      type: TrackerType.counter,
      group: 'Salud',
      unit: 'vasos',
    );
    const Tracker horas = Tracker(
      id: 3,
      name: 'Sueño',
      emoji: '😴',
      color: 0xFFA79AC7,
      type: TrackerType.duration,
      group: 'Salud',
      unit: 'h',
    );
    expect(normalizeTrackerValue(escala, 6), 5);
    expect(normalizeTrackerValue(escala, 0), 1);
    expect(normalizeTrackerValue(escala, 2.4), 2);
    expect(normalizeTrackerValue(cuenta, -2), 0);
    expect(normalizeTrackerValue(cuenta, 2.6), 3, reason: 'contador entero');
    expect(normalizeTrackerValue(horas, 30), 24.0);
    expect(normalizeTrackerValue(horas, 2.3), 2.5, reason: 'media hora');
    expect(normalizeTrackerValue(horas, -1), 0.0);
  });
}
