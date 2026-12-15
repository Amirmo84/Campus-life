import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/month_grid.dart';
import '../../providers.dart';

/// The app's date picker: a Jalali month for Persian, Gregorian for English
/// (weeks start on the user's chosen day), built on the same [MonthGrid] as the Calendar
/// tab. Replaces Material's Gregorian-only `showDatePicker`.
///
/// Returns the chosen day (time part zeroed), or null if cancelled.
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime initial,
  DateTime? first,
  DateTime? last,
}) {
  // The app's week-start setting (Saturday outside the app, e.g. in tests).
  final inApp =
      context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
      null;
  final firstDay = inApp
      ? ProviderScope.containerOf(
          context,
          listen: false,
        ).read(weekStartProvider).firstDay
      : 1;
  return showDialog<DateTime>(
    context: context,
    builder: (_) => AppDatePickerDialog(
      initial: initial,
      first: first ?? DateTime(2015),
      last: last ?? DateTime(2040, 12, 31),
      firstDay: firstDay,
    ),
  );
}

class AppDatePickerDialog extends StatefulWidget {
  const AppDatePickerDialog({
    super.key,
    required this.initial,
    required this.first,
    required this.last,
    this.firstDay = 1,
  });

  final DateTime initial;
  final DateTime first;
  final DateTime last;

  /// First day of the week (Persian day number: 1 = Saturday).
  final int firstDay;

  @override
  State<AppDatePickerDialog> createState() => _AppDatePickerDialogState();
}

class _AppDatePickerDialogState extends State<AppDatePickerDialog> {
  late DateTime _selected = _day(_clamp(widget.initial));

  /// Any day inside the month being shown.
  late DateTime _focused = _selected;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime _clamp(DateTime d) => d.isBefore(widget.first)
      ? widget.first
      : d.isAfter(widget.last)
      ? widget.last
      : d;

  bool _allowed(DateTime d) =>
      !d.isBefore(_day(widget.first)) && !d.isAfter(_day(widget.last));

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final grid = MonthGrid.of(_focused, jalali: fa);
    final prev = grid.shift(-1), next = grid.shift(1);
    final canPrev = _allowed(prev.days.last) || _allowed(prev.days.first);
    final canNext = _allowed(next.days.first) || _allowed(next.days.last);
    final today = _day(DateTime.now());

