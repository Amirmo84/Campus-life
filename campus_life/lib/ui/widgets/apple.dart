import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/motion.dart';

/// iOS scrolling: rubber-band at the edges instead of a hard stop or glow.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

/// Shrinks a touch under the finger as soon as it lands, and springs back
/// on release. The spring starts from wherever the scale is, at the speed it
/// has, so quick taps and press-drag-away-and-back never jump.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.97,
    this.semanticsButton = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// The scale held while pressed.
  final double scale;
  final bool semanticsButton;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  // 0 = at rest, 1 = fully pressed.
  late final _press = AnimationController.unbounded(vsync: this);

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _springTo(double target, SpringDescription spring) {
    if (Motion.reduced(context)) {
      _press.value = 0;
      return;
    }
    _press.animateWith(
      SpringSimulation(spring, _press.value, target, _press.velocity),
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: widget.semanticsButton && _enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _springTo(1, Springs.press) : null,
        onTapUp: _enabled ? (_) => _springTo(0, Springs.release) : null,
        onTapCancel: _enabled ? () => _springTo(0, Springs.release) : null,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedBuilder(
          animation: _press,
          builder: (context, child) => Transform.scale(
            scale: 1 - (1 - widget.scale) * _press.value,
            child: child,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// A translucent material: what scrolls behind it is blurred and its colors
/// saturated, then tinted. Solid when the system asks for more contrast.
class GlassMaterial extends StatelessWidget {
  const GlassMaterial({
    super.key,
    required this.child,
    this.shape = const RoundedRectangleBorder(),
    this.blur = 24,
    this.tint,
    this.border = true,
    this.shadow = false,
  });

  final Widget child;
  final ShapeBorder shape;
  final double blur;
  final Color? tint;
  final bool border;
  final bool shadow;

  static final _saturate = ColorFilter.matrix(_saturation(1.7));

  static List<double> _saturation(double s) {
    const r = 0.2126, g = 0.7152, b = 0.0722;
    final i = 1 - s;
    return [
      i * r + s, i * g, i * b, 0, 0, //
      i * r, i * g + s, i * b, 0, 0, //
      i * r, i * g, i * b + s, 0, 0, //
      0, 0, 0, 1, 0, //
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final solid = Motion.solidMaterials(context);
    final color = tint ?? c.bar;
    final edge = border
        ? (shape is RoundedRectangleBorder
              ? (shape as RoundedRectangleBorder).copyWith(
                  side: BorderSide(color: c.barBorder, width: 0.5),
                )
              : shape is StadiumBorder
              ? StadiumBorder(side: BorderSide(color: c.barBorder, width: 0.5))
              : shape)
        : shape;
    Widget surface = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: ShapeDecoration(shape: edge),
      child: ColoredBox(
        color: solid ? Color.alphaBlend(color, c.groupedBackground) : color,
        child: child,
      ),
    );
    if (!solid) {
      surface = BackdropFilter(
        filter: ui.ImageFilter.compose(
          outer: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          inner: _saturate,
        ),
        child: surface,
      );
    }
    surface = ClipPath(
      clipper: ShapeBorderClipper(
        shape: shape,
        textDirection: Directionality.maybeOf(context),
      ),
      child: surface,
    );
    if (!shadow) return surface;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.5 : 0.12),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.3 : 0.05),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: surface,
    );
  }
}

/// A rounded square holding a white glyph, as in Settings.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, required this.color, this.size = 30});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: ShapeDecoration(
      color: color,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
    ),
    child: Icon(icon, size: size * 0.62, color: Colors.white),
  );
}

/// An inset grouped section: an optional caption, then rows on one raised
/// card divided by hairlines, then an optional footnote.
class GroupedSection extends StatelessWidget {
  const GroupedSection({
    super.key,
    this.header,
    this.footer,
    required this.children,
    this.dividerIndent = Space.s16,
    this.padding = const EdgeInsets.only(top: Space.s24),
  });

  final String? header;
  final String? footer;
  final List<Widget> children;

  /// Where the hairlines start: past the icon when rows have one.
  final double dividerIndent;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final small = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                Space.s16,
                0,
                Space.s16,
                7,
              ),
              child: Text(header!, style: small?.copyWith(color: c.label2)),
            ),
          Material(
            color: c.cell,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(Radii.lg),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, row) in children.indexed) ...[
                  if (i > 0) Divider(indent: dividerIndent),
                  row,
                ],
              ],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                Space.s16,
                7,
                Space.s16,
                0,
              ),
              child: Text(footer!, style: small?.copyWith(color: c.label2)),
            ),
        ],
      ),
    );
  }
}

/// A row in a [GroupedSection]: badge, title and subtitle, a value, and a
/// chevron when it leads somewhere. Highlights on touch, as a table cell.
class GroupedRow extends StatelessWidget {
  const GroupedRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.value,
    this.trailing,
    this.onTap,
    this.chevron,
    this.destructive = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Defaults to showing when the row is tappable.
  final bool? chevron;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.appColors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s16,
            vertical: 9,
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                IconBadge(icon!, color: iconColor ?? theme.colorScheme.primary),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: destructive ? theme.colorScheme.error : null,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (value != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: Space.s8),
                  child: Text(
                    value!,
                    style: theme.textTheme.bodyLarge?.copyWith(color: c.label2),
                  ),
                ),
              ?trailing,
              if (chevron ?? onTap != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 6),
                  child: Icon(
                    CupertinoIcons.forward,
                    size: 20,
                    color: c.label3,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A round, filled toolbar button (search, notifications, more).
class CircleGlyphButton extends StatelessWidget {
  const CircleGlyphButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.badge,
  });
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  /// Wraps the glyph (a [Badge], say) when given.
  final Widget Function(Widget glyph)? badge;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final glyph = Icon(
      icon,
      size: 20,
      color: Theme.of(context).colorScheme.primary,
    );
    Widget button = Pressable(
      onTap: onPressed,
      scale: 0.9,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: c.fill, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: badge == null ? glyph : badge!(glyph),
      ),
    );
    if (tooltip != null) button = Tooltip(message: tooltip!, child: button);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: Space.s8),
      child: button,
    );
  }
}

