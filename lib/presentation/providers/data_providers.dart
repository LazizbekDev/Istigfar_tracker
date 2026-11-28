import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_key.dart';
import '../../core/utils/id_generator.dart';
import '../../domain/entities/active_session.dart';
import '../../domain/entities/calibration_measurement.dart';
import '../../domain/entities/session.dart';
import '../../domain/logic/activity_calculator.dart';
import '../../domain/logic/pace_calculator.dart';
import '../../domain/logic/progress_calculator.dart';
import '../../domain/logic/session_factory.dart';
import 'core_providers.dart';

// ---------------------------------------------------------------------------
// Sessions
// ---------------------------------------------------------------------------

final sessionsProvider =
    AsyncNotifierProvider<SessionsNotifier, List<Session>>(SessionsNotifier.new);

class SessionsNotifier extends AsyncNotifier<List<Session>> {
  @override
  Future<List<Session>> build() => ref.watch(sessionRepositoryProvider).all();

  Future<void> reload() async {
    state = AsyncData(await ref.read(sessionRepositoryProvider).all());
  }

  /// Adds a previous session. Returns false if it was a duplicate.
  Future<bool> addManual({
    required String id,
    required DateKey date,
    required int durationSeconds,
    int? exactCount,
    required bool useEstimate,
    String? note,
  }) async {
    final today = ref.read(todayProvider);
    if (date.isAfter(today)) {
      throw ArgumentError('Kelajakdagi sana tanlanishi mumkin emas');
    }
    final calibration = await ref.read(calibrationProvider.future);
    // Computed here: reading paceContextProvider would depend on this
    // notifier's own state (circular).
    final eff = PaceCalculator.effective(
      calibration: calibration.summary,
      correction: ref.read(paceCorrectionProvider),
      verifiedPaces: verifiedSessionPaces(state.value ?? const []),
    );
    final session = SessionFactory.manual(
      id: id,
      date: date,
      durationSeconds: durationSeconds,
      exactCount: exactCount,
      useEstimate: useEstimate,
      pace: eff == null
          ? null
          : PaceContext(pace: eff.pace, calibrationVersion: calibration.version),
      note: note,
      now: ref.read(clockProvider)(),
    );
    final ok = await ref.read(sessionRepositoryProvider).insert(session);
    await reload();
    return ok;
  }

  Future<Session> edit(
    Session original, {
    DateKey? date,
    int? durationSeconds,
    required int? exactCount,
    String? note,
  }) async {
    if (date != null && date.isAfter(ref.read(todayProvider))) {
      throw ArgumentError('Kelajakdagi sana tanlanishi mumkin emas');
    }
    final updated = SessionFactory.edit(
      original,
      date: date,
      durationSeconds: durationSeconds,
      exactCount: exactCount,
      note: note,
      now: ref.read(clockProvider)(),
    );
    await ref.read(sessionRepositoryProvider).update(updated);
    await reload();
    return updated;
  }

  Future<void> delete(String id) async {
    await ref.read(sessionRepositoryProvider).delete(id);
    await reload();
  }
}

/// A single session by id (null if deleted).
final sessionByIdProvider = Provider.family<Session?, String>((ref, id) {
  final list = ref.watch(sessionsProvider).value ?? const [];
  for (final s in list) {
    if (s.id == id) return s;
  }
  return null;
});

// ---------------------------------------------------------------------------
// Calibration
// ---------------------------------------------------------------------------

class CalibrationState {
  final List<CalibrationMeasurement> measurements;
  final int version;
  final PaceSummary? summary;

  CalibrationState(this.measurements, this.version)
      : summary = PaceCalculator.summarize(measurements);
}

final calibrationProvider =
    AsyncNotifierProvider<CalibrationNotifier, CalibrationState>(
        CalibrationNotifier.new);

class CalibrationNotifier extends AsyncNotifier<CalibrationState> {
  @override
  Future<CalibrationState> build() => _load();

  Future<CalibrationState> _load() async {
    final repo = ref.read(calibrationRepositoryProvider);
    return CalibrationState(await repo.all(), await repo.version());
  }

  /// Adds a measurement. Existing sessions are never recalculated.
  Future<CalibrationMeasurement> add({
    required int durationSeconds,
    required int count,
    required DateTime measuredAt,
  }) async {
    final m = CalibrationMeasurement(
      id: generateId(),
      measuredAt: measuredAt,
      durationSeconds: durationSeconds,
      count: count,
    );
    await ref.read(calibrationRepositoryProvider).add(m);
    state = AsyncData(await _load());
    return m;
  }

  Future<void> delete(String id) async {
    await ref.read(calibrationRepositoryProvider).delete(id);
    state = AsyncData(await _load());
  }
}

/// Calibration measurement statistics, or null without valid measurements.
final paceSummaryProvider = Provider<PaceSummary?>(
    (ref) => ref.watch(calibrationProvider).value?.summary);

