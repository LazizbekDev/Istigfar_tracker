import '../../core/utils/date_key.dart';
import '../entities/session.dart';
import 'progress_calculator.dart';

/// Activity aggregated for one calendar day.
class DayActivity {
  final DateKey date;
  final List<Session> sessions;
  final CountTotals totals;

  DayActivity(this.date, List<Session> sessions)
      : sessions = List.unmodifiable(sessions),
        totals = CountTotals.from(sessions);

  bool get isActive => sessions.isNotEmpty;
}

class StreakInfo {
  final int current;
  final int longest;
  final int activeDays;
  const StreakInfo({
    required this.current,
    required this.longest,
    required this.activeDays,
  });

  static const empty = StreakInfo(current: 0, longest: 0, activeDays: 0);
}

class ActivityCalculator {
  /// Groups sessions by their local calendar day.
  static Map<DateKey, DayActivity> byDay(Iterable<Session> sessions) {
    final grouped = <DateKey, List<Session>>{};
    final seen = <String>{};
    for (final s in sessions) {
      if (!seen.add(s.id)) continue;
      grouped.putIfAbsent(s.date, () => []).add(s);
    }
    return grouped.map((k, v) {
      v.sort((a, b) => a.startedAt.compareTo(b.startedAt));
      return MapEntry(k, DayActivity(k, v));
    });
  }

  /// Active days (at least one valid session), excluding future dates.
  static Set<DateKey> activeDays(Iterable<Session> sessions, DateKey today) => {
        for (final s in sessions)
          if (s.activeSeconds > 0 && !s.date.isAfter(today)) s.date,
      };

  /// Streaks are informational only.
  ///
  /// The current streak is still alive if the last active day was yesterday
  /// — the user has the rest of today, with no penalty.
  static StreakInfo streaks(Set<DateKey> days, DateKey today) {
    final valid = days.where((d) => !d.isAfter(today)).toList()..sort();
    if (valid.isEmpty) return StreakInfo.empty;

    var longest = 1, run = 1;
    for (var i = 1; i < valid.length; i++) {
      if (valid[i - 1].daysUntil(valid[i]) == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > longest) longest = run;
    }

    final set = valid.toSet();
    var current = 0;
    var cursor = set.contains(today) ? today : today.previous;
    while (set.contains(cursor)) {
      current++;
      cursor = cursor.previous;
    }

    return StreakInfo(current: current, longest: longest, activeDays: set.length);
  }

  /// One [DayActivity] for every day from [start] to [end] inclusive.
  static List<DayActivity> range(
    Map<DateKey, DayActivity> byDay,
    DateKey start,
    DateKey end,
  ) {
    final out = <DayActivity>[];
    for (var d = start; !d.isAfter(end); d = d.next) {
      out.add(byDay[d] ?? DayActivity(d, const []));
    }
    return out;
  }
}

/// Overall statistics derived entirely from stored sessions.
class OverallStats {
  final CountTotals totals;
  final StreakInfo streaks;

  const OverallStats({required this.totals, required this.streaks});

  /// Average combined count per active day.
  double get dailyAverageCount =>
      streaks.activeDays == 0 ? 0 : totals.combined / streaks.activeDays;

  /// Average active minutes per active day.
  double get dailyAverageMinutes => streaks.activeDays == 0
      ? 0
      : totals.totalSeconds / 60 / streaks.activeDays;

  factory OverallStats.from(Iterable<Session> sessions, DateKey today) {
    final list = sessions.toList();
    return OverallStats(
      totals: CountTotals.from(list),
      streaks: ActivityCalculator.streaks(
          ActivityCalculator.activeDays(list, today), today),
    );
  }
}