    final cells = <DateTime?>[
      for (var i = 0; i < grid.leadingBlanks(widget.firstDay); i++) null,
      ...grid.days,
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    Widget cell(DateTime? day) {
      if (day == null) return const SizedBox(height: 40);
      final selected = day == _selected;
      final isToday = day == today;
      final enabled = _allowed(day);
      return Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: selected ? scheme.primary : Colors.transparent,
          shape: CircleBorder(
            side: isToday && !selected
                ? BorderSide(color: scheme.primary, width: 1.5)
                : BorderSide.none,
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? () => setState(() => _selected = day) : null,
            child: SizedBox(
              height: 36,
              child: Center(
                child: Text(
                  grid.dayLabel(day),
                  style: TextStyle(
                    fontWeight: selected || isToday
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: selected
                        ? scheme.onPrimary
                        : enabled
                        ? scheme.onSurface
                        : scheme.outline,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: the chosen date in full.
            Container(
              color: scheme.primaryContainer,
              padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 8, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.pickDate,
                          style: TextStyle(
                            color: scheme.onPrimaryContainer,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: Space.s4),
                        Text(
                          Dates.fullDate(_selected, fa),
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: s.today,
                    color: scheme.onPrimaryContainer,
                    icon: const Icon(CupertinoIcons.calendar_today),
                    onPressed: _allowed(today)
                        ? () => setState(() {
                            _selected = today;
                            _focused = today;
                          })
                        : null,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                children: [
                  Row(
                    children: [
                      // chevron_left/right mirror automatically in RTL.
                      IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .previousMonthTooltip,
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: canPrev
                            ? () => setState(() => _focused = prev.days.first)
                            : null,
                      ),
                      Expanded(
                        child: Text(
                          grid.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .nextMonthTooltip,
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: canNext
                            ? () => setState(() => _focused = next.days.first)
                            : null,
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      for (final h in MonthGrid.weekdayHeaders(
                        fa,
                        widget.firstDay,
                      ))
                        Expanded(
                          child: Center(
                            child: Text(
                              h,
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Space.s4),
                  for (var r = 0; r < cells.length; r += 7)
                    Row(
                      children: [
                        for (final d in cells.sublist(r, r + 7))
                          Expanded(child: cell(d)),
                      ],
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(s.cancel),
                  ),
                  const SizedBox(width: Space.s8),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, _selected),
                    child: Text(s.ok),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The app's 24-hour time picker: hour and minute wheels in the same style
/// as [AppDatePickerDialog]. Replaces Material's clock, whose two-ring
/// 24-hour dial is cramped and easy to mis-tap. Returns null if cancelled.
Future<TimeOfDay?> showAppTimePicker(BuildContext context, TimeOfDay initial) =>
    showDialog<TimeOfDay>(
      context: context,
      builder: (_) => AppTimePickerDialog(initial: initial),
    );

/// Minutes offered by the time picker: classes, exams and events start on
/// the quarter hour.
const timePickerMinuteStep = 15;

class AppTimePickerDialog extends StatefulWidget {
  const AppTimePickerDialog({
    super.key,
    required this.initial,
    this.minuteStep = timePickerMinuteStep,
  });
  final TimeOfDay initial;
  final int minuteStep;

  @override
  State<AppTimePickerDialog> createState() => _AppTimePickerDialogState();
}

class _AppTimePickerDialogState extends State<AppTimePickerDialog> {
  late int _hour = widget.initial.hour;
  late int _minute = widget.initial.minute;

  /// Every [AppTimePickerDialog.minuteStep] minutes, plus the starting
  /// minute when it's off the step (a 23:59 deadline stays 23:59).
  late final List<int> _minutes = {
    for (var m = 0; m < 60; m += widget.minuteStep) m,
    widget.initial.minute,
  }.toList()..sort();

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: the chosen time.
            Container(
              color: scheme.primaryContainer,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.pickTime,
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    Dates.digits('${_two(_hour)}:${_two(_minute)}', fa),
                    // Times read hour-first, left to right, in both languages.
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    Expanded(
                      child: _Wheel(
                        label: s.hourLabel,
                        values: List.generate(24, (h) => h),
                        value: _hour,
                        format: (n) => Dates.digits(_two(n), fa),
                        onChanged: (h) => setState(() => _hour = h),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Text(
                        ':',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _Wheel(
                        label: s.minuteLabel,
                        values: _minutes,
                        value: _minute,
                        format: (n) => Dates.digits(_two(n), fa),
                        onChanged: (m) => setState(() => _minute = m),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(s.cancel),
                  ),
                  const SizedBox(width: Space.s8),
                  FilledButton(
                    onPressed: () => Navigator.pop(
                      context,
                      TimeOfDay(hour: _hour, minute: _minute),
                    ),
                    child: Text(s.ok),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A wheel of [values] with the selected row highlighted; long ones loop
/// (23 → 00). Tapping a visible number scrolls to it.
class _Wheel extends StatefulWidget {
  const _Wheel({
    required this.label,
    required this.values,
    required this.value,
    required this.format,
    required this.onChanged,
  });
  final String label;
  final List<int> values;
  final int value;
  final String Function(int) format;
  final ValueChanged<int> onChanged;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  static const _itemExtent = 44.0;
  late final _controller = FixedExtentScrollController(
    initialItem: widget.values.indexOf(widget.value),
  );

  /// A short wheel (four quarter hours) would show a number twice if it
  /// looped, so only long ones do.
  bool get _loops => widget.values.length > 7;

  int _valueAt(int i) =>
      widget.values[i % widget.values.length]; // Dart's % is never negative

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: widget.label,
      value: widget.format(widget.value),
      child: Column(
        children: [
          Text(
            widget.label,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: Space.s4),
          SizedBox(
            height: _itemExtent * 5,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // The selection band behind the middle row.
                Container(
                  height: _itemExtent,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(Radii.md),
                  ),
                ),
                // Fade the top and bottom rows out instead of cutting them.
                ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black,
                      Colors.black,
                      Colors.transparent,
                    ],
                    stops: [0, 0.25, 0.75, 1],
                  ).createShader(rect),
                  child: ListWheelScrollView.useDelegate(
                    controller: _controller,
                    itemExtent: _itemExtent,
                    physics: const FixedExtentScrollPhysics(),
                    perspective: 0.003,
                    diameterRatio: 1.6,
                    overAndUnderCenterOpacity: 0.45,
                    onSelectedItemChanged: (i) {
                      HapticFeedback.selectionClick();
                      widget.onChanged(_valueAt(i));
                    },
                    // Without a childCount the wheel loops (23 → 00).
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: _loops ? null : widget.values.length,
                      builder: (context, i) {
                        final n = _valueAt(i);
                        final selected = n == widget.value;
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _controller.animateToItem(
                            i,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOutCubic,
                          ),
                          child: Center(
                            child: Text(
                              widget.format(n),
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
