import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'default_trackers.dart';
import 'models/tracker.dart';

/// Acceso a trackers y categorías. Los ejemplos se siembran en el primer
/// arranque y son editables. Los trackers no se borran: se archivan.
abstract interface class TrackerRepository {
  /// Siembra los ejemplos (categorías y trackers) si no hay ningún tracker;
  /// no repite ni borra nada.
  Future<void> ensureSeeded();

  /// Trackers activos, en su orden.
  Future<List<Tracker>> active();

  /// Todos, incluidos los archivados.
  Future<List<Tracker>> all();

  /// Inserta (id `null`, entra al final) o actualiza; devuelve el guardado.
  /// El tipo de un tracker existente no cambia (spec): se conserva el
  /// guardado.
  Future<Tracker> save(Tracker tracker);

  Future<void> archive(int id, bool archived);

  /// El orden de [ids] se convierte en `sort_order`.
  Future<void> reorder(List<int> ids);

  /// Mueve el tracker a [categoryId] (`null`: «Sin categoría»).
  Future<void> move(int id, int? categoryId);

  /// Categorías, en su orden. «Sin categoría» no está: es `categoryId` null.
  Future<List<TrackerCategory>> categories();

  /// Inserta (id `null`, entra al final) o renombra.
  Future<TrackerCategory> saveCategory(TrackerCategory category);

  Future<void> reorderCategories(List<int> ids);

  /// Borra la categoría; sus trackers pasan a «Sin categoría», intactos.
  Future<void> deleteCategory(int id);
}

class SqfliteTrackerRepository implements TrackerRepository {
  SqfliteTrackerRepository(this._db);

  final Database _db;

  @override
  Future<void> ensureSeeded() => _db.transaction((txn) async {
    final count = Sqflite.firstIntValue(
      await txn.rawQuery('SELECT COUNT(*) FROM trackers'),
    );
    if (count == null || count > 0) return;
    final ids = <String, int>{};
    for (final (name, _) in defaultTrackers()) {
      ids[name] ??= await _insertCategory(txn, name);
    }
    var order = 0;
    for (final (category, tracker) in defaultTrackers()) {
      await txn.insert(
        'trackers',
        _row(
          tracker.copyWith(categoryId: () => ids[category], sortOrder: order++),
        ),
      );
    }
  });

  @override
  Future<List<Tracker>> active() => _read(includeArchived: false);

  @override
  Future<List<Tracker>> all() => _read(includeArchived: true);

  @override
  Future<Tracker> save(Tracker tracker) async {
    if (tracker.id == null) {
      final next = await _next(_db, 'trackers');
      final saved = tracker.copyWith(sortOrder: next);
      final id = await _db.insert('trackers', _row(saved));
      return saved.copyWith(id: id);
    }
    final stored = await _db.query(
      'trackers',
      columns: ['type'],
      where: 'id = ?',
      whereArgs: [tracker.id],
    );
    final kept =
        stored.isEmpty
            ? tracker
            : tracker.copyWith(
              type: trackerTypeFromName(stored.single['type'] as String),
            );
    final row = _row(kept)..remove('created_at');
    await _db.update('trackers', row, where: 'id = ?', whereArgs: [tracker.id]);
    return kept;
  }

  @override
  Future<void> archive(int id, bool archived) => _db.update(
    'trackers',
    {'archived': archived ? 1 : 0},
    where: 'id = ?',
    whereArgs: [id],
  );

  @override
  Future<void> reorder(List<int> ids) => _setOrder('trackers', ids);

  @override
  Future<void> move(int id, int? categoryId) => _db.update(
    'trackers',
    {'category_id': categoryId},
    where: 'id = ?',
    whereArgs: [id],
  );

  @override
  Future<List<TrackerCategory>> categories() async => [
    for (final row in await _db.query(
      'categories',
      orderBy: 'sort_order ASC, id ASC',
    ))
      TrackerCategory(
        id: row['id'] as int,
        name: row['name'] as String,
        sortOrder: row['sort_order'] as int,
      ),
  ];

  @override
  Future<TrackerCategory> saveCategory(TrackerCategory category) async {
    if (category.id == null) {
      final next = await _next(_db, 'categories');
      final id = await _db.insert('categories', {
        'name': category.name,
        'sort_order': next,
      });
      return category.copyWith(id: id, sortOrder: next);
    }
    await _db.update(
      'categories',
      {'name': category.name},
      where: 'id = ?',
      whereArgs: [category.id],
    );
    return category;
  }

  @override
  Future<void> reorderCategories(List<int> ids) => _setOrder('categories', ids);

  @override
  Future<void> deleteCategory(int id) => _db.transaction((txn) async {
    // Explícito, aunque la clave foránea ya hace SET NULL.
    await txn.update(
      'trackers',
      {'category_id': null},
      where: 'category_id = ?',
      whereArgs: [id],
    );
    await txn.delete('categories', where: 'id = ?', whereArgs: [id]);
  });

  Future<int> _insertCategory(Transaction txn, String name) async => txn.insert(
    'categories',
    {'name': name, 'sort_order': await _next(txn, 'categories')},
  );

