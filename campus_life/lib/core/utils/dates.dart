import 'package:intl/intl.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// Dates are *stored* as Gregorian epoch-ms and *displayed* in Jalali for
/// Persian, Gregorian for English (Product Overview §9.3).
abstract final class Dates {
  static const _faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

  static String digits(Object value, bool isFa) {
    final s = value.toString();
    if (!isFa) return s;
    return s.replaceAllMapped(
      RegExp(r'\d'),
      (m) => _faDigits[int.parse(m.group(0)!)],
    );
  }

  /// "دوشنبه ۱۹ آبان ۱۴۰۵" / "Monday, 9 Nov 2026"
  static String fullDate(DateTime d, bool isFa) {
    if (!isFa) return DateFormat('EEEE, d MMM yyyy', 'en_US').format(d);
    final f = Jalali.fromDateTime(d).formatter;
    return digits('${f.wN} ${f.d} ${f.mN} ${f.yyyy}', true);
  }

  /// "۲۵ آبان" / "16 Nov"
  static String dayMonth(DateTime d, bool isFa) {
    if (!isFa) return DateFormat('d MMM', 'en_US').format(d);
    final f = Jalali.fromDateTime(d).formatter;
    return digits('${f.d} ${f.mN}', true);
  }

  /// "۱ مهر ۱۴۰۵" / "1 Oct 2026"
  static String dayMonthYear(DateTime d, bool isFa) {
    if (!isFa) return DateFormat('d MMM yyyy', 'en_US').format(d);
    final f = Jalali.fromDateTime(d).formatter;
    return digits('${f.d} ${f.mN} ${f.yyyy}', true);
  }

  /// "۲۵ آبان ۲۳:۵۹"
  static String dayMonthTime(DateTime d, bool isFa) =>
      '${dayMonth(d, isFa)} ${time(d, isFa)}';

  static String time(DateTime d, bool isFa) =>
      digits(DateFormat('HH:mm', 'en_US').format(d), isFa);

  /// Persian week index used by `timetable_sessions.day_of_week`:
  /// 1 = Saturday … 7 = Friday.
  static int persianWeekday(DateTime d) => ((d.weekday + 1) % 7) + 1;

  /// The seven Persian day numbers in display order, starting from
  /// [firstDay] (1 = Saturday, 2 = Sunday, 3 = Monday…).
  static List<int> weekOrder(int firstDay) => [
    for (var i = 0; i < 7; i++) (firstDay - 1 + i) % 7 + 1,
  ];

  /// Position of [d] in a week that starts on [firstDay] (0..6).
  static int weekPosition(DateTime d, int firstDay) =>
      (persianWeekday(d) - firstDay + 7) % 7;

  static const _faWeekdays = [
    'شنبه',
    'یکشنبه',
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنجشنبه',
    'جمعه',
  ];
  static const _enWeekdays = ['Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri'];

  static const _faWeekdaysShort = [
    'شنبه',
    '۱شنبه',
    '۲شنبه',
    '۳شنبه',
    '۴شنبه',
    '۵شنبه',
    'جمعه',
  ];

  /// Compact day label for chips: "۲شنبه" / "Mon".
  static String weekdayShort(int persianDay, bool isFa) =>
      (isFa ? _faWeekdaysShort : _enWeekdays)[persianDay - 1];

  static String weekdayName(int persianDay, bool isFa) =>
      (isFa ? _faWeekdays : _enWeekdays)[persianDay - 1];

  /// Whole days between today and [d] (calendar days, not 24h blocks).
  static int daysUntil(DateTime d, DateTime now) {
    final a = DateTime(now.year, now.month, now.day);
    final b = DateTime(d.year, d.month, d.day);
    return b.difference(a).inDays;
  }
}
