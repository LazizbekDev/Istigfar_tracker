import 'package:sqflite/sqflite.dart';

import '../../core/utils/id_generator.dart';
import '../../domain/entities/active_session.dart';
import '../../domain/entities/session.dart';
import 'session_repository.dart';

/// Persists the single unfinished session so it survives process death.
class ActiveSessionRepository {
  final Database _db;
  ActiveSessionRepository(this._db);

  static ActiveSession _fromRow(Map<String, Object?> r) => ActiveSession(
        id: r['id']! as String,
        startedAt:
            DateTime.fromMillisecondsSinceEpoch(r['started_at']! as int),
        pausedAt: r['paused_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['paused_at']! as int),
        pausedTotalMs: r['paused_total_ms']! as int,
      );

  Map<String, Object?> _toRow(ActiveSession a) => {
        'slot': 1,
        'id': a.id,
        'started_at': a.startedAt.millisecondsSinceEpoch,
        'paused_at': a.pausedAt?.millisecondsSinceEpoch,
        'paused_total_ms': a.pausedTotalMs,
      };

  Future<ActiveSession?> load([DatabaseExecutor? txn]) async {
    final rows = await (txn ?? _db).query('active_session', limit: 1);
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  /// Starts a session, or returns the existing one — never creates two.
  Future<ActiveSession> start(DateTime now) {
    return _db.transaction((txn) async {
      final existing = await load(txn);
      if (existing != null) return existing;
      final created = ActiveSession(id: generateId(), startedAt: now);
      await txn.insert('active_session', _toRow(created));
      return created;
    });
  }

  /// Saves pause/resume state, only if [a] is still the active session.
  Future<void> save(ActiveSession a) async {
    await _db.update('active_session', _toRow(a),
        where: 'slot = 1 AND id = ?', whereArgs: [a.id]);
  }

  /// Atomically stores the finished [session] and clears the active slot.
  ///
  /// [build] receives the persisted active session and returns the record to
  /// save (or null if too short). Returns the saved session, or null if
  /// there was nothing to finish (e.g. a double tap already finished it).
  Future<Session?> finish(Session? Function(ActiveSession active) build) {
    return _db.transaction((txn) async {
      final active = await load(txn);
      if (active == null) return null;
      final session = build(active);
      await txn.delete('active_session');
      if (session == null) return null;
      final inserted =
          await SessionRepository(_db).insert(session, txn: txn);
      return inserted ? session : null;
    });
  }

  Future<void> discard() => _db.delete('active_session');
}