  static Future<int> _next(DatabaseExecutor db, String table) async =>
      (Sqflite.firstIntValue(
            await db.rawQuery('SELECT MAX(sort_order) FROM $table'),
          ) ??
          -1) +
      1;

  Future<void> _setOrder(String table, List<int> ids) async {
    final batch = _db.batch();
    for (var i = 0; i < ids.length; i++) {
      batch.update(
        table,
        {'sort_order': i},
        where: 'id = ?',
        whereArgs: [ids[i]],
      );
    }
    await batch.commit(noResult: true);
  }

  Map<String, Object?> _row(Tracker tracker) => {
    'name': tracker.name,
    'emoji': tracker.emoji,
    'color': tracker.color,
    'type': tracker.type.name,
    'category_id': tracker.categoryId,
    'unit': tracker.unit,
    'options': jsonEncode(tracker.options),
    'sort_order': tracker.sortOrder,
    'archived': tracker.archived ? 1 : 0,
    'goal_count': tracker.goal?.count,
    'goal_period': tracker.goal?.period.name,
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
          categoryId: row['category_id'] as int?,
          unit: row['unit'] as String,
          options: [
            for (final group in jsonDecode(row['options'] as String) as List)
              [for (final option in group as List) option as String],
          ],
          sortOrder: row['sort_order'] as int,
          archived: (row['archived'] as int) != 0,
          goal: switch ((row['goal_count'], row['goal_period'])) {
            (final int count, final String period) when count > 0 =>
              TrackerGoal(count, GoalPeriod.values.byName(period)),
            _ => null,
          },
        ),
    ];
  }
}

/// Implementación en memoria, para tests y builds de prueba.
class InMemoryTrackerRepository implements TrackerRepository {
  final List<Tracker> _items = <Tracker>[];
  final List<TrackerCategory> _categories = <TrackerCategory>[];
  int _nextId = 1;
  int _nextCategoryId = 1;

  @override
  Future<void> ensureSeeded() async {
    if (_items.isNotEmpty) return;
    final ids = <String, int>{};
    for (final (name, _) in defaultTrackers()) {
      ids[name] ??= (await saveCategory(TrackerCategory(name: name))).id!;
    }
    for (final (category, tracker) in defaultTrackers()) {
      await save(tracker.copyWith(categoryId: () => ids[category]));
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
      final saved = tracker.copyWith(id: _nextId++, sortOrder: _nextOrder());
      _items.add(saved);
      return saved;
    }
    final i = _items.indexWhere((t) => t.id == tracker.id);
    if (i < 0) return tracker;
    final kept = tracker.copyWith(type: _items[i].type);
    _items[i] = kept;
    return kept;
  }

  @override
  Future<void> archive(int id, bool archived) async =>
      _update(id, (t) => t.copyWith(archived: archived));

  @override
  Future<void> reorder(List<int> ids) async {
    for (var i = 0; i < ids.length; i++) {
      _update(ids[i], (t) => t.copyWith(sortOrder: i));
    }
  }

  @override
  Future<void> move(int id, int? categoryId) async =>
      _update(id, (t) => t.copyWith(categoryId: () => categoryId));

  @override
  Future<List<TrackerCategory>> categories() async =>
      List.of(_categories)..sort(
        (a, b) =>
            a.sortOrder != b.sortOrder
                ? a.sortOrder.compareTo(b.sortOrder)
                : a.id!.compareTo(b.id!),
      );

  @override
  Future<TrackerCategory> saveCategory(TrackerCategory category) async {
    if (category.id == null) {
      final next =
          _categories.isEmpty
              ? 0
              : _categories
                      .map((c) => c.sortOrder)
                      .reduce((a, b) => a > b ? a : b) +
                  1;
      final saved = category.copyWith(id: _nextCategoryId++, sortOrder: next);
      _categories.add(saved);
      return saved;
    }
    final i = _categories.indexWhere((c) => c.id == category.id);
    if (i >= 0) _categories[i] = _categories[i].copyWith(name: category.name);
    return category;
  }

  @override
  Future<void> reorderCategories(List<int> ids) async {
    for (var i = 0; i < ids.length; i++) {
      final index = _categories.indexWhere((c) => c.id == ids[i]);
      if (index >= 0) {
        _categories[index] = _categories[index].copyWith(sortOrder: i);
      }
    }
  }

  @override
  Future<void> deleteCategory(int id) async {
    _categories.removeWhere((c) => c.id == id);
    for (final t in _items.where((t) => t.categoryId == id).toList()) {
      _update(t.id!, (t) => t.copyWith(categoryId: () => null));
    }
  }

  int _nextOrder() =>
      _items.isEmpty
          ? 0
          : _items.map((t) => t.sortOrder).reduce((a, b) => a > b ? a : b) + 1;

  void _update(int id, Tracker Function(Tracker) change) {
    final i = _items.indexWhere((t) => t.id == id);
    if (i >= 0) _items[i] = change(_items[i]);
  }

  List<Tracker> _sorted(Iterable<Tracker> source) =>
      source.toList()..sort(
        (a, b) =>
            a.sortOrder != b.sortOrder
                ? a.sortOrder.compareTo(b.sortOrder)
                : a.id!.compareTo(b.id!),
      );
}
