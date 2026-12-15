import 'package:flutter/material.dart';

/// Semantic colors, after Apple's system palette: grouped backgrounds with
/// raised "cells", hairline separators, translucent fills and bar materials,
/// and the system tints for statuses (each with a soft tinted background).
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.success,
    required this.warning,
    required this.disabled,
    required this.notStartedFg,
    required this.notStartedBg,
    required this.inProgressFg,
    required this.inProgressBg,
    required this.completedFg,
    required this.completedBg,
    required this.overdueFg,
    required this.overdueBg,
    required this.extendedFg,
    required this.extendedBg,
    required this.groupedBackground,
    required this.cell,
    required this.cellRaised,
    required this.separator,
    required this.fill,
    required this.fillStrong,
    required this.label2,
    required this.label3,
    required this.bar,
    required this.barBorder,
    required this.switchOn,
  });

  final Color success;
  final Color warning;
  final Color disabled;
  final Color notStartedFg;
  final Color notStartedBg;
  final Color inProgressFg;
  final Color inProgressBg;
  final Color completedFg;
  final Color completedBg;
  final Color overdueFg;
  final Color overdueBg;
  final Color extendedFg;
  final Color extendedBg;

  /// The page behind grouped content (systemGroupedBackground).
  final Color groupedBackground;

  /// A raised row or card on the grouped background.
  final Color cell;

  /// A surface raised above a cell (popovers, the selected segment in dark).
  final Color cellRaised;

  /// Hairline between rows.
  final Color separator;

  /// Translucent fill for controls: search fields, segment tracks, chips.
  final Color fill;
  final Color fillStrong;

  /// Secondary and tertiary text (subtitles, placeholders, chevrons).
  final Color label2;
  final Color label3;

  /// Translucent bar material (blurred behind) and its hairline edge.
  final Color bar;
  final Color barBorder;

  final Color switchOn;

  static const light = AppColors(
    success: Color(0xFF248A3D),
    warning: Color(0xFFC93400),
    disabled: Color(0xFFAEAEB2),
    notStartedFg: Color(0xFF636366),
    notStartedBg: Color(0x1F787880),
    inProgressFg: Color(0xFF0066D6),
    inProgressBg: Color(0x1F007AFF),
    completedFg: Color(0xFF248A3D),
    completedBg: Color(0x2434C759),
    overdueFg: Color(0xFFD70015),
    overdueBg: Color(0x1FFF3B30),
    extendedFg: Color(0xFFC93400),
    extendedBg: Color(0x24FF9500),
    groupedBackground: Color(0xFFF2F2F7),
    cell: Color(0xFFFFFFFF),
    cellRaised: Color(0xFFFFFFFF),
    separator: Color(0x4A3C3C43),
    fill: Color(0x1F767680),
    fillStrong: Color(0x33787880),
    label2: Color(0xFF6E6E73),
    label3: Color(0xFFAEAEB2),
    bar: Color(0xCCF9F9F9),
    barBorder: Color(0x1A000000),
    switchOn: Color(0xFF34C759),
  );

  static const dark = AppColors(
    success: Color(0xFF30D158),
    warning: Color(0xFFFF9F0A),
    disabled: Color(0xFF636366),
    notStartedFg: Color(0xFFAEAEB2),
    notStartedBg: Color(0x3D767680),
    inProgressFg: Color(0xFF64A8FF),
    inProgressBg: Color(0x330A84FF),
    completedFg: Color(0xFF30D158),
    completedBg: Color(0x2E30D158),
    overdueFg: Color(0xFFFF6961),
    overdueBg: Color(0x33FF453A),
    extendedFg: Color(0xFFFFB340),
    extendedBg: Color(0x2EFF9F0A),
    groupedBackground: Color(0xFF000000),
    cell: Color(0xFF1C1C1E),
    cellRaised: Color(0xFF2C2C2E),
    separator: Color(0x99545458),
    fill: Color(0x3D767680),
    fillStrong: Color(0x52787880),
    label2: Color(0xFF98989F),
    label3: Color(0xFF636366),
    bar: Color(0xC71C1C1E),
    barBorder: Color(0x26FFFFFF),
    switchOn: Color(0xFF30D158),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    // Lerped, so a light/dark switch eases instead of jumping.
    return AppColors(
      success: l(success, other.success),
      warning: l(warning, other.warning),
      disabled: l(disabled, other.disabled),
      notStartedFg: l(notStartedFg, other.notStartedFg),
      notStartedBg: l(notStartedBg, other.notStartedBg),
      inProgressFg: l(inProgressFg, other.inProgressFg),
      inProgressBg: l(inProgressBg, other.inProgressBg),
      completedFg: l(completedFg, other.completedFg),
      completedBg: l(completedBg, other.completedBg),
      overdueFg: l(overdueFg, other.overdueFg),
      overdueBg: l(overdueBg, other.overdueBg),
      extendedFg: l(extendedFg, other.extendedFg),
      extendedBg: l(extendedBg, other.extendedBg),
      groupedBackground: l(groupedBackground, other.groupedBackground),
      cell: l(cell, other.cell),
      cellRaised: l(cellRaised, other.cellRaised),
      separator: l(separator, other.separator),
      fill: l(fill, other.fill),
      fillStrong: l(fillStrong, other.fillStrong),
      label2: l(label2, other.label2),
      label3: l(label3, other.label3),
      bar: l(bar, other.bar),
      barBorder: l(barBorder, other.barBorder),
      switchOn: l(switchOn, other.switchOn),
    );
  }
}

extension AppColorsX on BuildContext {
  /// Status/semantic colors for the current theme. Falls back to the default
  /// light/dark set if a theme without the extension is in use.
  AppColors get appColors {
    final theme = Theme.of(this);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
  }
}

/// Spacing on a 4-point grid.
abstract final class Space {
  static const s4 = 4.0, s8 = 8.0, s12 = 12.0, s16 = 16.0, s20 = 20.0;
  static const s24 = 24.0, s32 = 32.0, s40 = 40.0, s48 = 48.0, s64 = 64.0;
}

/// Corner radii. Cards and grouped sections share [lg]; controls nest
/// inside them one step smaller, so concentric corners stay concentric.
abstract final class Radii {
  static const xs = 6.0,
      sm = 8.0,
      md = 12.0,
      lg = 18.0,
      xl = 22.0,
      x2l = 28.0,
      full = 999.0;
}
