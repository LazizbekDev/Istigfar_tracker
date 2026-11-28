import 'dart:math';

/// An unfinished, persisted timing session.
///
/// Elapsed time is always derived from wall-clock timestamps, never from a
/// UI counter, so it stays correct across backgrounding, process death and
/// device restarts.
class ActiveSession {
  final String id;
  final DateTime startedAt;

  /// Set while the session is paused.
  final DateTime? pausedAt;

  /// Sum of all completed pause intervals, in milliseconds.
  final int pausedTotalMs;

  const ActiveSession({
    required this.id,
    required this.startedAt,
    this.pausedAt,
    this.pausedTotalMs = 0,
  });

  bool get isPaused => pausedAt != null;

  /// Active (non-paused) milliseconds at [now]. Never negative, even if the
  /// device clock was moved backwards.
  int activeMillisAt(DateTime now) {
    final end = pausedAt ?? now;
    final ms = end.millisecondsSinceEpoch -
        startedAt.millisecondsSinceEpoch -
        pausedTotalMs;
    return max(0, ms);
  }

  int activeSecondsAt(DateTime now) => activeMillisAt(now) ~/ 1000;

  ActiveSession pause(DateTime now) {
    if (isPaused) return this;
    // Guard against a clock that is behind the start time.
    final at = now.isBefore(startedAt) ? startedAt : now;
    return ActiveSession(
      id: id,
      startedAt: startedAt,
      pausedAt: at,
      pausedTotalMs: pausedTotalMs,
    );
  }

  ActiveSession resume(DateTime now) {
    final p = pausedAt;
    if (p == null) return this;
    final pauseMs = max(0, now.millisecondsSinceEpoch - p.millisecondsSinceEpoch);
    return ActiveSession(
      id: id,
      startedAt: startedAt,
      pausedAt: null,
      pausedTotalMs: pausedTotalMs + pauseMs,
    );
  }
}
