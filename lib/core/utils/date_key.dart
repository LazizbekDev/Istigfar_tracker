/// A calendar day in the device's local timezone, independent of time-of-day.
///
/// Sessions store the [DateKey] they belong to at creation time, so a later
/// timezone change never moves a past session to a different calendar day.
class DateKey implements Comparable<DateKey> {
  final int year;
  final int month;
  final int day;

  const DateKey._(this.year, this.month, this.day);

  /// Normalises overflowing values (e.g. day 32) the same way [DateTime] does.
  factory DateKey(int year, int month, int day) {
    final d = DateTime(year, month, day);
    return DateKey._(d.year, d.month, d.day);
  }

  factory DateKey.fromDateTime(DateTime dt) {
    final local = dt.toLocal();
    return DateKey._(local.year, local.month, local.day);
  }

  factory DateKey.today([DateTime? now]) =>
      DateKey.fromDateTime(now ?? DateTime.now());

  /// Parses `YYYY-MM-DD`. Throws [FormatException] on invalid input.
  factory DateKey.parse(String value) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (match == null) throw FormatException('Noto\'g\'ri sana: $value');
    final y = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    final d = int.parse(match.group(3)!);
    final key = DateKey(y, m, d);
    if (key.year != y || key.month != m || key.day != d) {
      throw FormatException('Noto\'g\'ri sana: $value');
    }
    return key;
  }

  /// Local midnight at the start of this day.
  DateTime get startOfDay => DateTime(year, month, day);

  DateKey addDays(int days) => DateKey(year, month, day + days);

  DateKey get previous => addDays(-1);
  DateKey get next => addDays(1);

  /// ISO weekday: 1 = Monday … 7 = Sunday.
  int get weekday => startOfDay.weekday;

  DateKey get startOfWeek => addDays(-(weekday - 1));

  bool isAfter(DateKey other) => compareTo(other) > 0;
  bool isBefore(DateKey other) => compareTo(other) < 0;

  /// Whole calendar days from this to [other] (positive if [other] is later).
  /// Uses UTC dates so daylight-saving shifts never distort the result.
  int daysUntil(DateKey other) => DateTime.utc(other.year, other.month, other.day)
      .difference(DateTime.utc(year, month, day))
      .inDays;

  static int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  @override
  int compareTo(DateKey other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      other is DateKey &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}
