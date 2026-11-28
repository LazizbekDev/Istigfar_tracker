/// One timed calibration measurement ("O'lchov").
class CalibrationMeasurement {
  final String id;
  final DateTime measuredAt;
  final int durationSeconds;
  final int count;

  const CalibrationMeasurement({
    required this.id,
    required this.measuredAt,
    required this.durationSeconds,
    required this.count,
  });

  /// Istig'for per minute: count / (duration in minutes).
  double get pace => count / (durationSeconds / 60);

  bool get isValid =>
      durationSeconds > 0 && count > 0 && pace.isFinite && pace > 0;

  Map<String, Object?> toJson() => {
        'id': id,
        'measured_at': measuredAt.toUtc().toIso8601String(),
        'duration_seconds': durationSeconds,
        'count': count,
        'pace': pace,
      };

  factory CalibrationMeasurement.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final measuredAt = json['measured_at'];
    final duration = json['duration_seconds'];
    final count = json['count'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Kalibrlash maydoni noto\'g\'ri: id');
    }
    final parsedDate = measuredAt is String ? DateTime.tryParse(measuredAt) : null;
    if (parsedDate == null) {
      throw const FormatException('Kalibrlash maydoni noto\'g\'ri: measured_at');
    }
    if (duration is! int || duration <= 0) {
      throw const FormatException('Kalibrlash davomiyligi noto\'g\'ri');
    }
    if (count is! int || count <= 0) {
      throw const FormatException('Kalibrlash soni noto\'g\'ri');
    }
    return CalibrationMeasurement(
      id: id,
      measuredAt: parsedDate.toLocal(),
      durationSeconds: duration,
      count: count,
    );
  }
}
