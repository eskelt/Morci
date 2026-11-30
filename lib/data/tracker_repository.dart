import 'package:sqflite/sqflite.dart';

import 'default_trackers.dart';
import 'models/tracker.dart';

/// Acceso a los trackers. Los ejemplos iniciales se siembran en el primer
/// arranque y son editables.
abstract interface class TrackerRepository {
  /// Siembra los ejemplos en el primer arranque; no repite ni borra nada.
  Future<void> ensureSeeded();

  /// Trackers activos, en su orden.
  Future<List<Tracker>> active();

  /// Todos, incluidos los archivados.
  Future<List<Tracker>> all();

  /// Inserta (id `null`) o actualiza; devuelve el tracker guardado.
  Future<Tracker> save(Tracker tracker);

  Future<void> archive(int id, bool archived);

  /// Reordena: el orden de [ids] se convierte en `sort_order`.
  Future<void> reorder(List<int> ids);

  /// Borra el tracker y sus registros.
  Future<void> delete(int id);
}

class SqfliteTrackerRepository implements TrackerRepository {
  SqfliteTrackerRepository(this._db);

  final Database _db;

  @override
  Future<void> ensureSeeded() async {
    final count = Sqflite.firstIntValue(
      await _db.rawQuery('SELECT COUNT(*) FROM trackers'),
    );
    if (count == null || count > 0) return;
    final batch = _db.batch();
    var order = 0;
    for (final tracker in defaultTrackers()) {
      batch.insert('trackers', _row(tracker, order++));
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<Tracker>> active() => _read(includeArchived: false);

  @override
  Future<List<Tracker>> all() => _read(includeArchived: true);

  @override
  Future<Tracker> save(Tracker tracker) async {
    if (tracker.id == null) {
      // Un tracker nuevo entra al final de su lista.
      final next = (Sqflite.firstIntValue(
            await _db.rawQuery('SELECT MAX(sort_order) FROM trackers'),
          ) ??
              -1) +
          1;
      final id = await _db.insert('trackers', _row(tracker, next));
      return tracker.copyWith(id: id, sortOrder: next);
    }
    final row = _row(tracker, tracker.sortOrder);
    await _db.update('trackers', row, where: 'id = ?', whereArgs: [tracker.id]);
    return tracker;
  }

  @override
  Future<void> archive(int id, bool archived) => _db.update(
        'trackers',
        {'archived': archived ? 1 : 0},
        where: 'id = ?',
        whereArgs: [id],
      );

  @override
  Future<void> reorder(List<int> ids) async {
    final batch = _db.batch();
    for (var i = 0; i < ids.length; i++) {
      batch.update(
        'trackers',
        {'sort_order': i},
        where: 'id = ?',
        whereArgs: [ids[i]],
      );
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> delete(int id) async {
    await _db.delete('entry_logs', where: 'tracker_id = ?', whereArgs: [id]);
    await _db.delete('trackers', where: 'id = ?', whereArgs: [id]);
  }

  Map<String, Object?> _row(Tracker tracker, int order) => {
        'name': tracker.name,
        'emoji': tracker.emoji,
        'color': tracker.color,
        'type': tracker.type.name,
        'grp': tracker.group,
        'unit': tracker.unit,
        'sort_order': tracker.sortOrder == 0 && tracker.id == null
            ? order
            : tracker.sortOrder,
        'archived': tracker.archived ? 1 : 0,
        'created_at': DateTime.now().toIso8601String(),
      };

  Future<List<Tracker>> _read({required bool includeArchived}) async {
    final rows = await _db.query(
      'trackers',
      where: includeArchived ? null : 'archived = 0',
      orderBy: 'sort_order ASC, id ASC',
    );
    return [
      for (final row in rows)
        Tracker(
          id: row['id'] as int,
          name: row['name'] as String,
          emoji: row['emoji'] as String,
          color: row['color'] as int,
          type: trackerTypeFromName(row['type'] as String),
          group: row['grp'] as String,
          unit: row['unit'] as String,
          sortOrder: row['sort_order'] as int,
          archived: (row['archived'] as int) != 0,
        ),
    ];
  }
}

/// Implementación en memoria, para tests y builds de prueba.
class InMemoryTrackerRepository implements TrackerRepository {
  final List<Tracker> _items = <Tracker>[];
  int _nextId = 1;

  @override
  Future<void> ensureSeeded() async {
    if (_items.isNotEmpty) return;
    var order = 0;
    for (final tracker in defaultTrackers()) {
      _items.add(tracker.copyWith(id: _nextId++, sortOrder: order++));
    }
  }

  @override
  Future<List<Tracker>> active() async =>
      _sorted(_items.where((t) => !t.archived));

  @override
  Future<List<Tracker>> all() async => _sorted(_items);

  @override
  Future<Tracker> save(Tracker tracker) async {
    if (tracker.id == null) {
      // Un tracker nuevo entra al final de su lista.
      final saved = tracker.copyWith(id: _nextId++, sortOrder: _items.length);
      _items.add(saved);
      return saved;
    }
    final i = _items.indexWhere((t) => t.id == tracker.id);
    if (i >= 0) _items[i] = tracker;
    return tracker;
  }

  @override
  Future<void> archive(int id, bool archived) async {
    final i = _items.indexWhere((t) => t.id == id);
    if (i >= 0) _items[i] = _items[i].copyWith(archived: archived);
  }

  @override
  Future<void> reorder(List<int> ids) async {
    for (var i = 0; i < ids.length; i++) {
      final tracker = _items.firstWhere((t) => t.id == ids[i]);
      final index = _items.indexOf(tracker);
      _items[index] = tracker.copyWith(sortOrder: i);
    }
  }

  @override
  Future<void> delete(int id) async {
    _items.removeWhere((t) => t.id == id);
  }

  List<Tracker> _sorted(Iterable<Tracker> source) {
    final list = source.toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return List<Tracker>.from(list);
  }
}
