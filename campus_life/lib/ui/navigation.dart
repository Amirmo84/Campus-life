import 'dart:async';

import 'package:flutter/material.dart';

import '../data/database.dart';
import '../domain/reminders.dart';
import 'screens/course_details/course_details_screen.dart';
import 'screens/events/event_form_sheet.dart';

/// Lets code outside the widget tree (notification taps) navigate.
final appNavigatorKey = GlobalKey<NavigatorState>();

/// False while the lock screen is up (kept by AppLockGate).
final appUnlocked = ValueNotifier<bool>(true);

/// Completes once the app is unlocked.
Future<void> whenUnlocked() async {
  while (!appUnlocked.value) {
    final unlocked = Completer<void>();
    void listener() {
      if (appUnlocked.value && !unlocked.isCompleted) unlocked.complete();
    }

    appUnlocked.addListener(listener);
    await unlocked.future;
    appUnlocked.removeListener(listener);
  }
}

/// Opens what a notification points to: a course tab or an event.
Future<void> openReminderTarget(String? payload, AppDatabase db) async {
  final target = ReminderTarget.decode(payload);
  if (target == null) return;
  // Open it after the PIN, not underneath the lock screen.
  await whenUnlocked();
  final navigator = appNavigatorKey.currentState;
  if (navigator == null) return;

  if (!target.isEvent) {
    await navigator.push(
      MaterialPageRoute(
        builder: (_) =>
            CourseDetailsScreen(courseId: target.id, initialTab: target.tab),
      ),
    );
    return;
  }
  final event = await (db.select(
    db.events,
  )..where((e) => e.id.equals(target.id))).getSingleOrNull();
  // The overlay's context sits below the Navigator, as a sheet needs.
  final context = navigator.overlay?.context;
  if (event == null || context == null || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => EventFormSheet(initial: event),
  );
}
