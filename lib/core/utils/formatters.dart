import 'package:hijri/hijri_calendar.dart';

import 'date_key.dart';

/// Uzbek (Latin) formatting helpers. No locale data required.
abstract final class Fmt {
  static const _nbsp = ' ';

  static const weekdays = [
    'Dushanba',
    'Seshanba',
    'Chorshanba',
    'Payshanba',
    'Juma',
    'Shanba',
    'Yakshanba',
  ];

  static const weekdaysShort = ['Du', 'Se', 'Ch', 'Pa', 'Ju', 'Sh', 'Ya'];

  static const months = [
    'Yanvar',
    'Fevral',
    'Mart',
    'Aprel',
    'May',
    'Iyun',
    'Iyul',
    'Avgust',
    'Sentabr',
    'Oktabr',
    'Noyabr',
    'Dekabr',
  ];

  static const hijriMonths = [
    'Muharram',
    'Safar',
    'Rabiul avval',
    'Rabiul oxir',
    'Jumodul avval',
    'Jumodul oxir',
    'Rajab',
    'Sha\'bon',
    'Ramazon',
    'Shavvol',
    'Zulqa\'da',
    'Zulhijja',
  ];

  /// 12450 → "12 450"
  static String number(int value) {
    final negative = value < 0;
    final digits = value.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(_nbsp);
      buf.write(digits[i]);
    }
    return '${negative ? '-' : ''}$buf';
  }

  /// 10.43 → "10,4" (Uzbek decimal comma). Drops ",0".
  static String decimal(double value, [int digits = 1]) {
    final s = value.toStringAsFixed(digits);
    final trimmed = s.contains('.')
        ? s.replaceFirst(RegExp(r'\.?0+$'), '')
        : s;
    return trimmed.replaceAll('.', ',');
  }

  static String percent(double fraction) => '${decimal(fraction * 100)}%';

  /// Pace "44" or "43,5".
  static String pace(double pace) => decimal(pace);

  /// 1125 → "00:18:45"
  static String clock(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(s ~/ 3600)}:${two(s % 3600 ~/ 60)}:${two(s % 60)}';
  }

  /// 1455 → "24 daq 15 s", 3900 → "1 soat 5 daq".
  static String duration(int seconds) {
    if (seconds <= 0) return '0 daq';
    final h = seconds ~/ 3600;
    final m = seconds % 3600 ~/ 60;
    final s = seconds % 60;
    if (h > 0) return m > 0 ? '$h soat $m daq' : '$h soat';
    if (m > 0) return s > 0 ? '$m daq $s s' : '$m daq';
    return '$s s';
  }

  /// Total minutes, rounded: "12 daqiqa", or "2 soat 5 daqiqa".
  static String minutesLong(int seconds) {
    final totalMin = (seconds / 60).round();
    if (totalMin < 60) return '$totalMin daqiqa';
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return m == 0 ? '$h soat' : '$h soat $m daqiqa';
  }

  /// Remaining projection in hours: "10,4 soat" or "35 daqiqa".
  static String hours(double minutes) {
    if (minutes < 60) return '${minutes.ceil()} daqiqa';
    return '${decimal(minutes / 60)} soat';
  }

  static String date(DateKey d) => '${d.day}-${months[d.month - 1].toLowerCase()}, ${d.year}';

  static String dateShort(DateKey d) =>
      '${d.day}-${months[d.month - 1].toLowerCase()}';

  static String dateWithWeekday(DateKey d) =>
      '${weekdays[d.weekday - 1]}, ${dateShort(d)}';

  static String monthYear(int year, int month) => '${months[month - 1]} $year';

  static String time(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static String timeOfDay(int minutesOfDay) =>
      '${(minutesOfDay ~/ 60).toString().padLeft(2, '0')}:${(minutesOfDay % 60).toString().padLeft(2, '0')}';

  /// "Payshanba, 14 Sha'bon" (Hijri, Umm al-Qura). Falls back to Gregorian.
  static String hijriWithWeekday(DateKey d) {
    try {
      final h = HijriCalendar.fromDate(d.startOfDay);
      return '${weekdays[d.weekday - 1]}, ${h.hDay} ${hijriMonths[h.hMonth - 1]}';
    } catch (_) {
      return dateWithWeekday(d);
    }
  }
}
