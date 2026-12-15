import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../core/l10n/strings.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/motion.dart';
import 'screens/calendar/calendar_screen.dart';
import 'screens/courses_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/timetable/timetable_screen.dart';
import 'widgets/apple.dart';

/// 5-destination navigation (design: 03_Navigation_Architecture), in a
/// floating glass tab bar that pages scroll beneath.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _select(int i) {
    if (i != _index) setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      extendBody: true,
      // Pages run under the floating bar. Their own Scaffolds place
      // buttons by the view padding, so report the bar there too, and
      // each page's floating button sits just above it.
      body: Builder(
        builder: (context) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              viewPadding: mq.viewPadding.copyWith(bottom: mq.padding.bottom),
            ),
            child: IndexedStack(
              index: _index,
              children: [
                DashboardScreen(onOpenTab: _select),
                const TimetableScreen(),
                const CoursesScreen(),
                const CalendarScreen(),
                const ProfileScreen(),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: GlassTabBar(
        selected: _index,
        onSelect: _select,
        items: [
          (CupertinoIcons.house, CupertinoIcons.house_fill, s.navHome),
          (
            CupertinoIcons.square_grid_2x2,
            CupertinoIcons.square_grid_2x2_fill,
            s.navTimetable,
          ),
          (CupertinoIcons.book, CupertinoIcons.book_fill, s.navCourses),
          (
            CupertinoIcons.calendar,
            CupertinoIcons.calendar_today,
            s.navCalendar,
          ),
          (
            CupertinoIcons.person_crop_circle,
            CupertinoIcons.person_crop_circle_fill,
            s.navProfile,
          ),
        ],
      ),
    );
  }
}

/// A floating capsule of tabs over a blurred backdrop. A lens marks the
/// current tab: tap a tab and the lens springs there; or grab the lens and
/// slide it, and it follows the finger, gives at the ends, and on release
/// lands on the tab the flick was heading for.
class GlassTabBar extends StatefulWidget {
  const GlassTabBar({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.items,
  });

  final int selected;
  final ValueChanged<int> onSelect;

  /// Icon, selected icon, label.
  final List<(IconData, IconData, String)> items;

  static const height = 64.0;

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar>
    with SingleTickerProviderStateMixin {
  /// The lens position in tabs (0 = first tab), fractional while moving.
  late final _lens = AnimationController.unbounded(
    vsync: this,
    value: widget.selected.toDouble(),
  );

  bool _dragging = false;
  double _rawDrag = 0;
  int _lastDetent = 0;

  int get _last => widget.items.length - 1;

  @override
  void didUpdateWidget(GlassTabBar old) {
    super.didUpdateWidget(old);
    if (!_dragging && widget.selected != old.selected) {
      _springTo(widget.selected, Springs.move);
    }
  }

  void _springTo(int index, SpringDescription spring) {
    if (Motion.reduced(context)) {
      _lens.value = index.toDouble();
      return;
    }
    _lens.animateWith(
      SpringSimulation(spring, _lens.value, index.toDouble(), _lens.velocity),
    );
  }

  /// +1 when tab indices run with the finger moving right (LTR).
  double get _dir => Directionality.of(context) == TextDirection.rtl ? -1 : 1;

  void _dragStart(DragStartDetails d, double tabWidth) {
    _lens.stop();
    _dragging = true;
    _rawDrag = _lens.value;
    _lastDetent = _lens.value.round();
  }

  void _dragUpdate(DragUpdateDetails d, double tabWidth) {
    _rawDrag += _dir * d.delta.dx / tabWidth;
    _lens.value = rubberBandClamp(_rawDrag, 0, _last.toDouble(), 1.2);
    final detent = _lens.value.round().clamp(0, _last);
    if (detent != _lastDetent) {
      _lastDetent = detent;
      HapticFeedback.selectionClick();
    }
  }

  void _dragEnd(DragEndDetails d, double tabWidth) {
    _dragging = false;
    // Velocity in tabs per second; project where a flick would coast to,
    // land on the nearest tab, and hand the finger's speed to the spring.
    final v = _dir * d.velocity.pixelsPerSecond.dx / tabWidth;
    final projected = _lens.value + projectMomentum(v, decelerationRate: 0.99);
    final target = projected.round().clamp(0, _last);
    _lens.animateWith(
      SpringSimulation(Springs.momentum, _lens.value, target.toDouble(), v),
    );
    if (target != widget.selected) widget.onSelect(target);
  }

  @override
  void dispose() {
    _lens.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = context.appColors;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.s16,
        Space.s8,
        Space.s16,
        bottom > 0 ? bottom - 6 : Space.s12,
      ),
      child: SizedBox(
        height: GlassTabBar.height,
        child: GlassMaterial(
          shape: const StadiumBorder(),
          shadow: true,
          child: LayoutBuilder(
            builder: (context, box) {
              const inset = 4.0;
              final tabWidth = (box.maxWidth - inset * 2) / widget.items.length;
              return GestureDetector(
                onHorizontalDragStart: (d) => _dragStart(d, tabWidth),
                onHorizontalDragUpdate: (d) => _dragUpdate(d, tabWidth),
                onHorizontalDragEnd: (d) => _dragEnd(d, tabWidth),
                child: AnimatedBuilder(
                  animation: _lens,
                  builder: (context, _) {
                    final pos = _lens.value;
                    // A fast lens stretches a little along its path.
                    final speed = _lens.isAnimating || _dragging
                        ? _lens.velocity.abs()
                        : 0.0;
                    final stretch = 1 + (speed * 0.025).clamp(0.0, 0.18);
                    return Stack(
                      children: [
                        PositionedDirectional(
                          start: inset + pos * tabWidth,
                          top: inset,
                          bottom: inset,
                          width: tabWidth,
                          child: Transform.scale(
                            scaleX: stretch,
                            scaleY: 1 / stretch.clamp(1, 1.08),
                            child: DecoratedBox(
                              decoration: ShapeDecoration(
                                shape: const StadiumBorder(),
                                color: dark
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : Colors.black.withValues(alpha: 0.06),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(inset),
                          child: Row(
                            children: [
                              for (final (i, item) in widget.items.indexed)
                                Expanded(
                                  child: _TabItem(
                                    icon: item.$1,
                                    selectedIcon: item.$2,
                                    label: item.$3,
                                    // 1 under the lens, fading to 0 a tab away.
                                    focus: (1 - (pos - i).abs()).clamp(0, 1),
                                    selected: i == widget.selected,
                                    active: scheme.primary,
                                    idle: dark
                                        ? Colors.white.withValues(alpha: 0.85)
                                        : c.label2,
                                    onTap: () {
                                      if (i != widget.selected) {
                                        widget.onSelect(i);
                                      } else {
                                        _springTo(i, Springs.move);
                                      }
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.focus,
    required this.selected,
    required this.active,
    required this.idle,
    required this.onTap,
  });
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final double focus;
  final bool selected;
  final Color active;
  final Color idle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(idle, active, focus)!;
    final text = Theme.of(context).textTheme.labelSmall!;
    return Semantics(
      selected: selected,
      button: true,
      child: Pressable(
        onTap: onTap,
        scale: 0.88,
        semanticsButton: false,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(focus > 0.5 ? selectedIcon : icon, size: 24, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: text.copyWith(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tab indices, for cross-tab navigation from the dashboard.
abstract final class Tabs {
  static const home = 0, timetable = 1, courses = 2, calendar = 3, profile = 4;
}
