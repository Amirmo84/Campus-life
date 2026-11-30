import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Maps the design tokens onto Material 3 (see "Developer Handoff" board).
abstract final class AppTheme {
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF2563EB),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFEFF6FF),
    onPrimaryContainer: Color(0xFF1D4ED8),
    secondary: Color(0xFF0D9488),
    onSecondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF7C3AED),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFDC2626),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF0F172A),
    onSurfaceVariant: Color(0xFF475569),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF8FAFC),
    surfaceContainer: Color(0xFFFFFFFF),
    surfaceContainerHigh: Color(0xFFF1F5F9),
    surfaceContainerHighest: Color(0xFFE2E8F0),
    outline: Color(0xFFCBD5E1),
    outlineVariant: Color(0xFFE2E8F0),
    scrim: Color(0x80000000),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF8AB4F8),
    onPrimary: Color(0xFF10223D),
    primaryContainer: Color(0xFF233B63),
    onPrimaryContainer: Color(0xFFD6E5FF),
    secondary: Color(0xFF5EEAD4),
    onSecondary: Color(0xFF10223D),
    tertiary: Color(0xFFC084FC),
    onTertiary: Color(0xFF10223D),
    error: Color(0xFFF87171),
    onError: Color(0xFF10223D),
    surface: Color(0xFF171E2A),
    onSurface: Color(0xFFF1F5F9),
    onSurfaceVariant: Color(0xFFAAB6C5),
    surfaceContainerLowest: Color(0xFF0C0F16),
    surfaceContainerLow: Color(0xFF1B2330),
    surfaceContainer: Color(0xFF202A39),
    surfaceContainerHigh: Color(0xFF293548),
    surfaceContainerHighest: Color(0xFF334158),
    outline: Color(0xFF465366),
    outlineVariant: Color(0xFF303B4C),
    scrim: Color(0xB3000000),
  );

  static ThemeData light() => _build(
    _lightScheme,
    AppColors.light,
    background: const Color(0xFFF8FAFC),
  );

  static ThemeData dark() =>
      _build(_darkScheme, AppColors.dark, background: const Color(0xFF10141D));

  static ThemeData _build(
    ColorScheme scheme,
    AppColors colors, {
    required Color background,
  }) {
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.lg),
      side: BorderSide(color: scheme.outlineVariant),
    );
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      // Vazirmatn (bundled, assets/fonts) covers Persian and Latin, so one
      // family serves both languages.
      fontFamily: 'Vazirmatn',
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
        surfaceTintColor: Colors.transparent,
        height: 68,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide(color: scheme.outline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.md),
          ),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.x2l)),
        ),
      ),
    );
    // App bar titles derive from the theme's text styles (not a bare
    // TextStyle), so they pick up the app font once one is bundled.
    return theme.copyWith(
      appBarTheme: theme.appBarTheme.copyWith(
        titleTextStyle: theme.textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
    );
  }
}
