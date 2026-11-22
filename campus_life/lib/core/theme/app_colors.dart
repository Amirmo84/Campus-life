import 'package:flutter/material.dart';

/// Semantic color tokens extracted from the CampusLife design file
/// (Page 03 — Design Tokens, collection "SemanticColor").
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

  static const light = AppColors(
    success: Color(0xFF16A34A),
    warning: Color(0xFFD97706),
    disabled: Color(0xFF94A3B8),
    notStartedFg: Color(0xFF475569),
    notStartedBg: Color(0xFFF1F5F9),
    inProgressFg: Color(0xFF1D4ED8),
    inProgressBg: Color(0xFFEFF6FF),
    completedFg: Color(0xFF15803D),
    completedBg: Color(0xFFF0FDF4),
    overdueFg: Color(0xFFB91C1C),
    overdueBg: Color(0xFFFEF2F2),
    extendedFg: Color(0xFFB45309),
    extendedBg: Color(0xFFFFFBEB),
  );

  static const dark = AppColors(
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    disabled: Color(0xFF64748B),
    notStartedFg: Color(0xFFAAB6C5),
    notStartedBg: Color(0xFF1B2330),
    inProgressFg: Color(0xFF8AB4F8),
    inProgressBg: Color(0xFF233B63),
    completedFg: Color(0xFF4ADE80),
    completedBg: Color(0xFF14422A),
    overdueFg: Color(0xFFF87171),
    overdueBg: Color(0xFF451A1A),
    extendedFg: Color(0xFFFBBF24),
    extendedBg: Color(0xFF45260A),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) =>
      (other is AppColors && t >= 0.5) ? other : this;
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

/// Spacing & radius scales (SpacingScale / RadiusScale collections).
abstract final class Space {
  static const s4 = 4.0, s8 = 8.0, s12 = 12.0, s16 = 16.0, s20 = 20.0;
  static const s24 = 24.0, s32 = 32.0, s40 = 40.0, s48 = 48.0, s64 = 64.0;
}

abstract final class Radii {
  static const xs = 4.0,
      sm = 8.0,
      md = 12.0,
      lg = 16.0,
      xl = 20.0,
      x2l = 24.0,
      full = 999.0;
}
