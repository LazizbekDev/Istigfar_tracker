import '../../core/utils/date_key.dart';

/// How a session was recorded.
enum SessionSource {
  /// Recorded live with the in-app timer.
  timed,

  /// Added afterwards by the user ("Avvalgi seans").
  manual;

  static SessionSource fromName(String name) => SessionSource.values.firstWhere(
        (e) => e.name == name,
        orElse: () => throw FormatException('Noma\'lum seans turi: $name'),
      );
}

/// Which count is authoritative for a session.
enum CountType {
  /// Entered by the user. Never changed automatically.
  exact,

  /// Calculated from duration × calibrated pace.
  estimated,

  /// Duration only – no calibration existed and no exact count was given.
  none;

  static CountType fromName(String name) => CountType.values.firstWhere(
        (e) => e.name == name,
        orElse: () => throw FormatException('Noma\'lum son turi: $name'),
      );
}

class Session {
  final String id;
  final DateTime startedAt;
  final DateTime endedAt;

  /// Active recitation time; paused time is excluded.
  final int activeSeconds;

  /// The local calendar day the session belongs to.
  final DateKey date;
  final SessionSource source;
  final CountType countType;
  final int? exactCount;

  /// Kept even when an exact count overrides it, for reference only.
  final int? estimatedCount;

  /// Pace (istig'for / minute) used when [estimatedCount] was calculated.
  final double? paceUsed;

  /// Calibration version active when the estimate was calculated.
  final int? calibrationVersion;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Session({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.activeSeconds,
    required this.date,
    required this.source,
    required this.countType,
    this.exactCount,
    this.estimatedCount,
    this.paceUsed,
    this.calibrationVersion,
    this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  /// The count that contributes to totals, according to [countType].
  int get count => switch (countType) {
        CountType.exact => exactCount ?? 0,
        CountType.estimated => estimatedCount ?? 0,
        CountType.none => 0,
      };

  bool get isExact => countType == CountType.exact;
  bool get isEstimated => countType == CountType.estimated;
  bool get isManual => source == SessionSource.manual;

  /// Throws [ArgumentError] if the record violates an invariant.
  void validate() {
    if (id.isEmpty) throw ArgumentError('id bo\'sh');
    if (activeSeconds <= 0) throw ArgumentError('Davomiylik musbat bo\'lishi kerak');
    if (endedAt.isBefore(startedAt)) {
      throw ArgumentError('Tugash vaqti boshlanishdan oldin');
    }
    switch (countType) {
      case CountType.exact:
        if (exactCount == null || exactCount! < 0) {
          throw ArgumentError('Aniq son noto\'g\'ri');
        }
      case CountType.estimated:
        if (estimatedCount == null || estimatedCount! < 0) {
          throw ArgumentError('Taxminiy son noto\'g\'ri');
        }
        if (paceUsed == null || paceUsed! <= 0) {
          throw ArgumentError('Taxminiy son uchun sur\'at kerak');
        }
      case CountType.none:
        break;
    }
    if (estimatedCount != null && estimatedCount! < 0) {
      throw ArgumentError('Taxminiy son noto\'g\'ri');
    }
  }

  Session copyWith({
    DateTime? startedAt,
    DateTime? endedAt,
    int? activeSeconds,
    DateKey? date,
    CountType? countType,
    int? Function()? exactCount,
    int? Function()? estimatedCount,
    double? Function()? paceUsed,
    int? Function()? calibrationVersion,
    String? Function()? note,
    DateTime? updatedAt,
  }) {
    return Session(
      id: id,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      activeSeconds: activeSeconds ?? this.activeSeconds,
      date: date ?? this.date,
      source: source,
      countType: countType ?? this.countType,
      exactCount: exactCount != null ? exactCount() : this.exactCount,
      estimatedCount:
          estimatedCount != null ? estimatedCount() : this.estimatedCount,
      paceUsed: paceUsed != null ? paceUsed() : this.paceUsed,
      calibrationVersion: calibrationVersion != null
          ? calibrationVersion()
          : this.calibrationVersion,
      note: note != null ? note() : this.note,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'started_at': startedAt.toUtc().toIso8601String(),
        'ended_at': endedAt.toUtc().toIso8601String(),
        'active_seconds': activeSeconds,
        'local_date': date.toString(),
        'source': source.name,
        'count_type': countType.name,
        'exact_count': exactCount,
        'estimated_count': estimatedCount,
        'pace_used': paceUsed,
        'calibration_version': calibrationVersion,
        'note': note,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  /// Strict parser used by backup import. Throws [FormatException].
  factory Session.fromJson(Map<String, Object?> json) {
    T req<T>(String key) {
      final v = json[key];
      if (v is! T) throw FormatException('Seans maydoni noto\'g\'ri: $key');
      return v;
    }

    T? opt<T>(String key) {
      final v = json[key];
      if (v == null) return null;
      if (v is T) return v as T;
      throw FormatException('Seans maydoni noto\'g\'ri: $key');
    }

    DateTime date(String key) {
      final parsed = DateTime.tryParse(req<String>(key));
      if (parsed == null) throw FormatException('Seans sanasi noto\'g\'ri: $key');
      return parsed.toLocal();
    }

    final session = Session(
      id: req<String>('id'),
      startedAt: date('started_at'),
      endedAt: date('ended_at'),
      activeSeconds: req<int>('active_seconds'),
      date: DateKey.parse(req<String>('local_date')),
      source: SessionSource.fromName(req<String>('source')),
      countType: CountType.fromName(req<String>('count_type')),
      exactCount: opt<int>('exact_count'),
      estimatedCount: opt<int>('estimated_count'),
      paceUsed: opt<num>('pace_used')?.toDouble(),
      calibrationVersion: opt<int>('calibration_version'),
      note: opt<String>('note'),
      createdAt: date('created_at'),
      updatedAt: date('updated_at'),
    );
    try {
      session.validate();
    } on ArgumentError catch (e) {
      throw FormatException('Seans noto\'g\'ri (${session.id}): ${e.message}');
    }
    return session;
  }
}
