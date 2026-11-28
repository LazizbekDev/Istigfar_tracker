import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:istigfar_tracker/core/utils/date_key.dart';
import 'package:istigfar_tracker/data/database/app_database.dart';
import 'package:istigfar_tracker/domain/entities/session.dart';
import 'package:istigfar_tracker/presentation/providers/core_providers.dart';
import 'package:istigfar_tracker/presentation/providers/data_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// End-to-end tests through the Riverpod state layer with a real database.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase db;
  late ProviderContainer container;
  late DateTime clock;

  setUp(() async {
    // 100% correction: these tests cover timing/history, not the correction.
    SharedPreferences.setMockInitialValues({'pace_correction': 1.0});
    db = await AppDatabase.open(
        factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    clock = DateTime(2026, 11, 27, 9);
    container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      sharedPreferencesProvider
          .overrideWithValue(await SharedPreferences.getInstance()),
      clockProvider.overrideWithValue(() => clock),
    ]);
    await container.read(sessionsProvider.future);
    await container.read(calibrationProvider.future);
    await container.read(activeSessionProvider.future);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> calibrate(int countPerMinute) => container
      .read(calibrationProvider.notifier)
      .add(durationSeconds: 60, count: countPerMinute, measuredAt: clock);

  Future<Session> timedSession(Duration length) async {
    final notifier = container.read(activeSessionProvider.notifier);
    await notifier.start();
    clock = clock.add(length);
    return (await notifier.stop())!;
  }

  test('full timed session flow with pause', () async {
    await calibrate(40);
    final notifier = container.read(activeSessionProvider.notifier);
    await notifier.start();
    clock = clock.add(const Duration(minutes: 5));
    await notifier.pause();
    clock = clock.add(const Duration(minutes: 30));
    await notifier.resume();
    clock = clock.add(const Duration(minutes: 5));
    final s = (await notifier.stop())!;
    expect(s.activeSeconds, 600);
    expect(s.estimatedCount, 400);
    expect(container.read(activeSessionProvider).value, isNull);
    expect(container.read(progressProvider).completed, 400);
  });

  test('7. new calibration never changes historical sessions', () async {
    await calibrate(40);
    final first = await timedSession(const Duration(minutes: 10));
    expect(first.estimatedCount, 400);

    // Recalibrate: stable pace becomes median(40, 60, 60) = 60.
    await calibrate(60);
    await calibrate(60);
    expect(container.read(paceSummaryProvider)!.stablePace, 60);

    final second = await timedSession(const Duration(minutes: 10));
    expect(second.estimatedCount, 600, reason: 'future sessions use new pace');

    final stored = container.read(sessionByIdProvider(first.id))!;
    expect(stored.estimatedCount, 400);
    expect(stored.paceUsed, 40);
    expect(container.read(progressProvider).completed, 1000);

    // Deleting calibrations also leaves history untouched.
    final measurements =
        container.read(calibrationProvider).value!.measurements;
    for (final m in measurements) {
      await container.read(calibrationProvider.notifier).delete(m.id);
    }
    expect(container.read(paceSummaryProvider), isNull);
    expect(container.read(sessionByIdProvider(first.id))!.estimatedCount, 400);
    expect(container.read(progressProvider).completed, 1000);
  });

  test('11. adding previous sessions updates stats and streaks', () async {
    final today = container.read(todayProvider);
    final sessions = container.read(sessionsProvider.notifier);
    await sessions.addManual(
        id: 'm1',
        date: today.addDays(-1),
        durationSeconds: 900,
        exactCount: 300,
        useEstimate: true);
    await sessions.addManual(
        id: 'm2',
        date: today.addDays(-2),
        durationSeconds: 600,
        useEstimate: true); // no calibration → time only
    final stats = container.read(overallStatsProvider);
    expect(stats.streaks.current, 2);
    expect(stats.totals.exact, 300);
    expect(stats.totals.estimated, 0);
    expect(stats.totals.totalSeconds, 1500);
    expect(container.read(sessionByIdProvider('m2'))!.countType,
        CountType.none);

    // Same id twice (double tap) is ignored.
    final again = await sessions.addManual(
        id: 'm1',
        date: today,
        durationSeconds: 60,
        exactCount: 1,
        useEstimate: false);
    expect(again, isFalse);
    expect(container.read(sessionsProvider).value!.length, 2);
  });

  test('future dates are rejected for manual entries', () async {
    final today = container.read(todayProvider);
    expect(
      () => container.read(sessionsProvider.notifier).addManual(
          id: 'f',
          date: today.addDays(1),
          durationSeconds: 60,
          useEstimate: false),
      throwsArgumentError,
    );
  });

  test('12. editing and deleting sessions recalculates everything', () async {
    final today = container.read(todayProvider);
    final sessions = container.read(sessionsProvider.notifier);
    for (var i = 0; i < 3; i++) {
      await sessions.addManual(
          id: 'd$i',
          date: today.addDays(-i),
          durationSeconds: 600,
          exactCount: 100,
          useEstimate: false);
    }
    expect(container.read(overallStatsProvider).streaks.current, 3);
    expect(container.read(progressProvider).completed, 300);

    // Edit: move the middle session to a much earlier date, change count.
    final middle = container.read(sessionByIdProvider('d1'))!;
    await sessions.edit(middle,
        date: today.addDays(-10), durationSeconds: 1200, exactCount: 250);
    final edited = container.read(sessionByIdProvider('d1'))!;
    expect(edited.date, today.addDays(-10));
    expect(edited.activeSeconds, 1200);
    expect(container.read(progressProvider).completed, 450);
    expect(container.read(overallStatsProvider).streaks.current, 1);
    expect(container.read(dayActivityProvider)[today.addDays(-1)], isNull);

    // Delete.
    await sessions.delete('d0');
    expect(container.read(progressProvider).completed, 350);
    expect(container.read(overallStatsProvider).streaks.current, 0);
    expect(container.read(overallStatsProvider).streaks.activeDays, 2);
  });

  test('target change updates remaining without touching data', () async {
    await container.read(sessionsProvider.notifier).addManual(
        id: 'x',
        date: container.read(todayProvider),
        durationSeconds: 60,
        exactCount: 500,
        useEstimate: false);
    await container.read(targetProvider.notifier).set(400);
    final p = container.read(progressProvider);
    expect(p.remaining, 0);
    expect(p.completed, 500);
    expect(p.isReached, isTrue);
  });

  test('verified session pulls estimates toward the real pace', () async {
    SharedPreferences.setMockInitialValues({});
    await container.read(paceCorrectionProvider.notifier).set(0.87);
    await calibrate(66);
    expect(container.read(effectivePaceProvider)!.pace, closeTo(57.42, 0.01));

    // A real 3-minute session where 165 (55/min) were actually counted.
    final s = await timedSession(const Duration(minutes: 3));
    await container
        .read(sessionsProvider.notifier)
        .edit(s, exactCount: 165, note: null);
    final eff = container.read(effectivePaceProvider)!;
    expect(eff.verifiedCount, 1);
    expect(eff.pace, closeTo(57.42 * 2 / 3 + 55 / 3, 0.01));

    // The next session is estimated with the improved pace; the first keeps
    // its exact count.
    final next = await timedSession(const Duration(minutes: 10));
    expect(next.paceUsed, closeTo(eff.pace, 0.0001));
    expect(container.read(sessionByIdProvider(s.id))!.count, 165);
  });

  test('restoring an unfinished session after restart', () async {
    await container.read(activeSessionProvider.notifier).start();
    final id = container.read(activeSessionProvider).value!.id;

    // New container = app relaunch, same database.
    final relaunched = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      sharedPreferencesProvider
          .overrideWithValue(await SharedPreferences.getInstance()),
      clockProvider.overrideWithValue(() => clock),
    ]);
    addTearDown(relaunched.dispose);
    final restored = await relaunched.read(activeSessionProvider.future);
    expect(restored?.id, id);
    // Start on relaunch must not create a duplicate.
    final again =
        await relaunched.read(activeSessionProvider.notifier).start();
    expect(again.id, id);
    expect(DateKey.fromDateTime(restored!.startedAt), DateKey(2026, 11, 27));
  });
}
