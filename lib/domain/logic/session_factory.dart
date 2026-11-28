import '../../core/utils/date_key.dart';
import '../entities/active_session.dart';
import '../entities/session.dart';
import 'count_estimator.dart';

/// Current calibration context used when creating new sessions.
class PaceContext {
  final double pace;
  final int calibrationVersion;
  const PaceContext({required this.pace, required this.calibrationVersion});
}

/// Builds validated [Session] records. Pure; no I/O.
class SessionFactory {
  /// Completes an [ActiveSession] at [now].
  ///
  /// Returns null if the active duration is shorter than one second.
  static Session? finishActive(
    ActiveSession active, {
    required DateTime now,
    required PaceContext? pace,
  }) {
    final seconds = active.activeSecondsAt(now);
    if (seconds <= 0) return null;
    final endedAt = now.isBefore(active.startedAt) ? active.startedAt : now;
    final estimate = estimateCount(activeSeconds: seconds, pace: pace?.pace);
    final session = Session(
      id: active.id,
      startedAt: active.startedAt,
      endedAt: endedAt,
      activeSeconds: seconds,
      date: DateKey.fromDateTime(active.startedAt),
      source: SessionSource.timed,
      countType: estimate != null ? CountType.estimated : CountType.none,
      estimatedCount: estimate,
      paceUsed: estimate != null ? pace!.pace : null,
      calibrationVersion: estimate != null ? pace!.calibrationVersion : null,
      createdAt: now,
      updatedAt: now,
    );
    session.validate();
    return session;
  }

  /// Builds a manually-entered previous session.
  ///
  /// If [exactCount] is given it is authoritative. Otherwise, if
  /// [useEstimate] is true and a [pace] exists, an estimate is stored.
  static Session manual({
    required String id,
    required DateKey date,
    required int durationSeconds,
    int? exactCount,
    bool useEstimate = true,
    PaceContext? pace,
    String? note,
    required DateTime now,
  }) {
    if (durationSeconds <= 0) {
      throw ArgumentError('Davomiylik noldan katta bo\'lishi kerak');
    }
    if (exactCount != null && exactCount < 0) {
      throw ArgumentError('Son manfiy bo\'lishi mumkin emas');
    }
    final estimate = useEstimate
        ? estimateCount(activeSeconds: durationSeconds, pace: pace?.pace)
        : null;
    final hasEstimate = estimate != null;
    final CountType type = exactCount != null
        ? CountType.exact
        : (hasEstimate ? CountType.estimated : CountType.none);

    // Manual sessions on a past day are placed at noon of that day; on today
    // they end now. Timestamps are informational – [date] decides the day.
    final today = DateKey.fromDateTime(now);
    final endedAt = date == today
        ? now
        : date.startOfDay.add(const Duration(hours: 12));
    final startedAt = endedAt.subtract(Duration(seconds: durationSeconds));

    final session = Session(
      id: id,
      startedAt: startedAt,
      endedAt: endedAt,
      activeSeconds: durationSeconds,
      date: date,
      source: SessionSource.manual,
      countType: type,
      exactCount: exactCount,
      estimatedCount: estimate,
      paceUsed: hasEstimate ? pace!.pace : null,
      calibrationVersion: hasEstimate ? pace!.calibrationVersion : null,
      note: _cleanNote(note),
      createdAt: now,
      updatedAt: now,
    );
    session.validate();
    return session;
  }

  /// Applies an explicit user edit to [original].
  ///
  /// Estimates keep the pace that was originally used for this session, so
  /// later calibration changes never rewrite history.
  static Session edit(
    Session original, {
    DateKey? date,
    int? durationSeconds,
    required int? exactCount,
    String? note,
    required DateTime now,
  }) {
    final newDate = original.isManual ? (date ?? original.date) : original.date;
    final newDuration = original.isManual
        ? (durationSeconds ?? original.activeSeconds)
        : original.activeSeconds;
    if (newDuration <= 0) {
      throw ArgumentError('Davomiylik noldan katta bo\'lishi kerak');
    }
    if (exactCount != null && exactCount < 0) {
      throw ArgumentError('Son manfiy bo\'lishi mumkin emas');
    }

    // Re-estimate only with the historical pace stored on this session.
    final estimate = original.paceUsed != null
        ? estimateCount(activeSeconds: newDuration, pace: original.paceUsed)
        : null;
    final CountType type = exactCount != null
        ? CountType.exact
        : (estimate != null ? CountType.estimated : CountType.none);

    var startedAt = original.startedAt;
    var endedAt = original.endedAt;
    if (original.isManual &&
        (newDate != original.date || newDuration != original.activeSeconds)) {
      endedAt = newDate == original.date
          ? original.endedAt
          : newDate.startOfDay.add(const Duration(hours: 12));
      startedAt = endedAt.subtract(Duration(seconds: newDuration));
    }

    final updated = original.copyWith(
      startedAt: startedAt,
      endedAt: endedAt,
      activeSeconds: newDuration,
      date: newDate,
      countType: type,
      exactCount: () => exactCount,
      estimatedCount: () => estimate,
      note: () => _cleanNote(note),
      updatedAt: now,
    );
    updated.validate();
    return updated;
  }

  static String? _cleanNote(String? note) {
    final trimmed = note?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
