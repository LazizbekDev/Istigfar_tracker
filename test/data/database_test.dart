import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:istigfar_tracker/core/utils/date_key.dart';
import 'package:istigfar_tracker/data/backup/backup_service.dart';
import 'package:istigfar_tracker/data/database/app_database.dart';
import 'package:istigfar_tracker/data/repositories/active_session_repository.dart';
import 'package:istigfar_tracker/data/repositories/calibration_repository.dart';
import 'package:istigfar_tracker/data/repositories/session_repository.dart';
import 'package:istigfar_tracker/data/repositories/settings_repository.dart';
import 'package:istigfar_tracker/domain/entities/calibration_measurement.dart';
import 'package:istigfar_tracker/domain/entities/session.dart';
import 'package:istigfar_tracker/domain/logic/session_factory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;
  final now = DateTime(2026, 11, 27, 10);

  Future<AppDatabase> memoryDb() =>
      AppDatabase.open(factory: factory, path: inMemoryDatabasePath);

  Session manual(String id, {int? exact, DateKey? date}) => SessionFactory.manual(
      id: id,
      date: date ?? DateKey(2026, 11, 20),
      durationSeconds: 600,
      exactCount: exact,
      pace: const PaceContext(pace: 40, calibrationVersion: 1),
      note: 'izoh',
      now: now);

  group('14. Database persistence and recovery', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('istigfar'));
    tearDown(() async => dir.delete(recursive: true));

    test('sessions round-trip through SQLite unchanged', () async {
      final db = await memoryDb();
      final repo = SessionRepository(db.db);
      final s = manual('s1', exact: 123);
      expect(await repo.insert(s), isTrue);
      final loaded = (await repo.byId('s1'))!;
      expect(loaded.toJson(), s.toJson());
      await db.close();
    });

    test('duplicate session ids are rejected without overwriting', () async {
      final db = await memoryDb();
      final repo = SessionRepository(db.db);
      expect(await repo.insert(manual('s1', exact: 1)), isTrue);
      expect(await repo.insert(manual('s1', exact: 999)), isFalse);
      expect((await repo.byId('s1'))!.exactCount, 1);
      expect((await repo.all()).length, 1);
      await db.close();
    });

    test('an active session survives the app being closed', () async {
      final path = '${dir.path}/test.db';
      var db = await AppDatabase.open(factory: factory, path: path);
      final started =
          await ActiveSessionRepository(db.db).start(now);
      final paused = started.pause(now.add(const Duration(minutes: 3)));
      await ActiveSessionRepository(db.db).save(paused);
      await db.close(); // simulates process death

      db = await AppDatabase.open(factory: factory, path: path);
      final restored = (await ActiveSessionRepository(db.db).load())!;
      expect(restored.id, started.id);
      expect(restored.startedAt, now);
      expect(restored.isPaused, isTrue);
      expect(
          restored.activeSecondsAt(now.add(const Duration(hours: 5))), 180);
      await db.close();
    });

    test('starting twice never creates a second active session', () async {
      final db = await memoryDb();
      final repo = ActiveSessionRepository(db.db);
      final a = await repo.start(now);
      final b = await repo.start(now.add(const Duration(minutes: 1)));
      expect(b.id, a.id);
      expect(b.startedAt, now);
      await db.close();
    });

    test('finish is atomic and idempotent', () async {
      final db = await memoryDb();
      final active = ActiveSessionRepository(db.db);
      await active.start(now);
      final end = now.add(const Duration(minutes: 5));
      Session? build(a) => SessionFactory.finishActive(a, now: end, pace: null);

      final first = await active.finish(build);
      final second = await active.finish(build); // double tap
      expect(first, isNotNull);
      expect(second, isNull);
      expect(await active.load(), isNull);
      final all = await SessionRepository(db.db).all();
      expect(all.length, 1);
      expect(all.single.activeSeconds, 300);
      await db.close();
    });

    test('data persists across reopen', () async {
      final path = '${dir.path}/persist.db';
      var db = await AppDatabase.open(factory: factory, path: path);
      await SessionRepository(db.db).insert(manual('s1', exact: 5));
      await CalibrationRepository(db.db).add(CalibrationMeasurement(
          id: 'c1', measuredAt: now, durationSeconds: 60, count: 44));
      await db.close();

      db = await AppDatabase.open(factory: factory, path: path);
      expect((await SessionRepository(db.db).all()).single.id, 's1');
      expect((await CalibrationRepository(db.db).all()).single.pace, 44);
      expect(await CalibrationRepository(db.db).version(), 1);
      await db.close();
    });

    test('schema rejects invalid rows', () async {
      final db = await memoryDb();
      final row = SessionRepository.toRow(manual('s1', exact: 1))
        ..['active_seconds'] = 0;
      expect(() => db.db.insert('sessions', row), throwsA(isA<DatabaseException>()));
      await db.close();
    });
  });

  group('Calibration storage', () {
    test('deleting a measurement bumps the version, not sessions', () async {
      final db = await memoryDb();
      final cal = CalibrationRepository(db.db);
      final sessions = SessionRepository(db.db);
      await cal.add(CalibrationMeasurement(
          id: 'c1', measuredAt: now, durationSeconds: 60, count: 40));
      await sessions.insert(manual('s1'));
      await cal.delete('c1');
      expect(await cal.version(), 2);
      final s = (await sessions.byId('s1'))!;
      expect(s.estimatedCount, 400);
      expect(s.paceUsed, 40);
      await db.close();
    });
  });

  group('Backup export / import', () {
    late SharedPreferences prefs;
    late Directory dir;
    var n = 0;
    // Separate files: sqflite shares one instance per in-memory path.
    Future<AppDatabase> fileDb() =>
        AppDatabase.open(factory: factory, path: '${dir.path}/db${n++}.db');

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      dir = await Directory.systemTemp.createTemp('istigfar_backup');
    });
    tearDown(() async => dir.delete(recursive: true));

    test('export → import into an empty database restores everything',
        () async {
      final src = await fileDb();
      await SessionRepository(src.db).insert(manual('s1', exact: 100));
      await SessionRepository(src.db).insert(manual('s2'));
      await CalibrationRepository(src.db).add(CalibrationMeasurement(
          id: 'c1', measuredAt: now, durationSeconds: 120, count: 90));
      final settings = SettingsRepository(prefs);
      await settings.setTarget(1000);
      final json = await BackupService(src.db, settings).exportJson(now: now);

      final dst = await fileDb();
      final data = BackupService.parse(json);
      final result = await BackupService(dst.db, settings).merge(data);
      expect(result.sessionsAdded, 2);
      expect(result.calibrationsAdded, 1);
      final restored = await SessionRepository(dst.db).all();
      expect(restored.map((s) => s.id).toSet(), {'s1', 's2'});
      expect(restored.firstWhere((s) => s.id == 's2').countType,
          CountType.estimated);
      await src.close();
      await dst.close();
    });

    test('import never overwrites existing records', () async {
      final db = await fileDb();
      final settings = SettingsRepository(prefs);
      await SessionRepository(db.db).insert(manual('s1', exact: 7));
      final json = await BackupService(db.db, settings).exportJson();
      // Modify the export so s1 would differ, plus add a new record.
      final other = await fileDb();
      await SessionRepository(other.db).insert(manual('s1', exact: 999));
      await SessionRepository(other.db).insert(manual('s3', exact: 3));
      final otherJson = await BackupService(other.db, settings).exportJson();

      final result = await BackupService(db.db, settings)
          .merge(BackupService.parse(otherJson));
      expect(result.sessionsAdded, 1);
      expect(result.sessionsSkipped, 1);
      expect((await SessionRepository(db.db).byId('s1'))!.exactCount, 7);
      expect(json, isNotEmpty);
      await db.close();
      await other.close();
    });

    test('invalid files are rejected before anything is written', () {
      expect(() => BackupService.parse('not json'), throwsFormatException);
      expect(() => BackupService.parse('{"app":"other"}'),
          throwsFormatException);
      expect(
          () => BackupService.parse(
              '{"app":"istigfar_tracker","format_version":99}'),
          throwsFormatException);
      expect(
          () => BackupService.parse('{"app":"istigfar_tracker",'
              '"format_version":1,"sessions":[{"id":"x"}]}'),
          throwsFormatException);
      // Estimated count without a pace is invalid.
      expect(
          () => BackupService.parse('{"app":"istigfar_tracker","format_version":1,'
              '"sessions":[{"id":"x","started_at":"2026-11-01T10:00:00Z",'
              '"ended_at":"2026-11-01T10:10:00Z","active_seconds":600,'
              '"local_date":"2026-11-01","source":"manual",'
              '"count_type":"estimated","estimated_count":400,'
              '"created_at":"2026-11-01T10:10:00Z",'
              '"updated_at":"2026-11-01T10:10:00Z"}]}'),
          throwsFormatException);
    });

    test('reset removes all data', () async {
      final db = await memoryDb();
      final settings = SettingsRepository(prefs);
      await settings.setTarget(500);
      await SessionRepository(db.db).insert(manual('s1', exact: 1));
      await ActiveSessionRepository(db.db).start(now);
      await BackupService(db.db, settings).resetAll();
      expect(await SessionRepository(db.db).all(), isEmpty);
      expect(await ActiveSessionRepository(db.db).load(), isNull);
      expect(settings.target, SettingsRepository.defaultTarget);
      await db.close();
    });
  });
}
