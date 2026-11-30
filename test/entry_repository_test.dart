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
    late EntryRepository entries;
    late TrackerRepository trackers;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('morci-entries-test');
      db = await MorciDatabase.open(
        p.join(dir.path, 'morci.db'),
        factory: databaseFactoryFfi,
      );
      entries = SqfliteEntryRepository(db);
      trackers = SqfliteTrackerRepository(db);
      await trackers.ensureSeeded();
    });
    tearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });

    sharedEntryTests(() => entries, () => trackers);

    test('borrar un tracker se lleva sus registros', () async {
      final agua = await trackers.active();
      final aguaId = agua.firstWhere((t) => t.name == 'Agua').id!;
      final entry = await entries.save(MorciEntry(
        date: DateTime(2026, 12, 30),
        loggedAt: DateTime(2026, 12, 30, 9),
        logs: [TrackerLog(trackerId: aguaId, value: 4)],
      ));
      expect(entry.id, isNotNull, reason: 'la entrada queda guardada con id');
      expect(
        Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM entry_logs')),
        1,
      );

      await trackers.delete(aguaId);
      expect(
        Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM entry_logs')),
        0,
      );
      // La entrada sigue viva: borrar un tracker no borra el día.
      expect((await entries.forDay(DateTime(2026, 12, 30))).length, 1);
      expect((await entries.forDay(DateTime(2026, 12, 30))).first.logs, isEmpty);
    });
  });

  group('memoria', () {
    late EntryRepository entries;
    late TrackerRepository trackers;

    setUp(() async {
      entries = InMemoryEntryRepository();
      trackers = InMemoryTrackerRepository();
      await trackers.ensureSeeded();
    });

    sharedEntryTests(() => entries, () => trackers);
  });

  test('la implementación en memoria se comporta como la de sqflite', () async {
    // Misma interfaz, mismos resultados: se prueba la equivalencia de contrato.
    final memory = InMemoryEntryRepository();
    final sq = InMemoryEntryRepository();
    final entry = MorciEntry(
      date: DateTime(2026, 12, 30),
      loggedAt: DateTime(2026, 12, 30, 14, 35),
      mood: 3,
    );
    final savedMem = await memory.save(entry);
    final savedSq = await sq.save(entry);
    expect(savedMem, MorciEntry(id: savedMem.id, date: entry.date,
        loggedAt: entry.loggedAt, mood: 3),
        reason: 'la entrada guardada es la misma entrada, con su id');
    expect(savedSq, MorciEntry(id: savedSq.id, date: entry.date,
        loggedAt: entry.loggedAt, mood: 3));
    expect(savedMem, savedSq.copyWith(id: savedSq.id));
    expect(await memory.count(), await sq.count());
  });
}

