import 'package:sqflite/sqflite.dart';

/// Esquema versionado y no destructivo: cada migración añade, nunca borra
/// datos, y cada una tiene su test. Actualizar la app conserva todo.
///
/// Única excepción, acordada en el spec: la v3 (fase 2) rehace los trackers y
/// sus registros, porque aún no había usuarios. Las entradas y los moods se
/// conservan.
///
/// Una base nueva se construye con la base de la versión 1 y se le aplican
/// las migraciones en orden, así que la ruta de creación y la de actualización
/// comparten el mismo código.
class MorciDatabase {
  MorciDatabase._();

  /// Versión del esquema con el que se construye la app.
  static const int latestVersion = 4;

  /// Abre (o crea) la base de datos. [version] sirve en los tests para abrir
  /// una base antigua y comprobar la migración; [factory] permite la FFI.
  static Future<Database> open(
    String path, {
    DatabaseFactory? factory,
    int? version,
  }) => (factory ?? databaseFactory).openDatabase(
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

  static Future<void> _onCreate(Database db, int version) =>
      db.transaction((txn) async {
        await _createSchemaV1(txn);
        for (var v = 2; v <= version; v++) {
          await _migrateTo(txn, v);
        }
      });

  static Future<void> _onUpgrade(Database db, int from, int to) =>
      db.transaction((txn) async {
        for (var v = from + 1; v <= to; v++) {
          await _migrateTo(txn, v);
        }
      });

  /// Base (versión 1): trackers, entradas, registros y `meta`.
  static Future<void> _createSchemaV1(Transaction txn) async {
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

    await txn.execute(
      'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    );

    await txn.execute('CREATE INDEX idx_entries_date ON entries(date)');
    await txn.execute(
      'CREATE INDEX idx_logs_tracker ON entry_logs(tracker_id)',
    );
  }

  /// v1 -> v2: `updated_at` guarda la última edición. Las filas viejas se
  /// conservan y se rellenan con su `created_at`: nada se pierde.
  static Future<void> _migrateTo(Transaction txn, int to) async {
    switch (to) {
      case 2:
        await txn.execute('ALTER TABLE entries ADD COLUMN updated_at TEXT');
        await txn.execute(
          'UPDATE entries SET updated_at = created_at WHERE updated_at IS NULL',
        );
      case 3:
        await _migrateToV3(txn);
      // v3 -> v4: metas. Sólo añade columnas; NULL = sin meta.
      case 4:
        await txn.execute('ALTER TABLE trackers ADD COLUMN goal_count INTEGER');
        await txn.execute('ALTER TABLE trackers ADD COLUMN goal_period TEXT');
    }
  }

  /// v2 -> v3: categorías propias y tipo opciones. Los trackers pasan de un
  /// texto `grp` a `category_id` (NULL = «Sin categoría») y ganan `options`
  /// (JSON). Excepción del spec: se rehacen trackers y registros; los
  /// ejemplos nuevos se siembran al abrir (`ensureSeeded`). Las entradas, sus
  /// moods y notas no se tocan.
  static Future<void> _migrateToV3(Transaction txn) async {
    await txn.execute('DROP TABLE entry_logs');
    await txn.execute('DROP TABLE trackers');
    await txn.execute('''
      CREATE TABLE categories(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await txn.execute('''
      CREATE TABLE trackers(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        emoji TEXT NOT NULL,
        color INTEGER NOT NULL,
        type TEXT NOT NULL,
        category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
        unit TEXT NOT NULL DEFAULT '',
        options TEXT NOT NULL DEFAULT '[]',
        sort_order INTEGER NOT NULL DEFAULT 0,
        archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    // Sin borrado de trackers en la app: RESTRICT protege los registros.
    await txn.execute('''
      CREATE TABLE entry_logs(
        entry_id INTEGER NOT NULL REFERENCES entries(id) ON DELETE CASCADE,
        tracker_id INTEGER NOT NULL REFERENCES trackers(id) ON DELETE RESTRICT,
        value REAL NOT NULL,
        PRIMARY KEY (entry_id, tracker_id)
      )
    ''');
    await txn.execute(
      'CREATE INDEX idx_logs_tracker ON entry_logs(tracker_id)',
    );
    await txn.execute(
      'CREATE INDEX idx_trackers_category ON trackers(category_id)',
    );
  }
}
