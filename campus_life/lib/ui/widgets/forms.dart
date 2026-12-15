import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import 'apple.dart';
import 'date_picker.dart';

/// Opens the app's date picker (Jalali for Persian) and then a 24-hour
/// time picker.
Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final date = await showAppDatePicker(context: context, initial: initial);
  if (date == null || !context.mounted) return null;
  final time = await showAppTimePicker(
    context,
    TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

/// A tappable field that shows a date + time and opens [pickDateTime].
class DateTimeField extends StatelessWidget {
  const DateTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final fa = S.of(context).isFa;
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.md),
      onTap: () async {
        final picked = await pickDateTime(context, value);
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(CupertinoIcons.calendar),
        ),
        child: Text(Dates.dayMonthTime(value, fa)),
      ),
    );
  }
}

Future<bool> confirmDelete(BuildContext context, String name) async {
  final s = S.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AppAlert(
      title: s.delete,
      message: s.deleteConfirm(name),
      cancelLabel: s.cancel,
      confirmLabel: s.delete,
      destructive: true,
    ),
  );
  return ok ?? false;
}

/// An iOS-style alert: centered title and message, then two capsule
/// buttons side by side. Pops `false` for cancel and `true` to confirm.
class AppAlert extends StatelessWidget {
  const AppAlert({
    super.key,
    required this.title,
    this.message,
    this.content,
    required this.cancelLabel,
    required this.confirmLabel,
    this.destructive = false,
  });
  final String title;
  final String? message;
  final Widget? content;
  final String cancelLabel;
  final String confirmLabel;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = context.appColors;
    const capsule = StadiumBorder();
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 44),
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
      contentPadding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
      actionsPadding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      title: Text(title, textAlign: TextAlign.center),
      content:
          content ??
          (message == null
              ? null
              : Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.label2),
                )),
      actions: [
        Row(
          children: [
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: c.fill,
                  foregroundColor: scheme.onSurface,
                  shape: capsule,
                  minimumSize: const Size(0, 46),
                ),
                onPressed: () => Navigator.pop(context, false),
                child: Text(cancelLabel),
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: destructive ? scheme.error : scheme.primary,
                  foregroundColor: Colors.white,
                  shape: capsule,
                  minimumSize: const Size(0, 46),
                ),
                onPressed: () => Navigator.pop(context, true),
                child: Text(confirmLabel),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Standard sheet layout: title, the fields as raised cells on the grouped
/// background, then the primary button. Keeps itself above the keyboard.
class FormSheet extends StatelessWidget {
  const FormSheet({
    super.key,
    required this.title,
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    this.formKey,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final String submitLabel;
  final VoidCallback onSubmit;
  final GlobalKey<FormState>? formKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.s16,
        0,
        Space.s16,
        MediaQuery.viewInsetsOf(context).bottom + Space.s16,
      ),
      child: Form(
        key: formKey,
        // The fields scroll; the button stays pinned beneath them, in reach
        // whatever the form's length or the keyboard.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: Space.s4,
                      ),
                      child: Text(title, style: theme.textTheme.headlineSmall),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: Space.s4,
                        ),
                        child: Text(
                          subtitle!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: context.appColors.label2,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: Space.s20),
                    for (final c in children) ...[
                      c,
                      const SizedBox(height: Space.s12),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.s8),
            FilledButton(onPressed: onSubmit, child: Text(submitLabel)),
          ],
        ),
      ),
    );
  }
}

Future<T?> showFormSheet<T>(BuildContext context, Widget sheet) =>
    showAppSheet<T>(context, (_) => sheet);

String? requiredValidator(BuildContext context, String? v) =>
    (v == null || v.trim().isEmpty) ? S.of(context).required : null;

String? nullIfBlank(String text) => text.trim().isEmpty ? null : text.trim();