/// A page under a large title that shrinks into a translucent bar as the
/// content scrolls up beneath it.
class LargeTitlePage extends StatelessWidget {
  const LargeTitlePage({
    super.key,
    required this.title,
    required this.slivers,
    this.actions = const [],
    this.floatingActionButton,
    this.controller,
    this.fillRemaining,
  });

  final String title;
  final List<Widget> slivers;
  final List<Widget> actions;
  final Widget? floatingActionButton;
  final ScrollController? controller;

  /// A body that fills the rest of the screen and scrolls on its own (a
  /// pager, say), placed after [slivers].
  final Widget? fillRemaining;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Scaffold(
      floatingActionButton: floatingActionButton,
      // Tells the bar the page color: it starts invisible, with no
      // hairline, and fades into the blurred material as it collapses.
      body: CupertinoPageScaffoldBackgroundColor(
        color: c.groupedBackground,
        child: _scrollView(c),
      ),
    );
  }

  Widget _scrollView(AppColors c) => CustomScrollView(
    controller: controller,
    physics: fillRemaining == null
        ? null
        : const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
    slivers: [
      CupertinoSliverNavigationBar(
        largeTitle: Text(title),
        // Root pages live side by side in the shell; a shared hero
        // would clash.
        transitionBetweenRoutes: false,
        automaticallyImplyLeading: false,
        backgroundColor: c.bar,
        border: Border(bottom: BorderSide(color: c.separator, width: 0.5)),
        padding: const EdgeInsetsDirectional.only(end: Space.s16),
        trailing: actions.isEmpty
            ? null
            : Row(mainAxisSize: MainAxisSize.min, children: actions),
      ),
      ...slivers,
      if (fillRemaining != null)
        SliverFillRemaining(hasScrollBody: true, child: fillRemaining),
    ],
  );
}

/// Room to leave under the last item of a page: the bars and buttons that
/// float over its bottom edge.
double bottomClearance(BuildContext context, {bool fab = true}) =>
    MediaQuery.paddingOf(context).bottom + (fab ? 88 : Space.s24);

/// A bottom sheet that, as it rises, pushes the page behind it back: smaller,
/// lower, its corners rounded. While the sheet is dragged the page follows
/// the finger too, so either can be grabbed and let go of mid-way.
class AppSheetRoute<T> extends ModalBottomSheetRoute<T> {
  AppSheetRoute({
    required super.builder,
    super.capturedThemes,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.isScrollControlled = true,
    super.useSafeArea = true,
    super.showDragHandle,
    super.settings,
  }) : super(
         sheetAnimationStyle: const AnimationStyle(
           duration: Duration(milliseconds: 420),
           reverseDuration: Duration(milliseconds: 260),
         ),
       );

  @override
  DelegatedTransitionBuilder? get delegatedTransition => _pushBack;

  static Widget? _pushBack(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) {
    if (Motion.reduced(context)) return child;
    final top = MediaQuery.paddingOf(context).top;
    final size = MediaQuery.sizeOf(context);
    return AnimatedBuilder(
      animation: secondaryAnimation,
      child: child,
      builder: (context, child) {
        final t = Curves.easeOut.transform(
          secondaryAnimation.value.clamp(0.0, 1.0),
        );
        const minScale = 0.92;
        final scale = 1 - (1 - minScale) * t;
        // Keep the shrunken page's top just under the status bar.
        final dy = (top + 8) * t;
        final radius = 12 + 28 * t;
        return Transform(
          alignment: Alignment.topCenter,
          transform: Matrix4.identity()
            ..translateByDouble(0, dy, 0, 1)
            ..scaleByDouble(scale, scale, 1, 1),
          child: ClipRSuperellipse(
            clipBehavior: t == 0 ? Clip.none : Clip.antiAlias,
            borderRadius: BorderRadius.circular(t == 0 ? 0 : radius),
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Shows [builder] in an [AppSheetRoute].
Future<T?> showAppSheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool scrollControlled = true,
  bool useRootNavigator = false,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final loc = MaterialLocalizations.of(context);
  return navigator.push(
    AppSheetRoute<T>(
      builder: builder,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: scrollControlled,
      barrierLabel: loc.scrimLabel,
      barrierOnTapHint: loc.scrimOnTapHint(loc.bottomSheetLabel),
    ),
  );
}

/// Where a released drag will come to rest, as a scroll view decelerates:
/// [velocity] in units per second, [decelerationRate] per millisecond.
double projectMomentum(double velocity, {double decelerationRate = 0.998}) =>
    (velocity / 1000) * decelerationRate / (1 - decelerationRate);

/// Resistance past an edge: the further out, the less it gives.
double rubberBand(double overshoot, double dimension, {double c = 0.55}) =>
    overshoot.sign *
    (overshoot.abs() * dimension * c) /
    (dimension + c * overshoot.abs());

/// Clamps [value] to [min]..[max], rubber-banding the excess.
double rubberBandClamp(double value, double min, double max, double dim) {
  if (value < min) return min + rubberBand(value - min, dim);
  if (value > max) return max + rubberBand(value - max, dim);
  return value;
}
