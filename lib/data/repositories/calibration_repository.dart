import 'package:sqflite/sqflite.dart';

import '../../domain/entities/calibration_measurement.dart';

class CalibrationRepository {
  static const _versionKey = 'calibration_version';

  final Database _db;
  CalibrationRepository(this._db);

  static CalibrationMeasurement fromRow(Map<String, Object?> r) =>
      CalibrationMeasurement(
        id: r['id']! as String,
        measuredAt:
            DateTime.fromMillisecondsSinceEpoch(r['measured_at']! as int),
        durationSeconds: r['duration_seconds']! as int,
        count: r['count']! as int,
      );

  static Map<String, Object?> toRow(CalibrationMeasurement m) => {
        'id': m.id,
        'measured_at': m.measuredAt.millisecondsSinceEpoch,
        'duration_seconds': m.durationSeconds,
        'count': m.count,
        'pace': m.pace,
      };

  Future<List<CalibrationMeasurement>> all() async {
    final rows = await _db.query('calibrations', orderBy: 'measured_at DESC');
    return rows.map(fromRow).toList();
  }

  /// Monotonic version, incremented on every add/remove. Stored on sessions
  /// so it is clear which calibration state produced an estimate.
  Future<int> version([DatabaseExecutor? txn]) async {
    final rows = await (txn ?? _db)
        .query('meta', where: 'key = ?', whereArgs: [_versionKey]);
    if (rows.isEmpty) return 0;
    return int.tryParse(rows.first['value']! as String) ?? 0;
  }

  Future<void> _bump(DatabaseExecutor txn) async {
    final next = await version(txn) + 1;
    await txn.insert('meta', {'key': _versionKey, 'value': '$next'},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> add(CalibrationMeasurement m) {
    if (!m.isValid) throw ArgumentError('O\'lchov noto\'g\'ri');
    return _db.transaction((txn) async {
      final id = await txn.insert('calibrations', toRow(m),
          conflictAlgorithm: ConflictAlgorithm.ignore);
      if (id == 0) return false;
      await _bump(txn);
      return true;
    });
  }

  /// Removing a measurement never touches historical sessions.
  Future<bool> delete(String id) {
    return _db.transaction((txn) async {
      final n =
          await txn.delete('calibrations', where: 'id = ?', whereArgs: [id]);
      if (n > 0) await _bump(txn);
      return n > 0;
    });
  }
}
