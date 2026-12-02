import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:morci/data/database.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('morci-db-test'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<Database> openAt([int? version]) => MorciDatabase.open(
    p.join(dir.path, 'morci.db'),
    factory: databaseFactoryFfi,
    version: version,
  );

  Future<List<String>> columnNames(Database db, String table) async =>
      (await db.rawQuery(
        'PRAGMA table_info($table)',
      )).map((r) => r['name'] as String).toList();

  test('la versión 1 crea trackers, entradas, registros y meta', () async {
    final db = await openAt(1);
    final tables =
        (await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name",
        )).map((r) => r['name'] as String).toList();

    expect(tables, containsAll(['trackers', 'entries', 'entry_logs', 'meta']));
    expect(
      await columnNames(db, 'entries'),
      containsAll(['id', 'date', 'logged_at', 'mood', 'note', 'created_at']),
    );
    expect(await columnNames(db, 'entries'), isNot(contains('updated_at')));
    expect(
      await columnNames(db, 'trackers'),
      containsAll([
        'name',
        'emoji',
        'color',
        'type',
        'grp',
        'unit',
        'archived',
      ]),
    );
    await db.close();
  });

  test(
    'las claves foráneas están activas y borran los registros en cascada',
    () async {
      final db = await openAt();
      expect(
        (await db.rawQuery('PRAGMA foreign_keys')).first['foreign_keys'],
        1,
      );

      final trackerId = await db.insert('trackers', {
        'name': 'Agua',
        'emoji': '💧',
        'color': 0x7B83B5,
        'type': 'counter',
        'unit': 'vasos',
        'sort_order': 0,
        'archived': 0,
        'created_at': '2026-12-30T09:00:00.000',
      });
      final entryId = await db.insert('entries', {
        'date': '2026-12-30',
        'logged_at': '2026-12-30T14:35:00.000',
        'mood': 4,
        'note': 'paseo largo',
        'created_at': '2026-12-30T14:35:00.000',
        'updated_at': '2026-12-30T14:35:00.000',
      });
      await db.insert('entry_logs', {
        'entry_id': entryId,
        'tracker_id': trackerId,
        'value': 3.0,
      });

      // Borrar la entrada se lleva sus registros: no quedan filas huérfanas.
      await db.delete('entries', where: 'id = ?', whereArgs: [entryId]);
      expect(
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM entry_logs'),
        ),
        0,
      );
      await db.close();
    },
  );

  test(
    'v1 -> v2 conserva entradas, registros y trackers y rellena updated_at',
    () async {
      final v1 = await openAt(1);
      final trackerId = await v1.insert('trackers', {
        'name': 'Agua',
        'emoji': '💧',
        'color': 0x7B83B5,
        'type': 'counter',
        'grp': 'Salud',
        'unit': 'vasos',
        'sort_order': 0,
        'archived': 0,
        'created_at': '2026-12-30T09:00:00.000',
      });
      final entryId = await v1.insert('entries', {
        'date': '2026-12-30',
        'logged_at': '2026-12-30T14:35:00.000',
        'mood': 4,
        'note': 'paseo largo',
        'created_at': '2026-12-30T14:35:00.000',
      });
      await v1.insert('entry_logs', {
        'entry_id': entryId,
        'tracker_id': trackerId,
        'value': 3.0,
      });
      await v1.close();

      // Se abre la base antigua con la versión 2: eso es la migración.
      final v2 = await openAt(2);
      expect(await v2.getVersion(), 2);

      final entries = await v2.query('entries');
      expect(entries.length, 1);
      final row = entries.first;
      expect(row['date'], '2026-12-30');
      expect(row['logged_at'], '2026-12-30T14:35:00.000');
      expect(row['mood'], 4);
      expect(row['note'], 'paseo largo');
      expect(row['updated_at'], row['created_at']);

      final logs = await v2.query('entry_logs');
      expect(logs.length, 1);
      expect(logs.first['value'], 3.0);
      expect(logs.first['tracker_id'], trackerId);

      final trackers = await v2.query('trackers');
      expect(trackers.length, 1);
      expect(trackers.first['name'], 'Agua');
      await v2.close();
    },
  );

  test(
    'v2 -> v3 conserva entradas, moods y notas y rehace los trackers',
    () async {
      final v2 = await openAt(2);
      final trackerId = await v2.insert('trackers', {
        'name': 'Agua',
        'emoji': '💧',
        'color': 0x7B83B5,
        'type': 'counter',
        'grp': 'Salud',
        'unit': 'vasos',
        'sort_order': 0,
        'archived': 0,
        'created_at': '2026-12-30T09:00:00.000',
      });
      final entryId = await v2.insert('entries', {
        'date': '2026-12-30',
        'logged_at': '2026-12-30T14:35:00.000',
        'mood': 4,
        'note': 'paseo largo',
        'created_at': '2026-12-30T14:35:00.000',
        'updated_at': '2026-12-30T14:35:00.000',
      });
      await v2.insert('entry_logs', {
        'entry_id': entryId,
        'tracker_id': trackerId,
        'value': 3.0,
      });
      await v2.close();

      final v3 = await openAt(3);
      expect(await v3.getVersion(), 3);

      final entries = await v3.query('entries');
      expect(entries.length, 1, reason: 'las entradas se conservan');
      expect(entries.first['mood'], 4);
      expect(entries.first['note'], 'paseo largo');
      expect(entries.first['logged_at'], '2026-12-30T14:35:00.000');

      // Excepción del spec (fase 2, sin usuarios): trackers y registros se
      // rehacen; los ejemplos nuevos se siembran al abrir la app.
      expect(await v3.query('trackers'), isEmpty);
      expect(await v3.query('entry_logs'), isEmpty);
      expect(await v3.query('categories'), isEmpty);
      expect(
        await columnNames(v3, 'trackers'),
        containsAll(['category_id', 'options']),
      );
      expect(await columnNames(v3, 'trackers'), isNot(contains('grp')));
      await v3.close();
    },
  );

  test('v3 -> v4 añade las metas y conserva trackers y registros', () async {
    final v3 = await openAt(3);
    final trackerId = await v3.insert('trackers', {
      'name': 'Gimnasio',
      'emoji': '🏋️',
      'color': 0x8FA68A,
      'type': 'yesNo',
      'created_at': '2026-12-30T09:00:00.000',
    });
    final entryId = await v3.insert('entries', {
      'date': '2026-12-30',
      'logged_at': '2026-12-30T19:00:00.000',
      'mood': 4,
      'note': 'buen día',
      'created_at': '2026-12-30T19:00:00.000',
      'updated_at': '2026-12-30T19:00:00.000',
    });
    await v3.insert('entry_logs', {
      'entry_id': entryId,
      'tracker_id': trackerId,
      'value': 1,
    });
    await v3.close();

    final v4 = await openAt(4);
    expect(await v4.getVersion(), 4);
    expect(
      await columnNames(v4, 'trackers'),
      containsAll(['goal_count', 'goal_period']),
    );
    final tracker = (await v4.query('trackers')).single;
    expect(tracker['name'], 'Gimnasio');
    expect(tracker['goal_count'], isNull);
    expect(tracker['goal_period'], isNull);
    expect((await v4.query('entries')).single['note'], 'buen día');
    expect((await v4.query('entry_logs')).single['value'], 1);
    await v4.close();
  });

  test('v3: borrar una categoría deja sus trackers sin categoría', () async {
    final db = await openAt();
    final categoryId = await db.insert('categories', {
      'name': 'Casa',
      'sort_order': 0,
    });
    final trackerId = await db.insert('trackers', {
      'name': 'Ordenar',
      'emoji': '🧺',
      'color': 0x8FA68A,
      'type': 'yesNo',
      'category_id': categoryId,
      'created_at': '2026-12-30T09:00:00.000',
    });
    await db.delete('categories', where: 'id = ?', whereArgs: [categoryId]);
    final row =
        (await db.query(
          'trackers',
          where: 'id = ?',
          whereArgs: [trackerId],
        )).single;
    expect(row['category_id'], isNull);
    await db.close();
  });

  test('reabrir la misma versión no toca los datos', () async {
    final db = await openAt();
    await db.insert('entries', {
      'date': '2026-12-29',
      'logged_at': '2026-12-29T08:10:00.000',
      'mood': 2,
      'note': null,
      'created_at': '2026-12-29T08:10:00.000',
      'updated_at': '2026-12-29T08:10:00.000',
    });
    final before = await db.query('entries');
    db.close();

    final again = await openAt();
    final after = await again.query('entries');
    expect(after.length, before.length);
    expect(after.first['mood'], 2);
    expect(after.first['updated_at'], '2026-12-29T08:10:00.000');
    await again.close();
  });

  test('la base nueva ya está en la última versión, con updated_at', () async {
    final db = await openAt();
    expect(await columnNames(db, 'entries'), contains('updated_at'));
    expect(await db.getVersion(), MorciDatabase.latestVersion);
    await db.close();
  });
}
