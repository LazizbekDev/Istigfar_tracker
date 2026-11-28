import '../entities/calibration_measurement.dart';
import '../entities/session.dart';

/// Summary of all valid calibration measurements.
class PaceSummary {
  final int measurementCount;
  final double average;
  final double median;
  final double highest;
  final double lowest;

  const PaceSummary({
    required this.measurementCount,
    required this.average,
    required this.median,
    required this.highest,
    required this.lowest,
  });

  /// The stable pace used for estimates: the median, never the maximum.
  double get stablePace => median;

  /// Fewer than three measurements – the pace is only preliminary.
  bool get isPreliminary => measurementCount < PaceCalculator.minimumForStable;
}

/// Where the pace used for estimates comes from.
enum PaceSource {
  /// Calibration median × attention correction.
  calibration,

  /// Mix of corrected calibration and verified real sessions.
  blended,

  /// Median of verified real sessions only.
  verified,
}

/// The pace actually used for estimates and projections.
///
/// Calibration is done with focused attention, so it overstates the natural
/// pace of ordinary sessions. It is therefore scaled by [correction]. Timed
/// sessions where the user entered an exact count measure the real pace
/// directly; as they accumulate they replace the corrected calibration.
class EffectivePace {
  final double pace;
  final PaceSource source;
  final PaceSummary? calibration;

  /// Attention correction applied to the calibration median (e.g. 0.87).
  final double correction;

  /// Calibration median × correction, if a calibration exists.
  final double? correctedCalibration;

  /// Median pace of verified real sessions, if any.
  final double? verifiedMedian;
  final int verifiedCount;

  const EffectivePace({
    required this.pace,
    required this.source,
    required this.calibration,
    required this.correction,
    required this.correctedCalibration,
    required this.verifiedMedian,
    required this.verifiedCount,
  });

  /// Few data points of any kind – the pace is only preliminary.
  bool get isPreliminary =>
      verifiedCount < PaceCalculator.minimumForStable &&
      (calibration?.measurementCount ?? 0) < PaceCalculator.minimumForStable;
}

class PaceCalculator {
  static const int minimumForStable = 3;

  /// Default attention correction: focused calibration typically runs
  /// 10–15% faster than natural recitation.
  static const double defaultCorrection = 0.87;
  static const double minCorrection = 0.70;
  static const double maxCorrection = 1.00;

  /// Verified sessions must be at least this long to be meaningful.
  static const int minVerifiedSeconds = 60;

  /// Combines corrected calibration and verified sessions.
  ///
  /// Weight of verified sessions grows with their number: 1 → ⅓, 2 → ⅔,
  /// 3+ → only verified sessions are used. Returns null with no data.
  static EffectivePace? effective({
    required PaceSummary? calibration,
    required double correction,
    required List<double> verifiedPaces,
  }) {
    final c = correction.clamp(minCorrection, maxCorrection).toDouble();
    final valid = verifiedPaces.where((p) => p.isFinite && p > 0).toList();
    final corrected = calibration == null ? null : calibration.median * c;
    final verified = valid.isEmpty ? null : median(valid);

    if (corrected == null && verified == null) return null;

    final double pace;
    final PaceSource source;
    if (verified == null) {
      pace = corrected!;
      source = PaceSource.calibration;
    } else if (corrected == null || valid.length >= minimumForStable) {
      pace = verified;
      source = PaceSource.verified;
    } else {
      final w = valid.length / minimumForStable;
      pace = (1 - w) * corrected + w * verified;
      source = PaceSource.blended;
    }
    return EffectivePace(
      pace: pace,
      source: source,
      calibration: calibration,
      correction: c,
      correctedCalibration: corrected,
      verifiedMedian: verified,
      verifiedCount: valid.length,
    );
  }

  /// Pace = count / duration in minutes. Returns null for invalid input.
  static double? pace({required int count, required int durationSeconds}) {
    if (count <= 0 || durationSeconds <= 0) return null;
    final p = count / (durationSeconds / 60);
    return p.isFinite ? p : null;
  }

  static double average(List<double> values) {
    if (values.isEmpty) throw ArgumentError('Bo\'sh ro\'yxat');
    return values.reduce((a, b) => a + b) / values.length;
  }

  static double median(List<double> values) {
    if (values.isEmpty) throw ArgumentError('Bo\'sh ro\'yxat');
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2;
  }

  /// Returns null when there are no valid measurements.
  static PaceSummary? summarize(Iterable<CalibrationMeasurement> measurements) {
    final paces = measurements
        .where((m) => m.isValid)
        .map((m) => m.pace)
        .toList();
    if (paces.isEmpty) return null;
    paces.sort();
    return PaceSummary(
      measurementCount: paces.length,
      average: average(paces),
      median: median(paces),
      highest: paces.last,
      lowest: paces.first,
    );
  }
}

/// Real-world paces from timed sessions where the user entered an exact count.
///
/// Manual entries are excluded: their durations are rough estimates.
List<double> verifiedSessionPaces(Iterable<Session> sessions) => [
      for (final s in sessions)
        if (s.source == SessionSource.timed &&
            s.countType == CountType.exact &&
            (s.exactCount ?? 0) > 0 &&
            s.activeSeconds >= PaceCalculator.minVerifiedSeconds)
          s.exactCount! / (s.activeSeconds / 60),
    ];
