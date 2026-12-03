import 'package:flutter/material.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/assignment_status.dart';

Color colorFromHex(String hex) {
  final h = hex.replaceFirst('#', '');
  return Color(int.parse(h.length == 6 ? 'FF$h' : h, radix: 16));
}

/// Course accent palette offered when creating a course.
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Text(
        S.of(context).status(status),
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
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
      padding: const EdgeInsets.only(top: Space.s24, bottom: Space.s8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

/// Small rounded card with a colored side stripe (course accent).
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
    // The stripe is a start-edge border (it flips in RTL), not a measured
    // column: IntrinsicHeight mis-measured expanding content such as a
    // project's phase list and overflowed.
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: accent, width: 4),
            ),
          ),
          // Container adds the border's width to this padding itself.
          padding: const EdgeInsets.all(Space.s16),
          child: child,
        ),
      ),
    );
  }
}

class EmptyHint extends StatelessWidget {
  const EmptyHint(this.text, {super.key, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.s20),
        child: Row(
          children: [
            Icon(icon, color: muted),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Text(text, style: TextStyle(color: muted)),
            ),
          ],
        ),
      ),
    );
  }
}
