import 'package:sqflite/sqflite.dart';

import 'models/entry.dart';
import 'models/tracker.dart';

/// Acceso a las entradas. La implementación de producción es sqflite; los
/// tests usan `sqflite_common_ffi` y la app de pruebas, la de memoria.
abstract interface class EntryRepository {
  /// Inserta una entrada y devuelve la guardada con su `id`.
  Future<MorciEntry> save(MorciEntry entry);

  /// Reemplaza la entrada con el mismo `id` (fecha, hora, mood, trackers, nota).
  Future<void> update(MorciEntry entry);

  Future<void> delete(int id);

  /// Entradas del día, de la más reciente a la más antigua.
  Future<List<MorciEntry>> forDay(DateTime day);

  /// Entradas de `from` a `to` (inclusive), por fecha ascendente.
  Future<List<MorciEntry>> inRange(DateTime from, DateTime to);

  Future<int> count();
}

class SqfliteEntryRepository implements EntryRepository {
  SqfliteEntryRepository(this._db);

  final Database _db;

  @override
  Future<MorciEntry> save(MorciEntry entry) async {
    final now = DateTime.now().toIso8601String();
    final id = await _db.insert('entries', _row(entry, now));
    await _writeLogs(id, entry.logs);
    return entry.copyWith(id: id);
  }

  @override
  Future<void> update(MorciEntry entry) async {
    final now = DateTime.now().toIso8601String();
    await _db.update(
      'entries',
      _row(entry, now),
      where: 'id = ?',
      whereArgs: [entry.id],
    );
    await _db.delete('entry_logs', where: 'entry_id = ?', whereArgs: [entry.id]);
    await _writeLogs(entry.id!, entry.logs);
    // (`id` es obligatorio al editar: la entrada ya está guardada.)
  }

  @override
  Future<void> delete(int id) async {
    await _db.delete('entry_logs', where: 'entry_id = ?', whereArgs: [id]);
    await _db.delete('entries', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<List<MorciEntry>> forDay(DateTime day) =>
      _query('date = ?', [dayKey(day)], orderBy: 'logged_at DESC, id DESC');

  @override
  Future<List<MorciEntry>> inRange(DateTime from, DateTime to) =>
      _query(
        'date >= ? AND date <= ?',
        [dayKey(from), dayKey(to)],
        orderBy: 'date ASC, logged_at ASC, id ASC',
      );

  @override
  Future<int> count() async =>
      Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM entries')) ??
      0;

  Map<String, Object?> _row(MorciEntry entry, String now) => {
        'date': dayKey(entry.date),
        'logged_at': entry.loggedAt.toIso8601String(),
        'mood': entry.mood,
        'note': entry.note,
        // `created_at` se llena al insertar; `updated_at` es la última edición.
        'created_at': now,
        'updated_at': now,
      };

  Future<void> _writeLogs(int entryId, List<TrackerLog> logs) async {
    final batch = _db.batch();
    for (final log in logs) {
      batch.insert(
        'entry_logs',
        {'entry_id': entryId, 'tracker_id': log.trackerId, 'value': log.value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<MorciEntry>> _query(
    String where,
    List<Object?> args, {
    String orderBy = '',
  }) async {
    final rows = await _db.query(
      'entries',
      where: where,
      whereArgs: args,
      orderBy: orderBy,
    );
    final entries = <MorciEntry>[];
    for (final row in rows) {
      final id = row['id'] as int;
      final logs = await _db.query(
        'entry_logs',
        columns: ['tracker_id', 'value'],
        where: 'entry_id = ?',
        whereArgs: [id],
        orderBy: 'tracker_id ASC',
      );
      entries.add(
        MorciEntry(
          id: id,
          date: DateTime.parse(row['date'] as String),
          loggedAt: DateTime.parse(row['logged_at'] as String),
          mood: row['mood'] as int?,
          note: row['note'] as String?,
          logs: [
            for (final log in logs)
              TrackerLog(
                trackerId: log['tracker_id'] as int,
                value: (log['value'] as num).toDouble(),
              ),
          ],
        ),
      );
    }
    return entries;
  }
}

/// Implementación en memoria: misma interfaz, para tests y builds de prueba.
class InMemoryEntryRepository implements EntryRepository {
  final List<MorciEntry> _items = <MorciEntry>[];
  int _nextId = 1;

  @override
  Future<MorciEntry> save(MorciEntry entry) async {
    final saved = entry.copyWith(id: _nextId++);
    _items.add(saved);
    return saved;
  }

  @override
  Future<void> update(MorciEntry entry) async {
    final i = _items.indexWhere((e) => e.id == entry.id);
    if (i >= 0) _items[i] = entry;
  }

  @override
  Future<void> delete(int id) async {
    _items.removeWhere((e) => e.id == id);
  }

  @override
  Future<List<MorciEntry>> forDay(DateTime day) async {
    final key = dayKey(day);
    final list = _items.where((e) => dayKey(e.date) == key).toList()
      ..sort(_byLoggedAtDesc);
    return List<MorciEntry>.from(list);
  }

  @override
  Future<List<MorciEntry>> inRange(DateTime from, DateTime to) async {
    final lo = dayKey(from), hi = dayKey(to);
    final list = _items.where((e) {
      final k = dayKey(e.date);
      return k.compareTo(lo) >= 0 && k.compareTo(hi) <= 0;
    }).toList()
      ..sort(_byDateThenLoggedAt);
    return List<MorciEntry>.from(list);
  }

  @override
  Future<int> count() async => _items.length;
}

/// La más reciente primero; el empate se resuelve por id (la creada después).
int _byLoggedAtDesc(MorciEntry a, MorciEntry b) {
  final c = b.loggedAt.compareTo(a.loggedAt);
  return c != 0 ? c : (b.id ?? 0).compareTo(a.id ?? 0);
}

/// Fecha ascendente, luego hora, luego id.
int _byDateThenLoggedAt(MorciEntry a, MorciEntry b) {
  final c = dayKey(a.date).compareTo(dayKey(b.date));
  if (c != 0) return c;
  final d = a.loggedAt.compareTo(b.loggedAt);
  return d != 0 ? d : (a.id ?? 0).compareTo(b.id ?? 0);
}