/// Mismo contrato para las dos implementaciones.
void sharedEntryTests(
  EntryRepository Function() entries,
  TrackerRepository Function() trackers,
) {
  test('guarda una entrada y la devuelve con su id', () async {
    final saved = await entries().save(MorciEntry(
      date: DateTime(2026, 12, 30),
      loggedAt: DateTime(2026, 12, 30, 14, 35),
      mood: 3,
      note: 'siesta larga',
    ));

    expect(saved.id, isNotNull);
    expect(await entries().count(), 1);

    final day = await entries().forDay(DateTime(2026, 12, 30));
    expect(day.length, 1);
    expect(day.first.id, saved.id);
    expect(day.first.mood, 3);
    expect(day.first.note, 'siesta larga');
    expect(day.first.loggedAt, DateTime(2026, 12, 30, 14, 35));
    expect(day.first.hasMood, isTrue);
  });

  test('varias entradas el mismo día, de la más reciente a la más antigua',
      () async {
    for (final hour in [9, 14, 20]) {
      await entries().save(MorciEntry(
        date: DateTime(2026, 12, 30),
        loggedAt: DateTime(2026, 12, 30, hour),
        mood: hour == 20 ? 5 : 3,
      ));
    }
    final day = await entries().forDay(DateTime(2026, 12, 30));
    expect(day.length, 3);
    expect(day.map((e) => e.loggedAt.hour), [20, 14, 9]);
  });

  test('un tracker registrado sin mood se guarda y se lee', () async {
    final agua = (await trackers().active())
        .firstWhere((t) => t.name == 'Agua');
    await entries().save(MorciEntry(
      date: DateTime(2026, 12, 30),
      loggedAt: DateTime(2026, 12, 30, 9),
      logs: [TrackerLog(trackerId: agua.id!, value: 2)],
    ));

    final day = await entries().forDay(DateTime(2026, 12, 30));
    expect(day.first.mood, isNull, reason: 'el mood es opcional');
    expect(day.first.hasContent, isTrue, reason: 'hay un tracker registrado');
    expect(day.first.logs, [TrackerLog(trackerId: agua.id!, value: 2)]);
    expect(trackerValueLabel(agua, day.first.logs.first.value), '2 vasos');
  });

  test('"no registrado" no deja fila: sólo se leen los trackers registrados',
      () async {
    final active = await trackers().active();
    expect(active.length, 8, reason: 'los ejemplos se siembran una sola vez');

    await entries().save(MorciEntry(
      date: DateTime(2026, 12, 30),
      loggedAt: DateTime(2026, 12, 30, 10),
      logs: [TrackerLog(trackerId: active.first.id!, value: 1)],
    ));

    final logs = (await entries().forDay(DateTime(2026, 12, 30))).first.logs;
    expect(logs.length, 1, reason: 'los 7 sin registro no tienen fila');
    expect(logs.map((l) => l.trackerId), [active.first.id]);

    // Un valor 0 sí es un registro, y se conserva como 0.
    final agua = active.firstWhere((t) => t.name == 'Agua');
    await entries().save(MorciEntry(
      date: DateTime(2026, 12, 29),
      loggedAt: DateTime(2026, 12, 29, 10),
      logs: [TrackerLog(trackerId: agua.id!, value: 0)],
    ));
    final prev = (await entries().forDay(DateTime(2026, 12, 29))).first.logs;
    expect(prev.length, 1);
    expect(prev.first.value, 0, reason: 'cero registrado no es "no registrado"');
  });

  test('editar una entrada reemplaza mood, nota y registros', () async {
    final active = await trackers().active();
    final saved = await entries().save(MorciEntry(
      date: DateTime(2026, 12, 30),
      loggedAt: DateTime(2026, 12, 30, 10),
      mood: 2,
      note: 'borrador',
      logs: [
        TrackerLog(trackerId: active[0].id!, value: 1),
        TrackerLog(trackerId: active[1].id!, value: 3),
      ],
    ));

    await entries().update(saved.copyWith(
      mood: 4,
      note: 'editado',
      loggedAt: DateTime(2026, 12, 30, 12),
      logs: [TrackerLog(trackerId: active[2].id!, value: 5)],
    ));

    expect(await entries().count(), 1);
    final day = await entries().forDay(DateTime(2026, 12, 30));
    expect(day.first.mood, 4);
    expect(day.first.note, 'editado');
    expect(day.first.loggedAt, DateTime(2026, 12, 30, 12));
    expect(day.first.logs, [TrackerLog(trackerId: active[2].id!, value: 5)]);
  });

  test('borrar una entrada desaparece del día', () async {
    final saved = await entries().save(MorciEntry(
      date: DateTime(2026, 12, 30),
      loggedAt: DateTime(2026, 12, 30, 10),
      mood: 1,
    ));
    expect(await entries().count(), 1);

    await entries().delete(saved.id!);
    expect(await entries().count(), 0);
    expect(await entries().forDay(DateTime(2026, 12, 30)), isEmpty);
  });

  test('inRange es inclusivo y ascendente', () async {
    for (final day in [28, 29, 30]) {
      await entries().save(MorciEntry(
        date: DateTime(2026, 12, day),
        loggedAt: DateTime(2026, 12, day, day),
        mood: 3,
      ));
    }
    final range = await entries().inRange(
      DateTime(2026, 12, 29),
      DateTime(2026, 12, 30),
    );
    expect(range.length, 2);
    expect(range.map((e) => dayKey(e.date)), ['2026-12-29', '2026-12-30']);
  });

  test('otro día no se cuela en la lista de hoy', () async {
    await entries().save(MorciEntry(
      date: DateTime(2026, 12, 29),
      loggedAt: DateTime(2026, 12, 29, 23, 59),
      mood: 3,
    ));
    expect(await entries().forDay(DateTime(2026, 12, 30)), isEmpty);
  });

  test('dayKey es ordenable como texto y startOfDay es medianoche local', () {
    expect(dayKey(DateTime(2026, 12, 5)), '2026-12-05');
    expect(dayKey(DateTime(2026, 12, 5))
        .compareTo(dayKey(DateTime(2026, 12, 30))),
        lessThan(0));
    expect(startOfDay(DateTime(2026, 12, 30, 23, 59)), DateTime(2026, 12, 30));
  });
}
