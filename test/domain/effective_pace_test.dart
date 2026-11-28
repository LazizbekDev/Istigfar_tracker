import 'package:flutter_test/flutter_test.dart';
import 'package:istigfar_tracker/core/utils/date_key.dart';
import 'package:istigfar_tracker/domain/entities/active_session.dart';
import 'package:istigfar_tracker/domain/entities/calibration_measurement.dart';
import 'package:istigfar_tracker/domain/logic/pace_calculator.dart';
import 'package:istigfar_tracker/domain/logic/session_factory.dart';

PaceSummary cal(List<int> perMinute) => PaceCalculator.summarize([
      for (var i = 0; i < perMinute.length; i++)
        CalibrationMeasurement(
            id: '$i',
            measuredAt: DateTime(2026, 11, 1),
            durationSeconds: 60,
            count: perMinute[i]),
    ])!;

void main() {
  group('Effective pace (attention correction + verified sessions)', () {
    test('calibration is scaled by the attention correction', () {
      final e = PaceCalculator.effective(
          calibration: cal([66]), correction: 0.87, verifiedPaces: [])!;
      expect(e.source, PaceSource.calibration);
      expect(e.pace, closeTo(57.42, 0.01));
    });

    test('reported case: calibration 66, real session 55', () {
      // Default correction brings 66 close to the real 55.
      final before = PaceCalculator.effective(
          calibration: cal([66]),
          correction: PaceCalculator.defaultCorrection,
          verifiedPaces: [])!;
      expect((before.pace - 55).abs(), lessThan((66 - 55).abs()));

      // One verified session moves the pace a third of the way to reality.
      final one = PaceCalculator.effective(
          calibration: cal([66]), correction: 0.87, verifiedPaces: [55])!;
      expect(one.source, PaceSource.blended);
      expect(one.pace, closeTo(57.42 * 2 / 3 + 55 / 3, 0.01));

      // Three verified sessions: only the real-world pace is used.
      final three = PaceCalculator.effective(
          calibration: cal([66]),
          correction: 0.87,
          verifiedPaces: [55, 54, 57])!;
      expect(three.source, PaceSource.verified);
      expect(three.pace, 55);
    });

    test('verified sessions alone are enough', () {
      final e = PaceCalculator.effective(
          calibration: null, correction: 0.87, verifiedPaces: [50])!;
      expect(e.source, PaceSource.verified);
      expect(e.pace, 50);
    });

    test('no data → no pace', () {
      expect(
          PaceCalculator.effective(
              calibration: null, correction: 0.87, verifiedPaces: []),
          isNull);
    });

    test('correction is clamped to the allowed range', () {
      final e = PaceCalculator.effective(
          calibration: cal([60]), correction: 5, verifiedPaces: [])!;
      expect(e.correction, PaceCalculator.maxCorrection);
      expect(e.pace, 60);
    });

    test('preliminary until 3 data points of either kind', () {
      expect(
          PaceCalculator.effective(
                  calibration: cal([60, 61]), correction: 1, verifiedPaces: [])!
              .isPreliminary,
          isTrue);
      expect(
          PaceCalculator.effective(
                  calibration: cal([60]),
                  correction: 1,
                  verifiedPaces: [50, 51, 52])!
              .isPreliminary,
          isFalse);
    });

    test('only timed sessions with an exact count of 1+ minute are verified',
        () {
      final now = DateTime(2026, 11, 27, 9);
      final timed = SessionFactory.finishActive(
          ActiveSession(id: 't', startedAt: now),
          now: now.add(const Duration(minutes: 3)),
          pace: null)!;
      final verified = SessionFactory.edit(timed,
          exactCount: 165, note: null, now: now); // 55 / min
      final short = SessionFactory.edit(
          SessionFactory.finishActive(ActiveSession(id: 's', startedAt: now),
              now: now.add(const Duration(seconds: 30)), pace: null)!,
          exactCount: 30,
          note: null,
          now: now);
      final manual = SessionFactory.manual(
          id: 'm',
          date: DateKey(2026, 11, 26),
          durationSeconds: 600,
          exactCount: 500,
          now: now);
      expect(verifiedSessionPaces([verified, short, manual, timed]), [55]);
    });
  });
}
