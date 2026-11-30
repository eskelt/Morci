import 'package:sqflite/sqflite.dart';

/// Esquema versionado y no destructivo: cada migración añade, nunca borra
/// datos, y cada una tiene su test. Actualizar la app conserva todo.
class MorciDatabase {
  MorciDatabase._();

  /// Versión del esquema con el que se construye la app.
  static const int latestVersion = 2;

  /// Abre (o crea) la base de datos. [version] sirve en los tests para abrir
  /// una base antigua y comprobar la migración; [factory] permite la FFI.
  static Future<Database> open(
    String path, {
    DatabaseFactory? factory,
    int? version,
  }) =>
      (factory ?? databaseFactory).openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: version ?? latestVersion,
          onConfigure: _onConfigure,
          onCreate: _onCreate,
          onUpgrade: _onUpgrade,
        ),
      );

  static Future<void> _onConfigure(Database db) =>
      db.execute('PRAGMA foreign_keys = ON');

  static Future<void> _onCreate(Database db, int version) async {
    await db.transaction((txn) async {
      await txn.execute('''
        CREATE TABLE trackers(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          emoji TEXT NOT NULL,
          color INTEGER NOT NULL,
          type TEXT NOT NULL,
          grp TEXT NOT NULL,
          unit TEXT NOT NULL DEFAULT '',
          sort_order INTEGER NOT NULL DEFAULT 0,
          archived INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE entries(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT NOT NULL,
          logged_at TEXT NOT NULL,
          mood INTEGER,
          note TEXT,
          created_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE entry_logs(
          entry_id INTEGER NOT NULL REFERENCES entries(id) ON DELETE CASCADE,
          tracker_id INTEGER NOT NULL REFERENCES trackers(id) ON DELETE CASCADE,
          value REAL NOT NULL,
          PRIMARY KEY (entry_id, tracker_id)
        )
      ''');

      await txn.execute('CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)');

      await txn.execute('CREATE INDEX idx_entries_date ON entries(date)');
      await txn.execute('CREATE INDEX idx_logs_tracker ON entry_logs(tracker_id)');
    });
  }

  /// v1 -> v2: `updated_at` guarda la última edición. Las filas viejas se
  /// conservan y se rellenan con su `created_at`: migración no destructiva.
  static Future<void> _onUpgrade(Database db, int from, int to) async {
    if (from < 2) {
      await db.transaction((txn) async {
        await txn.execute('ALTER TABLE entries ADD COLUMN updated_at TEXT');
        await txn.execute(
          'UPDATE entries SET updated_at = created_at WHERE updated_at IS NULL',
        );
      });
    }
  }
}
