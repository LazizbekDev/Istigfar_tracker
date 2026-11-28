import 'package:flutter_test/flutter_test.dart';
import 'package:istigfar_tracker/core/utils/date_key.dart';
import 'package:istigfar_tracker/domain/entities/active_session.dart';
import 'package:istigfar_tracker/domain/entities/session.dart';
import 'package:istigfar_tracker/domain/logic/session_factory.dart';

void main() {
  final t0 = DateTime(2026, 11, 27, 9, 0, 0);

  group('1. Session duration calculation', () {
    test('elapsed time is derived from timestamps', () {
      final s = ActiveSession(id: 'a', startedAt: t0);
      expect(s.activeSecondsAt(t0), 0);
      expect(s.activeSecondsAt(t0.add(const Duration(minutes: 18, seconds: 44))),
          18 * 60 + 44);
    });

    test('time while the app is backgrounded is still counted', () {
      // No ticks happened in between – only the timestamps matter.
      final s = ActiveSession(id: 'a', startedAt: t0);
      expect(s.activeSecondsAt(t0.add(const Duration(hours: 2))), 7200);
    });

    test('never negative if the clock moves backwards', () {
      final s = ActiveSession(id: 'a', startedAt: t0);
      expect(s.activeSecondsAt(t0.subtract(const Duration(hours: 1))), 0);
    });

    test('finishing produces a session with the active duration', () {
      final s = ActiveSession(id: 'a', startedAt: t0);
      final done = SessionFactory.finishActive(s,
          now: t0.add(const Duration(minutes: 10)), pace: null)!;
      expect(done.activeSeconds, 600);
      expect(done.id, 'a');
      expect(done.source, SessionSource.timed);
      expect(done.date, DateKey(2026, 11, 27));
      expect(done.endedAt, t0.add(const Duration(minutes: 10)));
    });

    test('a zero-length session is not saved', () {
      final s = ActiveSession(id: 'a', startedAt: t0);
      expect(SessionFactory.finishActive(s, now: t0, pace: null), isNull);
      expect(
          SessionFactory.finishActive(s,
              now: t0.subtract(const Duration(seconds: 5)), pace: null),
          isNull);
    });

    test('a session crossing midnight belongs to its start day', () {
      final late = DateTime(2026, 11, 27, 23, 50);
      final s = ActiveSession(id: 'a', startedAt: late);
      final done = SessionFactory.finishActive(s,
          now: late.add(const Duration(minutes: 20)), pace: null)!;
      expect(done.date, DateKey(2026, 11, 27));
      expect(done.activeSeconds, 1200);
    });
  });

  group('2. Pause and resume', () {
    test('paused time is excluded', () {
      var s = ActiveSession(id: 'a', startedAt: t0);
      s = s.pause(t0.add(const Duration(minutes: 5)));
      expect(s.isPaused, isTrue);
      // Clock keeps running, elapsed is frozen while paused.
      expect(s.activeSecondsAt(t0.add(const Duration(minutes: 30))), 300);
      s = s.resume(t0.add(const Duration(minutes: 30)));
      expect(s.isPaused, isFalse);
      expect(s.pausedTotalMs, 25 * 60 * 1000);
      expect(s.activeSecondsAt(t0.add(const Duration(minutes: 35))), 600);
    });

    test('multiple pauses accumulate', () {
      var s = ActiveSession(id: 'a', startedAt: t0);
      s = s.pause(t0.add(const Duration(minutes: 1)));
      s = s.resume(t0.add(const Duration(minutes: 2)));
      s = s.pause(t0.add(const Duration(minutes: 3)));
      s = s.resume(t0.add(const Duration(minutes: 5)));
      expect(s.activeSecondsAt(t0.add(const Duration(minutes: 10))), 7 * 60);
    });

    test('pause/resume are idempotent', () {
      var s = ActiveSession(id: 'a', startedAt: t0);
      final p1 = s.pause(t0.add(const Duration(minutes: 1)));
      final p2 = p1.pause(t0.add(const Duration(minutes: 9)));
      expect(p2.pausedAt, p1.pausedAt);
      s = p2.resume(t0.add(const Duration(minutes: 2)));
      expect(s.resume(t0.add(const Duration(minutes: 3))).pausedTotalMs,
          s.pausedTotalMs);
    });

    test('stopping while paused excludes the open pause', () {
      var s = ActiveSession(id: 'a', startedAt: t0);
      s = s.pause(t0.add(const Duration(minutes: 4)));
      final done = SessionFactory.finishActive(s,
          now: t0.add(const Duration(minutes: 20)), pace: null)!;
      expect(done.activeSeconds, 240);
    });

    test('a clock moving backwards during a pause adds no negative time', () {
      var s = ActiveSession(id: 'a', startedAt: t0);
      s = s.pause(t0.add(const Duration(minutes: 10)));
      s = s.resume(t0.add(const Duration(minutes: 5)));
      expect(s.pausedTotalMs, 0);
    });
  });
}
