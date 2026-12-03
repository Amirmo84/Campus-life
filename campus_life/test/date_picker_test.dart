import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/ui/screens/semesters/semester_form_sheet.dart';
import 'package:campus_life/ui/widgets/date_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A page with one button that opens the picker and remembers the result.
class Harness extends StatefulWidget {
  const Harness({super.key, required this.initial, this.first, this.last});
  final DateTime initial;
  final DateTime? first;
  final DateTime? last;

  @override
  State<Harness> createState() => HarnessState();
}

class HarnessState extends State<Harness> {
  DateTime? result;
  bool closed = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ElevatedButton(
        onPressed: () async {
          final r = await showAppDatePicker(
            context: context,
            initial: widget.initial,
            first: widget.first,
            last: widget.last,
          );
          setState(() {
            result = r;
            closed = true;
          });
        },
        child: const Text('open'),
      ),
    ),
  );
}

Future<HarnessState> pump(
  WidgetTester tester,
  String lang,
  DateTime initial, {
  DateTime? first,
  DateTime? last,
  (Size, double) phone = (const Size(1080, 2400), 2.625),
}) async {
  tester.view.physicalSize = phone.$1;
  tester.view.devicePixelRatio = phone.$2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      locale: Locale(lang),
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Harness(initial: initial, first: first, last: last),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return tester.state<HarnessState>(find.byType(Harness));
}

void main() {
  testWidgets('Persian: a Jalali month; picking 25 Aban returns 16 Nov', (
    tester,
  ) async {
    final h = await pump(tester, 'fa', DateTime(2026, 11, 10, 14, 30));
    expect(find.text('آبان ۱۴۰۵'), findsOneWidget);
    expect(find.textContaining('۱۹ آبان ۱۴۰۵'), findsOneWidget); // header
    expect(find.text('ش'), findsOneWidget); // Saturday-first headers

    await tester.tap(find.text('۲۵'));
    await tester.pumpAndSettle();
    expect(find.textContaining('۲۵ آبان ۱۴۰۵'), findsOneWidget);
    await tester.tap(find.text('تأیید'));
    await tester.pumpAndSettle();
    expect(h.result, DateTime(2026, 11, 16));
  });

  testWidgets('Persian: next month is Azar', (tester) async {
    await pump(tester, 'fa', DateTime(2026, 11, 10));
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(find.text('آذر ۱۴۰۵'), findsOneWidget);
  });

  testWidgets('English: Gregorian month; cancel returns null', (tester) async {
    final h = await pump(tester, 'en', DateTime(2026, 11, 10));
    expect(find.text('November 2026'), findsOneWidget);
    await tester.tap(find.text('16'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(h.result, DateTime(2026, 11, 16));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(h.result, isNull);
    expect(h.closed, isTrue);
  });

  testWidgets('days outside the allowed range cannot be picked', (
    tester,
  ) async {
    final h = await pump(
      tester,
      'en',
      DateTime(2026, 11, 10),
      first: DateTime(2026, 11, 5),
      last: DateTime(2026, 11, 20),
    );
    await tester.tap(find.text('3')); // before `first`: ignored
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(h.result, DateTime(2026, 11, 10));
    // No way to page to an all-disabled month.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final prev = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_left_rounded),
    );
    expect(prev.onPressed, isNull);
  });

  for (final lang in ['fa', 'en']) {
    testWidgets('fits a 360dp phone ($lang)', (tester) async {
      await pump(
        tester,
        lang,
        DateTime(2026, 11, 10),
        phone: (const Size(1080, 2280), 3.0),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('semester form uses it: picking a start date updates the field', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('fa'),
          supportedLocales: const [Locale('fa'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: SemesterFormSheet(
              initial: Semester(
                id: 1,
                title: 'Fall',
                startDate: DateTime(2026, 9, 23), // 1 Mehr 1405
                endDate: DateTime(2027, 1, 20),
                isArchived: false,
                totalCredits: 0,
                createdAt: DateTime(2026, 9, 1),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('۱ مهر ۱۴۰۵'), findsOneWidget);

    await tester.tap(find.text('۱ مهر ۱۴۰۵'));
    await tester.pumpAndSettle();
    expect(find.text('مهر ۱۴۰۵'), findsOneWidget); // the picker's month
    await tester.tap(find.text('۱۵'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأیید'));
    await tester.pumpAndSettle();
    expect(find.text('۱۵ مهر ۱۴۰۵'), findsOneWidget);
  });
}
