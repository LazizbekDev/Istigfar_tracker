import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../domain/entities/calibration_measurement.dart';
import '../../domain/entities/session.dart';
import '../repositories/calibration_repository.dart';
import '../repositories/session_repository.dart';
import '../repositories/settings_repository.dart';

/// A fully validated backup, parsed before anything touches the database.
class BackupData {
  final DateTime? exportedAt;
  final int? target;
  final List<Session> sessions;
  final List<CalibrationMeasurement> calibrations;

  const BackupData({
    required this.exportedAt,
    required this.target,
    required this.sessions,
    required this.calibrations,
  });
}

class ImportResult {
  final int sessionsAdded;
  final int sessionsSkipped;
  final int calibrationsAdded;
  final int calibrationsSkipped;
  const ImportResult({
    required this.sessionsAdded,
    required this.sessionsSkipped,
    required this.calibrationsAdded,
    required this.calibrationsSkipped,
  });
}

class BackupService {
  static const String appId = 'istigfar_tracker';
  static const int formatVersion = 1;

  final Database _db;
  final SettingsRepository _settings;

  BackupService(this._db, this._settings);

  Future<String> exportJson({DateTime? now}) async {
    final sessions = await SessionRepository(_db).all();
    final calibrations = await CalibrationRepository(_db).all();
    final data = {
      'app': appId,
      'format_version': formatVersion,
      'exported_at': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'settings': {'target': _settings.target},
      'sessions': sessions.map((s) => s.toJson()).toList(),
      'calibrations': calibrations.map((c) => c.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  /// Parses and validates a backup. Throws [FormatException] with an Uzbek
  /// message; never writes anything.
  static BackupData parse(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const FormatException('Fayl JSON formatida emas');
    }
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Fayl tuzilishi noto\'g\'ri');
    }
    if (decoded['app'] != appId) {
      throw const FormatException('Bu fayl ushbu ilovaga tegishli emas');
    }
    final version = decoded['format_version'];
    if (version is! int || version < 1 || version > formatVersion) {
      throw const FormatException('Fayl versiyasi qo\'llab-quvvatlanmaydi');
    }

    List<Map<String, Object?>> list(String key) {
      final v = decoded as Map<String, Object?>;
      final raw = v[key] ?? const [];
      if (raw is! List) throw FormatException('"$key" ro\'yxat emas');
      return raw.map((e) {
        if (e is! Map<String, Object?>) {
          throw FormatException('"$key" elementi noto\'g\'ri');
        }
        return e;
      }).toList();
    }

    final sessions = list('sessions').map(Session.fromJson).toList();
    final calibrations =
        list('calibrations').map(CalibrationMeasurement.fromJson).toList();

    final ids = <String>{};
    for (final s in sessions) {
      if (!ids.add(s.id)) {
        throw FormatException('Takroriy seans: ${s.id}');
      }
    }

    int? target;
    final settings = decoded['settings'];
    if (settings is Map<String, Object?>) {
      final t = settings['target'];
      if (t != null) {
        if (t is! int || t <= 0 || t > SettingsRepository.maxTarget) {
          throw const FormatException('Maqsad qiymati noto\'g\'ri');
        }
        target = t;
      }
    }

    final exported = decoded['exported_at'];
    return BackupData(
      exportedAt: exported is String ? DateTime.tryParse(exported) : null,
      target: target,
      sessions: sessions,
      calibrations: calibrations,
    );
  }

  /// Merges a validated backup: records that already exist (same id) are
  /// kept as they are, so an import can never overwrite or delete data.
  /// Everything is written in a single transaction.
  Future<ImportResult> merge(BackupData data, {bool applyTarget = true}) async {
    final result = await _db.transaction((txn) async {
      var sAdded = 0, cAdded = 0;
      for (final s in data.sessions) {
        final id = await txn.insert('sessions', SessionRepository.toRow(s),
            conflictAlgorithm: ConflictAlgorithm.ignore);
        if (id != 0) sAdded++;
      }
      for (final c in data.calibrations) {
        final id = await txn.insert(
            'calibrations', CalibrationRepository.toRow(c),
            conflictAlgorithm: ConflictAlgorithm.ignore);
        if (id != 0) cAdded++;
      }
      if (cAdded > 0) {
        final rows = await txn.query('meta',
            where: 'key = ?', whereArgs: ['calibration_version']);
        final v = rows.isEmpty
            ? 0
            : int.tryParse(rows.first['value']! as String) ?? 0;
        await txn.insert(
            'meta', {'key': 'calibration_version', 'value': '${v + 1}'},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      return ImportResult(
        sessionsAdded: sAdded,
        sessionsSkipped: data.sessions.length - sAdded,
        calibrationsAdded: cAdded,
        calibrationsSkipped: data.calibrations.length - cAdded,
      );
    });
    if (applyTarget && data.target != null) {
      await _settings.setTarget(data.target!);
    }
    return result;
  }

  /// Deletes every record and resets settings. Caller must confirm first.
  Future<void> resetAll() async {
    await _db.transaction((txn) async {
      await txn.delete('sessions');
      await txn.delete('calibrations');
      await txn.delete('active_session');
      await txn.delete('meta');
    });
    await _settings.reset();
  }
}