/// Attention correction applied to calibration results.
final paceCorrectionProvider =
    NotifierProvider<PaceCorrectionNotifier, double>(PaceCorrectionNotifier.new);

class PaceCorrectionNotifier extends Notifier<double> {
  @override
  double build() => ref.watch(settingsRepositoryProvider).paceCorrection;

  Future<void> set(double value) async {
    await ref.read(settingsRepositoryProvider).setPaceCorrection(value);
    state = ref.read(settingsRepositoryProvider).paceCorrection;
  }
}

/// The pace used for all new estimates and projections.
final effectivePaceProvider = Provider<EffectivePace?>((ref) {
  final sessions = ref.watch(sessionsProvider).value ?? const <Session>[];
  return PaceCalculator.effective(
    calibration: ref.watch(paceSummaryProvider),
    correction: ref.watch(paceCorrectionProvider),
    verifiedPaces: verifiedSessionPaces(sessions),
  );
});

/// Pace + calibration version stored on newly created sessions.
final paceContextProvider = Provider<PaceContext?>((ref) {
  final eff = ref.watch(effectivePaceProvider);
  if (eff == null) return null;
  return PaceContext(
    pace: eff.pace,
    calibrationVersion: ref.watch(calibrationProvider).value?.version ?? 0,
  );
});

// ---------------------------------------------------------------------------
// Target
// ---------------------------------------------------------------------------

final targetProvider = NotifierProvider<TargetNotifier, int>(TargetNotifier.new);

class TargetNotifier extends Notifier<int> {
  @override
  int build() => ref.watch(settingsRepositoryProvider).target;

  Future<void> set(int value) async {
    await ref.read(settingsRepositoryProvider).setTarget(value);
    state = value;
  }
}

// ---------------------------------------------------------------------------
// Active session
// ---------------------------------------------------------------------------

final activeSessionProvider =
    AsyncNotifierProvider<ActiveSessionNotifier, ActiveSession?>(
        ActiveSessionNotifier.new);

class ActiveSessionNotifier extends AsyncNotifier<ActiveSession?> {
  bool _busy = false;

  @override
  Future<ActiveSession?> build() =>
      ref.watch(activeSessionRepositoryProvider).load();

  /// Starts a session (or returns the one already running).
  Future<ActiveSession> start() async {
    final existing = state.value;
    if (existing != null) return existing;
    final s = await ref
        .read(activeSessionRepositoryProvider)
        .start(ref.read(clockProvider)());
    state = AsyncData(s);
    return s;
  }

  Future<void> pause() => _update((a, now) => a.pause(now));
  Future<void> resume() => _update((a, now) => a.resume(now));

  Future<void> _update(
      ActiveSession Function(ActiveSession a, DateTime now) change) async {
    final current = state.value;
    if (current == null || _busy) return;
    _busy = true;
    try {
      final next = change(current, ref.read(clockProvider)());
      await ref.read(activeSessionRepositoryProvider).save(next);
      state = AsyncData(next);
    } finally {
      _busy = false;
    }
  }

  /// Finishes and saves the session.
  ///
  /// Returns the saved session, or null if nothing was saved (already
  /// finished, or shorter than one second).
  Future<Session?> stop() async {
    if (_busy) return null;
    _busy = true;
    try {
      await ref.read(calibrationProvider.future);
      await ref.read(sessionsProvider.future);
      final pace = ref.read(paceContextProvider);
      final now = ref.read(clockProvider)();
      final saved = await ref.read(activeSessionRepositoryProvider).finish(
          (active) =>
              SessionFactory.finishActive(active, now: now, pace: pace));
      state = const AsyncData(null);
      await ref.read(sessionsProvider.notifier).reload();
      return saved;
    } finally {
      _busy = false;
    }
  }
}

// ---------------------------------------------------------------------------
// Derived statistics
// ---------------------------------------------------------------------------

final progressProvider = Provider<TargetProgress>((ref) {
  final sessions = ref.watch(sessionsProvider).value ?? const [];
  return TargetProgress(
    target: ref.watch(targetProvider),
    totals: CountTotals.from(sessions),
    pace: ref.watch(effectivePaceProvider)?.pace,
  );
});

final dayActivityProvider = Provider<Map<DateKey, DayActivity>>((ref) =>
    ActivityCalculator.byDay(ref.watch(sessionsProvider).value ?? const []));

final overallStatsProvider = Provider<OverallStats>((ref) => OverallStats.from(
    ref.watch(sessionsProvider).value ?? const [], ref.watch(todayProvider)));

final todayActivityProvider = Provider<DayActivity>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(dayActivityProvider)[today] ?? DayActivity(today, const []);
});

/// Date of the earliest recorded activity, if any.
final firstActivityDateProvider = Provider<DateKey?>((ref) {
  final days = ref.watch(dayActivityProvider).keys.toList()..sort();
  return days.isEmpty ? null : days.first;
});
