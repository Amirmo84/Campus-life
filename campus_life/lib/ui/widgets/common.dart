import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/assignment_status.dart';
import 'apple.dart';

Color colorFromHex(String hex) {
  final h = hex.replaceFirst('#', '');
  return Color(int.parse(h.length == 6 ? 'FF$h' : h, radix: 16));
}

/// Course accent palette offered when creating a course.
/// Saved as hex, so existing courses keep theirs.
const courseColors = [
  '#2563EB',
  '#0D9488',
  '#7C3AED',
  '#DB2777',
  '#D97706',
  '#16A34A',
  '#DC2626',
  '#0891B2',
];

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final AssignmentStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final (fg, bg) = switch (status) {
      AssignmentStatus.notStarted => (c.notStartedFg, c.notStartedBg),
      AssignmentStatus.inProgress => (c.inProgressFg, c.inProgressBg),
      AssignmentStatus.extended => (c.extendedFg, c.extendedBg),
      AssignmentStatus.overdue => (c.overdueFg, c.overdueBg),
      AssignmentStatus.completed => (c.completedFg, c.completedBg),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: ShapeDecoration(color: bg, shape: const StadiumBorder()),
      child: Text(
        S.of(context).status(status),
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: fg, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        top: Space.s24,
        bottom: Space.s8,
        start: Space.s4,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.s4,
                  vertical: Space.s4,
                ),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

/// A raised card marked with a course's color: a rounded capsule at the
/// leading edge, as calendar events are. Shrinks under the finger.
class AccentCard extends StatelessWidget {
  const AccentCard({
    super.key,
    required this.accent,
    required this.child,
    this.onTap,
  });
  final Color accent;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Material(
      color: context.appColors.cell,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          Space.s12,
          Space.s12,
          Space.s16,
          Space.s12,
        ),
        // Painted beside the content rather than laid out as a column:
        // IntrinsicHeight mis-measured expanding content such as a
        // project's phase list and overflowed.
        child: CustomPaint(
          painter: _CapsulePainter(accent, Directionality.of(context)),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: Space.s16),
            child: child,
          ),
        ),
      ),
    );
    if (onTap == null) return card;
    return Pressable(onTap: onTap, scale: 0.98, child: card);
  }
}

class EmptyHint extends StatelessWidget {
  const EmptyHint(this.text, {super.key, this.icon = CupertinoIcons.tray});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: c.cell,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s16,
        ),
        child: Row(
          children: [
            Icon(icon, color: c.label3, size: 22),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: c.label2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A 4-pt rounded bar down the leading edge.
class _CapsulePainter extends CustomPainter {
  _CapsulePainter(this.color, this.direction);
  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 4.0;
    final x = direction == TextDirection.rtl ? size.width - w : 0.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 0, w, size.height),
        const Radius.circular(w / 2),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_CapsulePainter old) =>
      old.color != color || old.direction != direction;
}
