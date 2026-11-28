import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// SQLite database with explicit schema versioning.
///
/// To change the schema: bump [schemaVersion], add the statements for the new
/// version to [_migrations], and update [_createLatest]. Migrations run
/// step-by-step inside a transaction, so existing data is never dropped.
class AppDatabase {
  static const String fileName = 'istigfar_tracker.db';
  static const int schemaVersion = 1;

  /// Version → statements upgrading from (version - 1) to version.
  static const Map<int, List<String>> _migrations = {
    // 2: ['ALTER TABLE sessions ADD COLUMN ...'],
  };

  final Database db;
  AppDatabase._(this.db);

  static Future<AppDatabase> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), fileName);
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) async {
          // WAL makes writes durable and resilient if the process is killed.
          // Not supported for in-memory databases (used in tests).
          if (dbPath != inMemoryDatabasePath) {
            await db.rawQuery('PRAGMA journal_mode=WAL');
          }
        },
        onCreate: (db, version) => _createLatest(db),
        onUpgrade: (db, oldVersion, newVersion) async {
          for (var v = oldVersion + 1; v <= newVersion; v++) {
            for (final sql in _migrations[v] ?? const <String>[]) {
              await db.execute(sql);
            }
          }
        },
        onDowngrade: (db, oldVersion, newVersion) {
          // Never destroy newer data; refuse to open instead.
          throw StateError(
              'Ma\'lumotlar bazasi versiyasi ($oldVersion) ilovadan yangiroq');
        },
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _createLatest(Database db) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE sessions (
        id TEXT PRIMARY KEY NOT NULL,
        started_at INTEGER NOT NULL,
        ended_at INTEGER NOT NULL,
        active_seconds INTEGER NOT NULL CHECK (active_seconds > 0),
        local_date TEXT NOT NULL,
        source TEXT NOT NULL CHECK (source IN ('timed', 'manual')),
        count_type TEXT NOT NULL CHECK (count_type IN ('exact', 'estimated', 'none')),
        exact_count INTEGER CHECK (exact_count IS NULL OR exact_count >= 0),
        estimated_count INTEGER CHECK (estimated_count IS NULL OR estimated_count >= 0),
        pace_used REAL,
        calibration_version INTEGER,
        note TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    batch.execute('CREATE INDEX idx_sessions_local_date ON sessions(local_date)');
    batch.execute('''
      CREATE TABLE calibrations (
        id TEXT PRIMARY KEY NOT NULL,
        measured_at INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL CHECK (duration_seconds > 0),
        count INTEGER NOT NULL CHECK (count > 0),
        pace REAL NOT NULL
      )
    ''');
    // At most one unfinished session can exist (slot is always 1).
    batch.execute('''
      CREATE TABLE active_session (
        slot INTEGER PRIMARY KEY NOT NULL CHECK (slot = 1),
        id TEXT NOT NULL,
        started_at INTEGER NOT NULL,
        paused_at INTEGER,
        paused_total_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
    batch.execute('''
      CREATE TABLE meta (
        key TEXT PRIMARY KEY NOT NULL,
        value TEXT NOT NULL
      )
    ''');
    await batch.commit(noResult: true);
  }

  Future<void> close() => db.close();
}
