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
    await tester.tap(find.text('45'));
    await tester.pumpAndSettle();
    expect(find.text('16:45'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(picked, const TimeOfDay(hour: 16, minute: 45));
  });

  testWidgets('minutes come in quarter hours', (tester) async {
    // At :15 all four quarter hours fit in the five visible rows.
    await open(tester, const TimeOfDay(hour: 9, minute: 15), (_) {});
    for (final m in ['00', '15', '30', '45']) {
      expect(find.text(m), findsWidgets);
    }
    expect(find.text('05'), findsNothing);
    expect(find.text('59'), findsNothing);
  });

  testWidgets('an off-step time is kept: a 23:59 deadline', (tester) async {
    TimeOfDay? picked;
    await open(
      tester,
      const TimeOfDay(hour: 23, minute: 59),
      (t) => picked = t,
    );
    expect(find.text('23:59'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(picked, const TimeOfDay(hour: 23, minute: 59));
  });

  testWidgets('the hour wheel loops: 23 → 00', (tester) async {
    TimeOfDay? picked;
    await open(
      tester,
      const TimeOfDay(hour: 23, minute: 30),
      (t) => picked = t,
    );
    // Below 23 comes 00 (the minute wheel shows 00 too; hours come first).
    await tester.tap(find.text('00').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(picked, const TimeOfDay(hour: 0, minute: 30));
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
      const TimeOfDay(hour: 9, minute: 15),
      (t) => picked = t,
      lang: 'fa',
    );
    expect(find.text('۰۹:۱۵'), findsOneWidget);
    expect(find.text('ساعت'), findsOneWidget);
    await tester.tap(find.text('انصراف'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
    expect(tester.takeException(), isNull);
  });
}
