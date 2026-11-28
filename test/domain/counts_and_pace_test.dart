import 'package:flutter_test/flutter_test.dart';
import 'package:istigfar_tracker/core/utils/date_key.dart';
import 'package:istigfar_tracker/domain/entities/active_session.dart';
import 'package:istigfar_tracker/domain/entities/calibration_measurement.dart';
import 'package:istigfar_tracker/domain/entities/session.dart';
import 'package:istigfar_tracker/domain/logic/count_estimator.dart';
import 'package:istigfar_tracker/domain/logic/pace_calculator.dart';
import 'package:istigfar_tracker/domain/logic/session_factory.dart';

CalibrationMeasurement m(int count, {int seconds = 60, String id = 'x'}) =>
    CalibrationMeasurement(
        id: id,
        measuredAt: DateTime(2026, 11, 1),
        durationSeconds: seconds,
        count: count);

void main() {
  final now = DateTime(2026, 11, 27, 12);

  group('3. Estimated count calculation', () {
    test('minutes × pace, rounded to nearest', () {
      expect(estimateCount(activeSeconds: 600, pace: 44), 440);
      // 24m15s × 44 = 1067
      expect(estimateCount(activeSeconds: 24 * 60 + 15, pace: 44), 1067);
      // 90 s × 43.5 = 65.25 → 65
      expect(estimateCount(activeSeconds: 90, pace: 43.5), 65);
      // 30 s × 45 = 22.5 → 23 (round half away from zero)
      expect(estimateCount(activeSeconds: 30, pace: 45), 23);
    });

    test('no estimate without a valid pace', () {
      expect(estimateCount(activeSeconds: 600, pace: null), isNull);
      expect(estimateCount(activeSeconds: 600, pace: 0), isNull);
      expect(estimateCount(activeSeconds: 600, pace: -3), isNull);
      expect(estimateCount(activeSeconds: 600, pace: double.nan), isNull);
    });

    test('timed session uses the current pace and records it', () {
      final active = ActiveSession(id: 'a', startedAt: now);
      final s = SessionFactory.finishActive(active,
          now: now.add(const Duration(minutes: 10)),
          pace: const PaceContext(pace: 44, calibrationVersion: 3))!;
      expect(s.countType, CountType.estimated);
      expect(s.estimatedCount, 440);
      expect(s.paceUsed, 44);
      expect(s.calibrationVersion, 3);
      expect(s.count, 440);
    });

    test('timed session without calibration stores duration only', () {
      final active = ActiveSession(id: 'a', startedAt: now);
      final s = SessionFactory.finishActive(active,
          now: now.add(const Duration(minutes: 10)), pace: null)!;
      expect(s.countType, CountType.none);
      expect(s.estimatedCount, isNull);
      expect(s.paceUsed, isNull);
      expect(s.count, 0);
    });
  });

  group('4. Exact versus estimated counts', () {
    const pace = PaceContext(pace: 40, calibrationVersion: 1);

    test('exact count wins and is stored as exact', () {
      final s = SessionFactory.manual(
          id: '1',
          date: DateKey(2026, 11, 20),
          durationSeconds: 600,
          exactCount: 333,
          pace: pace,
          now: now);
      expect(s.countType, CountType.exact);
      expect(s.exactCount, 333);
      expect(s.count, 333);
    });

    test('estimate is used only when no exact count is given', () {
      final s = SessionFactory.manual(
          id: '1',
          date: DateKey(2026, 11, 20),
          durationSeconds: 600,
          pace: pace,
          now: now);
      expect(s.countType, CountType.estimated);
      expect(s.estimatedCount, 400);
      expect(s.exactCount, isNull);
    });

    test('user can opt out of estimation', () {
      final s = SessionFactory.manual(
          id: '1',
          date: DateKey(2026, 11, 20),
          durationSeconds: 600,
          useEstimate: false,
          pace: pace,
          now: now);
      expect(s.countType, CountType.none);
      expect(s.count, 0);
    });

    test('adding an exact count to an estimated session keeps both values',
        () {
      final est = SessionFactory.finishActive(
          ActiveSession(id: 'a', startedAt: now),
          now: now.add(const Duration(minutes: 10)),
          pace: pace)!;
      final exact = SessionFactory.edit(est,
          exactCount: 500, note: null, now: now);
      expect(exact.countType, CountType.exact);
      expect(exact.count, 500);
      expect(exact.estimatedCount, 400, reason: 'kept for reference');
      // Removing the exact count reverts to the stored estimate.
      final back =
          SessionFactory.edit(exact, exactCount: null, note: null, now: now);
      expect(back.countType, CountType.estimated);
      expect(back.count, 400);
    });

    test('an exact count of zero is still exact', () {
      final s = SessionFactory.manual(
          id: '1',
          date: DateKey(2026, 11, 20),
          durationSeconds: 60,
          exactCount: 0,
          pace: pace,
          now: now);
      expect(s.countType, CountType.exact);
      expect(s.count, 0);
    });

    test('validation rejects estimated sessions without a pace', () {
      final bad = Session(
        id: 'x',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 1)),
        activeSeconds: 60,
        date: DateKey(2026, 11, 27),
        source: SessionSource.timed,
        countType: CountType.estimated,
        estimatedCount: 40,
        createdAt: now,
        updatedAt: now,
      );
      expect(bad.validate, throwsArgumentError);
    });
  });

  group('5. Average and median calibration calculations', () {
    test('pace = count / minutes', () {
      expect(PaceCalculator.pace(count: 44, durationSeconds: 60), 44);
      expect(PaceCalculator.pace(count: 90, durationSeconds: 120), 45);
      expect(PaceCalculator.pace(count: 130, durationSeconds: 180),
          closeTo(43.333, 0.001));
      expect(PaceCalculator.pace(count: 0, durationSeconds: 60), isNull);
      expect(PaceCalculator.pace(count: 10, durationSeconds: 0), isNull);
    });

    test('average', () {
      expect(PaceCalculator.average([40, 44, 48]), 44);
    });

    test('median of odd and even counts', () {
      expect(PaceCalculator.median([50, 40, 44]), 44);
      expect(PaceCalculator.median([40, 44, 46, 50]), 45);
      expect(PaceCalculator.median([42]), 42);
    });

    test('summary reports all statistics', () {
      final s = PaceCalculator.summarize([
        m(40, id: 'a'),
        m(88, seconds: 120, id: 'b'), // 44/min
        m(150, seconds: 180, id: 'c'), // 50/min
      ])!;
      expect(s.measurementCount, 3);
      expect(s.average, closeTo(44.667, 0.001));
      expect(s.median, 44);
      expect(s.highest, 50);
      expect(s.lowest, 40);
    });
  });

  group('6. Stable pace calculation', () {
    test('stable pace is the median, not the highest', () {
      final s = PaceCalculator.summarize(
          [m(40, id: 'a'), m(42, id: 'b'), m(70, id: 'c')])!;
      expect(s.stablePace, 42);
      expect(s.stablePace, isNot(s.highest));
    });

    test('no measurements → no pace', () {
      expect(PaceCalculator.summarize([]), isNull);
    });

    test('fewer than three measurements is preliminary', () {
      expect(PaceCalculator.summarize([m(40)])!.isPreliminary, isTrue);
      expect(PaceCalculator.summarize([m(40, id: 'a'), m(44, id: 'b')])!
          .isPreliminary, isTrue);
      expect(
          PaceCalculator.summarize([m(40, id: 'a'), m(44, id: 'b'), m(46, id: 'c')])!
              .isPreliminary,
          isFalse);
    });

    test('invalid measurements are ignored', () {
      final s = PaceCalculator.summarize([
        m(40, id: 'a'),
        CalibrationMeasurement(
            id: 'bad', measuredAt: DateTime(2026), durationSeconds: 0, count: 5),
      ])!;
      expect(s.measurementCount, 1);
      expect(s.stablePace, 40);
    });
  });

  group('7. Historical calibration preservation (pure)', () {
    test('editing a session re-estimates with its own historical pace', () {
      final old = SessionFactory.manual(
          id: '1',
          date: DateKey(2026, 11, 1),
          durationSeconds: 600,
          pace: const PaceContext(pace: 40, calibrationVersion: 1),
          now: now);
      expect(old.estimatedCount, 400);
      // Even though the current pace may now be different, the edit uses 40.
      final edited = SessionFactory.edit(old,
          durationSeconds: 900, exactCount: null, note: null, now: now);
      expect(edited.paceUsed, 40);
      expect(edited.calibrationVersion, 1);
      expect(edited.estimatedCount, 600);
    });
  });
}
