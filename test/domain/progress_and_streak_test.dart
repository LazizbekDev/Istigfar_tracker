import 'package:flutter_test/flutter_test.dart';
import 'package:istigfar_tracker/core/utils/date_key.dart';
import 'package:istigfar_tracker/domain/entities/session.dart';
import 'package:istigfar_tracker/domain/logic/activity_calculator.dart';
import 'package:istigfar_tracker/domain/logic/progress_calculator.dart';
import 'package:istigfar_tracker/domain/logic/session_factory.dart';

final _now = DateTime(2026, 11, 27, 18);

Session exact(String id, DateKey d, int count, {int seconds = 600}) =>
    SessionFactory.manual(
        id: id, date: d, durationSeconds: seconds, exactCount: count, now: _now);

Session estimated(String id, DateKey d, int seconds, double pace) =>
    SessionFactory.manual(
        id: id,
        date: d,
        durationSeconds: seconds,
        pace: PaceContext(pace: pace, calibrationVersion: 1),
        now: _now);

Session timeOnly(String id, DateKey d, {int seconds = 300}) =>
    SessionFactory.manual(
        id: id, date: d, durationSeconds: seconds, useEstimate: false, now: _now);

void main() {
  final today = DateKey(2026, 11, 27);

  group('8. Target progress', () {
    test('combined total, remaining, percentage', () {
      final sessions = [
        exact('a', today, 2250),
        estimated('b', today, 600, 1020), // 10 min × 1020 = 10 200
      ];
      final p = TargetProgress(
          target: 40000, totals: CountTotals.from(sessions), pace: 44);
      expect(p.totals.exact, 2250);
      expect(p.totals.estimated, 10200);
      expect(p.completed, 12450);
      expect(p.remaining, 27550);
      expect(p.percent, closeTo(31.125, 0.0001));
      expect(p.includesEstimates, isTrue);
    });

    test('exceeding the target never gives negative remaining', () {
      final p = TargetProgress(
          target: 100,
          totals: CountTotals.from([exact('a', today, 150)]),
          pace: 44);
      expect(p.completed, 150);
      expect(p.remaining, 0);
      expect(p.isReached, isTrue);
      expect(p.fraction, 1.5);
      expect(p.remainingMinutes, 0);
    });

    test('changing the target only changes derived values', () {
      final totals = CountTotals.from([exact('a', today, 1000)]);
      expect(TargetProgress(target: 40000, totals: totals, pace: null).remaining,
          39000);
      expect(TargetProgress(target: 2000, totals: totals, pace: null).remaining,
          1000);
    });

    test('the same session is never counted twice', () {
      final s = exact('a', today, 100);
      expect(CountTotals.from([s, s]).combined, 100);
    });

    test('time-only sessions add duration but no count', () {
      final t = CountTotals.from([timeOnly('a', today, seconds: 300)]);
      expect(t.combined, 0);
      expect(t.totalSeconds, 300);
      expect(t.includesEstimates, isFalse);
    });
  });

  group('9. Remaining time estimation', () {
    test('remaining / stable pace', () {
      final p = TargetProgress(
          target: 40000,
          totals: CountTotals.from([exact('a', today, 12550)]),
          pace: 44);
      // 27 450 / 44 = 623.86 min ≈ 10.4 h
      expect(p.remainingMinutes, closeTo(623.86, 0.01));
    });

    test('no calibration → no projection', () {
      final p = TargetProgress(
          target: 40000, totals: CountTotals.empty, pace: null);
      expect(p.remainingMinutes, isNull);
    });
  });

  group('10. Daily streak calculation', () {
    Set<DateKey> days(List<int> offsets) =>
        {for (final o in offsets) today.addDays(-o)};

    test('consecutive days ending today', () {
      final s = ActivityCalculator.streaks(days([0, 1, 2, 3]), today);
      expect(s.current, 4);
      expect(s.longest, 4);
      expect(s.activeDays, 4);
    });

    test('streak still counts if today is not yet active', () {
      expect(ActivityCalculator.streaks(days([1, 2, 3]), today).current, 3);
    });

    test('a gap of one missed day resets current but keeps longest', () {
      final s = ActivityCalculator.streaks(days([0, 2, 3, 4, 5, 6]), today);
      expect(s.current, 1);
      expect(s.longest, 5);
      expect(s.activeDays, 6);
    });

    test('no recent activity → current streak zero', () {
      final s = ActivityCalculator.streaks(days([3, 4]), today);
      expect(s.current, 0);
      expect(s.longest, 2);
    });

    test('future dates never count', () {
      final s = ActivityCalculator.streaks(
          {today, today.addDays(1), today.addDays(2)}, today);
      expect(s.current, 1);
      expect(s.activeDays, 1);
    });

    test('multiple sessions on the same day = one active day', () {
      final sessions = [
        exact('a', today, 10),
        exact('b', today, 20),
        exact('c', today.previous, 5),
      ];
      final active = ActivityCalculator.activeDays(sessions, today);
      expect(active.length, 2);
      expect(ActivityCalculator.streaks(active, today).current, 2);
    });

    test('streaks across month and year boundaries', () {
      final ny = DateKey(2027, 1, 1);
      final s = ActivityCalculator.streaks(
          {DateKey(2026, 12, 30), DateKey(2026, 12, 31), ny}, ny);
      expect(s.current, 3);
    });

    test('adding a previous session can bridge a gap', () {
      final before = [exact('a', today, 1), exact('b', today.addDays(-2), 1)];
      expect(
          ActivityCalculator.streaks(
                  ActivityCalculator.activeDays(before, today), today)
              .current,
          1);
      final after = [...before, exact('c', today.previous, 1)];
      expect(
          ActivityCalculator.streaks(
                  ActivityCalculator.activeDays(after, today), today)
              .current,
          3);
    });

    test('empty history', () {
      final s = ActivityCalculator.streaks({}, today);
      expect(s.current, 0);
      expect(s.longest, 0);
      expect(s.activeDays, 0);
    });
  });

  group('13. Calendar activity aggregation', () {
    test('sessions grouped by local day with per-day totals', () {
      final sessions = [
        exact('a', today, 100, seconds: 120),
        estimated('b', today, 600, 40),
        timeOnly('c', today.previous, seconds: 60),
      ];
      final byDay = ActivityCalculator.byDay(sessions);
      expect(byDay.length, 2);
      final t = byDay[today]!;
      expect(t.sessions.length, 2);
      expect(t.totals.exact, 100);
      expect(t.totals.estimated, 400);
      expect(t.totals.combined, 500);
      expect(t.totals.totalSeconds, 720);
      expect(byDay[today.previous]!.isActive, isTrue);
      expect(byDay[today.previous]!.totals.combined, 0);
    });

    test('range fills empty days', () {
      final byDay = ActivityCalculator.byDay([exact('a', today, 1)]);
      final week = ActivityCalculator.range(
          byDay, today.startOfWeek, today.startOfWeek.addDays(6));
      expect(week.length, 7);
      expect(week.where((d) => d.isActive).length, 1);
    });

    test('overall stats daily average uses active days', () {
      final stats = OverallStats.from([
        exact('a', today, 300, seconds: 600),
        exact('b', today, 100, seconds: 600),
        exact('c', today.addDays(-3), 200, seconds: 600),
      ], today);
      expect(stats.streaks.activeDays, 2);
      expect(stats.dailyAverageCount, 300);
      expect(stats.dailyAverageMinutes, 15);
    });
  });

  group('DateKey', () {
    test('parse/format round trip and validation', () {
      expect(DateKey.parse('2026-02-28').toString(), '2026-02-28');
      expect(() => DateKey.parse('2026-02-30'), throwsFormatException);
      expect(() => DateKey.parse('garbage'), throwsFormatException);
    });

    test('daysUntil is DST-safe', () {
      expect(DateKey(2026, 3, 1).daysUntil(DateKey(2026, 4, 1)), 31);
      expect(DateKey(2026, 10, 20).daysUntil(DateKey(2026, 11, 5)), 16);
    });
  });
}
