import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/ui/widgets/date_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app's wheel time picker (replaces Material's two-ring 24-hour clock).
void main() {
  /// Opens the picker at [initial]; the result lands in [result].
  Future<void> open(
    WidgetTester tester,
    TimeOfDay initial,
    void Function(TimeOfDay?) result, {
    String lang = 'en',
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: Locale(lang),
        supportedLocales: const [Locale('fa'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async =>
                    result(await showAppTimePicker(context, initial)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('OK returns the time as shown', (tester) async {
    TimeOfDay? picked;
    await open(
      tester,
      const TimeOfDay(hour: 14, minute: 30),
      (t) => picked = t,
    );
    expect(find.text('14:30'), findsOneWidget); // the header
    expect(find.text('Hour'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(picked, const TimeOfDay(hour: 14, minute: 30));
  });

  testWidgets('tapping a number selects it', (tester) async {
    TimeOfDay? picked;
    await open(
      tester,
      const TimeOfDay(hour: 14, minute: 30),
      (t) => picked = t,
    );
    await tester.tap(find.text('16'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('32'));
    await tester.pumpAndSettle();
    expect(find.text('16:32'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(picked, const TimeOfDay(hour: 16, minute: 32));
  });

  testWidgets('the wheels loop: 23 → 00 and 00 → 59', (tester) async {
    TimeOfDay? picked;
    await open(tester, const TimeOfDay(hour: 23, minute: 0), (t) => picked = t);
    // Below 23 comes 00 (hour), above 00 comes 59 (minute).
    await tester.tap(find.text('00').first); // hour wheel is on the left
    await tester.pumpAndSettle();
    await tester.tap(find.text('59'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(picked, const TimeOfDay(hour: 0, minute: 59));
  });

  testWidgets('dragging a wheel changes the value', (tester) async {
    TimeOfDay? picked;
    await open(tester, const TimeOfDay(hour: 8, minute: 0), (t) => picked = t);
    // Drag the hour wheel up by two rows: 08 → 10.
    await tester.drag(find.text('08').first, const Offset(0, -88));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(picked, const TimeOfDay(hour: 10, minute: 0));
  });

  testWidgets('Cancel returns nothing; Persian uses Persian digits', (
    tester,
  ) async {
    TimeOfDay? picked = const TimeOfDay(hour: 1, minute: 1);
    await open(
      tester,
      const TimeOfDay(hour: 9, minute: 5),
      (t) => picked = t,
      lang: 'fa',
    );
    expect(find.text('۰۹:۰۵'), findsOneWidget);
    expect(find.text('ساعت'), findsOneWidget);
    await tester.tap(find.text('انصراف'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
    expect(tester.takeException(), isNull);
  });
}
