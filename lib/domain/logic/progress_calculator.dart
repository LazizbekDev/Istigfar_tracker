import 'dart:math';

import '../entities/session.dart';

class CountTotals {
  final int exact;
  final int estimated;
  final int totalSeconds;
  final int sessionCount;

  const CountTotals({
    required this.exact,
    required this.estimated,
    required this.totalSeconds,
    required this.sessionCount,
  });

  static const empty =
      CountTotals(exact: 0, estimated: 0, totalSeconds: 0, sessionCount: 0);

  int get combined => exact + estimated;
  bool get includesEstimates => estimated > 0;

  /// Each session contributes exactly once, by its [Session.countType].
  factory CountTotals.from(Iterable<Session> sessions) {
    var exact = 0, estimated = 0, seconds = 0, n = 0;
    final seen = <String>{};
    for (final s in sessions) {
      if (!seen.add(s.id)) continue; // never count the same session twice
      n++;
      seconds += s.activeSeconds;
      switch (s.countType) {
        case CountType.exact:
          exact += s.exactCount ?? 0;
        case CountType.estimated:
          estimated += s.estimatedCount ?? 0;
        case CountType.none:
          break;
      }
    }
    return CountTotals(
        exact: exact, estimated: estimated, totalSeconds: seconds, sessionCount: n);
  }
}

class TargetProgress {
  final int target;
  final CountTotals totals;

  /// Current stable pace for projections; null when uncalibrated.
  final double? pace;

  const TargetProgress({
    required this.target,
    required this.totals,
    required this.pace,
  });

  int get completed => totals.combined;

  /// Never negative.
  int get remaining => max(0, target - completed);

  /// May exceed 1.0 when the target has been surpassed.
  double get fraction => target <= 0 ? 0 : completed / target;

  double get percent => fraction * 100;

  bool get isReached => completed >= target;

  /// True when part of [completed] comes from estimates.
  bool get includesEstimates => totals.includesEstimates;

  /// Remaining minutes = remaining / stable pace. Null without calibration.
  double? get remainingMinutes {
    if (remaining == 0) return 0;
    final p = pace;
    if (p == null || p <= 0 || !p.isFinite) return null;
    return remaining / p;
  }
}
