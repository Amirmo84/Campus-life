import 'package:intl/intl.dart';
import 'package:shamsi_date/shamsi_date.dart';

import 'dates.dart';

/// One calendar month laid out for a Saturday-first grid, in either the
/// Jalali (Persian) or Gregorian (English) calendar. Days are real
/// [DateTime]s, so the rest of the app never deals with calendar systems.
class MonthGrid {
  MonthGrid._({
    required this.isJalali,
    required this.year,
    required this.month,
    required this.days,
    required this.title,
  });

  /// The month containing [date].
  factory MonthGrid.of(DateTime date, {required bool jalali}) {
    if (jalali) {
      final j = Jalali.fromDateTime(date);
      return MonthGrid._build(true, j.year, j.month);
    }
    return MonthGrid._build(false, date.year, date.month);
  }

  factory MonthGrid._build(bool jalali, int year, int month) {
    if (jalali) {
      final first = Jalali(year, month, 1);
      final f = first.formatter;
      return MonthGrid._(
        isJalali: true,
        year: year,
        month: month,
        days: [
          for (var d = 1; d <= first.monthLength; d++)
            Jalali(year, month, d).toDateTime(),
        ],
        title: Dates.digits('${f.mN} ${f.yyyy}', true),
      );
    }
    final length = DateTime(year, month + 1, 0).day;
    return MonthGrid._(
      isJalali: false,
      year: year,
      month: month,
      days: [for (var d = 1; d <= length; d++) DateTime(year, month, d)],
      title: DateFormat('MMMM yyyy', 'en_US').format(DateTime(year, month)),
    );
  }

  final bool isJalali;

  /// Year and month in the grid's own calendar system.
  final int year, month;

  /// Every day of the month, in order.
  final List<DateTime> days;

  /// "آبان ۱۴۰۵" / "November 2026".
  final String title;

  /// Empty cells before day 1 (the week starts on Saturday).
  int get leadingBlanks => Dates.persianWeekday(days.first) - 1;

  /// The month [delta] months away (negative = earlier).
  MonthGrid shift(int delta) {
    final index = year * 12 + (month - 1) + delta;
    return MonthGrid._build(isJalali, index ~/ 12, index % 12 + 1);
  }

  /// Day-of-month number to show in a cell (the Jalali day for Persian).
  String dayLabel(DateTime day) => isJalali
      ? Dates.digits(Jalali.fromDateTime(day).day, true)
      : '${day.day}';

  /// The Saturday→Friday week that contains [date].
  static List<DateTime> weekOf(DateTime date) {
    final offset = Dates.persianWeekday(date) - 1;
    return [
      for (var i = 0; i < 7; i++)
        DateTime(date.year, date.month, date.day - offset + i),
    ];
  }

  /// Short weekday headers, Saturday first.
  static List<String> weekdayHeaders(bool fa) => fa
      ? const ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج']
      : const ['Sa', 'Su', 'Mo', 'Tu', 'We', 'Th', 'Fr'];
}
