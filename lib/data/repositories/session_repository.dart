import 'package:sqflite/sqflite.dart';

import '../../core/utils/date_key.dart';
import '../../domain/entities/session.dart';

class SessionRepository {
  final Database _db;
  SessionRepository(this._db);

  static Map<String, Object?> toRow(Session s) => {
        'id': s.id,
        'started_at': s.startedAt.millisecondsSinceEpoch,
        'ended_at': s.endedAt.millisecondsSinceEpoch,
        'active_seconds': s.activeSeconds,
        'local_date': s.date.toString(),
        'source': s.source.name,
        'count_type': s.countType.name,
        'exact_count': s.exactCount,
        'estimated_count': s.estimatedCount,
        'pace_used': s.paceUsed,
        'calibration_version': s.calibrationVersion,
        'note': s.note,
        'created_at': s.createdAt.millisecondsSinceEpoch,
        'updated_at': s.updatedAt.millisecondsSinceEpoch,
      };

  static Session fromRow(Map<String, Object?> r) => Session(
        id: r['id']! as String,
        startedAt:
            DateTime.fromMillisecondsSinceEpoch(r['started_at']! as int),
        endedAt: DateTime.fromMillisecondsSinceEpoch(r['ended_at']! as int),
        activeSeconds: r['active_seconds']! as int,
        date: DateKey.parse(r['local_date']! as String),
        source: SessionSource.fromName(r['source']! as String),
        countType: CountType.fromName(r['count_type']! as String),
        exactCount: r['exact_count'] as int?,
        estimatedCount: r['estimated_count'] as int?,
        paceUsed: (r['pace_used'] as num?)?.toDouble(),
        calibrationVersion: r['calibration_version'] as int?,
        note: r['note'] as String?,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(r['created_at']! as int),
        updatedAt:
            DateTime.fromMillisecondsSinceEpoch(r['updated_at']! as int),
      );

  Future<List<Session>> all() async {
    final rows = await _db.query('sessions',
        orderBy: 'local_date DESC, started_at DESC');
    return rows.map(fromRow).toList();
  }

  Future<Session?> byId(String id) async {
    final rows = await _db.query('sessions', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : fromRow(rows.first);
  }

  /// Inserts a new session. Returns false if a session with the same id
  /// already exists (duplicate protection), leaving the original untouched.
  Future<bool> insert(Session s, {DatabaseExecutor? txn}) async {
    s.validate();
    final id = await (txn ?? _db).insert('sessions', toRow(s),
        conflictAlgorithm: ConflictAlgorithm.ignore);
    return id != 0;
  }

  /// Updates an existing session. Returns false if it no longer exists.
  Future<bool> update(Session s) async {
    s.validate();
    final n = await _db
        .update('sessions', toRow(s), where: 'id = ?', whereArgs: [s.id]);
    return n > 0;
  }

  Future<bool> delete(String id) async {
    final n = await _db.delete('sessions', where: 'id = ?', whereArgs: [id]);
    return n > 0;
  }
}
