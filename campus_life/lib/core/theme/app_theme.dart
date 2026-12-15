import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_colors.dart';

/// An Apple-style theme on top of Material widgets: grouped backgrounds with
/// raised cells, the system tints, a text scale after Apple's text styles,
/// iOS page transitions with edge-swipe back, and no ink ripples (a press
/// dims or highlights at once instead).
abstract final class AppTheme {
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF007AFF),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE3EEFF),
    onPrimaryContainer: Color(0xFF0058C4),
    secondary: Color(0xFF30B0C7),
    onSecondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF5856D6),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFFF3B30),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF000000),
    onSurfaceVariant: Color(0xFF6E6E73),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF2F2F7),
    surfaceContainer: Color(0xFFFFFFFF),
    surfaceContainerHigh: Color(0xFFEBEBF0),
    surfaceContainerHighest: Color(0xFFE3E3E8),
    outline: Color(0xFFC6C6C8),
    outlineVariant: Color(0xFFE5E5EA),
    inverseSurface: Color(0xFF2C2C2E),
    onInverseSurface: Color(0xFFFFFFFF),
    scrim: Color(0x33000000),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF0A84FF),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF0B2A4D),
    onPrimaryContainer: Color(0xFF8CC4FF),
    secondary: Color(0xFF40C8E0),
    onSecondary: Color(0xFF000000),
    tertiary: Color(0xFF5E5CE6),
    onTertiary: Color(0xFFFFFFFF),
    error: Color(0xFFFF453A),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFF1C1C1E),
    onSurface: Color(0xFFFFFFFF),
    onSurfaceVariant: Color(0xFF98989F),
    surfaceContainerLowest: Color(0xFF000000),
    surfaceContainerLow: Color(0xFF1C1C1E),
    surfaceContainer: Color(0xFF1C1C1E),
    surfaceContainerHigh: Color(0xFF2C2C2E),
    surfaceContainerHighest: Color(0xFF3A3A3C),
    outline: Color(0xFF48484A),
    outlineVariant: Color(0xFF38383A),
    inverseSurface: Color(0xFFE5E5EA),
    onInverseSurface: Color(0xFF000000),
    scrim: Color(0x66000000),
  );

  /// [fa] drops letter-spacing: tracking breaks Persian letters apart.
  static ThemeData light({bool fa = true}) =>
      _build(_lightScheme, AppColors.light, fa: fa);

  static ThemeData dark({bool fa = true}) =>
      _build(_darkScheme, AppColors.dark, fa: fa);

  /// Apple's text styles (large title, title 1–3, headline, body,
  /// subheadline, footnote, captions) on Material's text-theme slots.
  /// Tracking is size-specific: tighter as type grows, a touch looser at
  /// caption sizes; leading tightens on display sizes.
  static TextTheme _textTheme(Color label, Color label2, {required bool fa}) {
    TextStyle st(
      double size,
      FontWeight weight, {
      double em = 0,
      double? height,
      Color? color,
    }) => TextStyle(
      fontFamily: 'Vazirmatn',
      fontSize: size,
      fontWeight: weight,
      letterSpacing: fa ? 0 : em * size,
      height: height,
      color: color ?? label,
    );
    const w4 = FontWeight.w400, w5 = FontWeight.w500;
    const w6 = FontWeight.w600, w7 = FontWeight.w700, w8 = FontWeight.w800;
    return TextTheme(
      displayLarge: st(52, w8, em: -0.03, height: fa ? 1.3 : 1.05),
      displayMedium: st(44, w7, em: -0.028, height: fa ? 1.3 : 1.08),
      displaySmall: st(34, w7, em: -0.022, height: fa ? 1.35 : 1.12),
      headlineLarge: st(30, w7, em: -0.02, height: fa ? 1.4 : 1.15),
      headlineMedium: st(28, w7, em: -0.018, height: fa ? 1.4 : 1.18),
      headlineSmall: st(22, w7, em: -0.012),
      titleLarge: st(20, w6, em: -0.01),
      titleMedium: st(17, w6, em: -0.008),
      titleSmall: st(15, w6, em: -0.005),
      bodyLarge: st(17, w4, em: -0.008),
      bodyMedium: st(15, w4, em: -0.004),
      bodySmall: st(13, w4, color: label2),
      labelLarge: st(15, w6),
      labelMedium: st(12, w5, em: 0.004),
      labelSmall: st(11, w5, em: 0.01),
    );
  }

  static ThemeData _build(
    ColorScheme scheme,
    AppColors c, {
    required bool fa,
  }) {
    final dark = scheme.brightness == Brightness.dark;
    final text = _textTheme(scheme.onSurface, c.label2, fa: fa);
    final cellShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.lg),
    );
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.md),
    );
    // Opaque version of the bar material, for bars nothing scrolls behind.
    final solidBar = Color.alphaBlend(c.bar, c.groupedBackground);

    // Plain (borderless) buttons fade on press, as on iOS; no ripples.
    WidgetStateProperty<Color?> fadeOnPress(Color color) =>
        WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? c.disabled
              : s.contains(WidgetState.pressed)
              ? color.withValues(alpha: 0.35)
              : color,
        );
    const noOverlay = WidgetStatePropertyAll<Color>(Colors.transparent);

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(Radii.md),
      borderSide: BorderSide.none,
    );

    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // Vazirmatn (bundled, assets/fonts) covers Persian and Latin, so one
      // family serves both languages.
      fontFamily: 'Vazirmatn',
      textTheme: text,
      extensions: [c],
      scaffoldBackgroundColor: c.groupedBackground,
      canvasColor: c.cell,
      dividerColor: c.separator,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: c.fill,
      hoverColor: Colors.transparent,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      // iOS push/pop everywhere, with the edge swipe to go back: the page
      // follows the finger and can be let go of either way.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
        },
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: scheme.brightness,
        primaryColor: scheme.primary,
        barBackgroundColor: c.bar,
        scaffoldBackgroundColor: c.groupedBackground,
        textTheme: CupertinoTextThemeData(
          primaryColor: scheme.primary,
          textStyle: text.bodyLarge,
          actionTextStyle: text.bodyLarge!.copyWith(color: scheme.primary),
          navTitleTextStyle: text.titleMedium,
          navLargeTitleTextStyle: text.displaySmall,
          navActionTextStyle: text.bodyLarge!.copyWith(color: scheme.primary),
        ),
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const Icon(CupertinoIcons.back, size: 28),
        closeButtonIconBuilder: (_) =>
            const Icon(CupertinoIcons.xmark, size: 20),
      ),
      appBarTheme: AppBarTheme(
        // The page color at rest; the bar material and a hairline once
        // content scrolls beneath it.
        backgroundColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.scrolledUnder)
              ? solidBar
              : c.groupedBackground,
        ),
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        shadowColor: c.separator,
        elevation: 0,
        scrolledUnderElevation: 0.6,
        centerTitle: true,
        toolbarHeight: 52,
        titleSpacing: Space.s8,
        iconTheme: IconThemeData(color: scheme.primary, size: 24),
        actionsIconTheme: IconThemeData(color: scheme.primary, size: 24),
        titleTextStyle: text.titleMedium,
      ),
      cardTheme: CardThemeData(
        color: c.cell,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cellShape,
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        textColor: scheme.onSurface,
        titleTextStyle: text.bodyLarge,
        subtitleTextStyle: text.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.s16),
        horizontalTitleGap: 14,
        minVerticalPadding: 10,
        minLeadingWidth: 28,
      ),
      dividerTheme: DividerThemeData(
        color: c.separator,
        thickness: 0.5,
        space: 0.5,
      ),
      // iOS switch: white thumb at full size in both states, green track.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? (dark ? const Color(0xFF8E8E93) : Colors.white)
              : Colors.white,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (s.contains(WidgetState.disabled)
                    ? c.switchOn.withValues(alpha: 0.4)
                    : c.switchOn)
              : c.fillStrong,
        ),
        trackOutlineColor: noOverlay,
        trackOutlineWidth: const WidgetStatePropertyAll(0),
        overlayColor: noOverlay,
        thumbIcon: const WidgetStatePropertyAll(
          Icon(Icons.circle, color: Colors.transparent),
        ),
      ),
      // Segmented control: a fill track with the chosen segment raised.
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? (dark ? const Color(0xFF636366) : Colors.white)
                : c.fill,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? c.disabled
                : scheme.onSurface,
          ),
          overlayColor: noOverlay,
          side: WidgetStatePropertyAll(
            BorderSide(color: dark ? const Color(0xFF2A2A2D) : const Color(0xFFE6E6EB), width: 2.5),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          textStyle: WidgetStateProperty.resolveWith(
            (s) => text.bodyMedium!.copyWith(
              fontWeight: s.contains(WidgetState.selected)
                  ? FontWeight.w600
                  : FontWeight.w500,
            ),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          iconSize: const WidgetStatePropertyAll(18),
        ),
        selectedIcon: const SizedBox.shrink(),
      ),
      // Course tabs as a segmented control too.
      tabBarTheme: TabBarThemeData(
        indicator: BoxDecoration(
          color: dark ? const Color(0xFF636366) : Colors.white,
          borderRadius: BorderRadius.circular(9),
          boxShadow: dark
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x1F000000),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                  BoxShadow(color: Color(0x0A000000), blurRadius: 1),
                ],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerHeight: 0,
        labelColor: scheme.onSurface,
        unselectedLabelColor: scheme.onSurface,
        labelStyle: text.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
        unselectedLabelStyle: text.bodyMedium!.copyWith(
          fontWeight: FontWeight.w500,
        ),
        overlayColor: noOverlay,
        splashFactory: NoSplash.splashFactory,
        labelPadding: const EdgeInsets.symmetric(horizontal: Space.s12),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.cell,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: 15,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        disabledBorder: inputBorder,
        focusedBorder: inputBorder,
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 1.2),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 1.2),
        ),
        labelStyle: text.bodyLarge!.copyWith(color: c.label2),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (s) => text.bodyMedium!.copyWith(
            color: s.contains(WidgetState.error)
                ? scheme.error
                : s.contains(WidgetState.focused)
                ? scheme.primary
                : c.label2,
          ),
        ),
        hintStyle: text.bodyLarge!.copyWith(color: c.label3),
        helperStyle: text.bodySmall,
        prefixIconColor: c.label2,
        suffixIconColor: c.label2,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.25),
        selectionHandleColor: scheme.primary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 50)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: Space.s20),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          textStyle: WidgetStatePropertyAll(text.titleMedium),
          elevation: const WidgetStatePropertyAll(0),
          overlayColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.pressed)
                ? Colors.black.withValues(alpha: 0.12)
                : null,
          ),
          iconSize: const WidgetStatePropertyAll(20),
        ),
      ),
      // The "gray" button: a fill with tinted text, no border.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 50)),
          backgroundColor: WidgetStatePropertyAll(c.fill),
          foregroundColor: fadeOnPress(scheme.primary),
          side: const WidgetStatePropertyAll(BorderSide.none),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          textStyle: WidgetStatePropertyAll(text.titleMedium),
          overlayColor: noOverlay,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: fadeOnPress(scheme.primary),
          overlayColor: noOverlay,
          textStyle: WidgetStatePropertyAll(
            text.bodyLarge!.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: Space.s12, vertical: Space.s8),
          ),
          shape: WidgetStatePropertyAll(controlShape),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: fadeOnPress(scheme.primary),
          overlayColor: noOverlay,
          iconSize: const WidgetStatePropertyAll(24),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        splashColor: Colors.transparent,
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
        shape: const StadiumBorder(),
        extendedTextStyle: text.titleMedium,
        extendedPadding: const EdgeInsetsDirectional.only(start: 18, end: 22),
        extendedIconLabelSpacing: Space.s8,
        extendedSizeConstraints: const BoxConstraints.tightFor(height: 52),
      ),
      // Filter pills: a quiet fill, the tint when chosen.
      chipTheme: ChipThemeData(
        backgroundColor: c.fill,
        selectedColor: scheme.primary,
        disabledColor: c.fill,
        labelStyle: text.bodyMedium!.copyWith(fontWeight: FontWeight.w500),
        secondaryLabelStyle: text.bodyMedium!.copyWith(
          fontWeight: FontWeight.w600,
          color: scheme.onPrimary,
        ),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        showCheckmark: false,
        checkmarkColor: scheme.onPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        color: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.primary : c.fill,
        ),
      ),
      // Round checkboxes, as in Reminders.
      checkboxTheme: CheckboxThemeData(
        shape: const CircleBorder(),
        side: BorderSide(color: c.label3, width: 1.6),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.primary : null,
        ),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        overlayColor: noOverlay,
        splashRadius: 0,
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.primary : c.label3,
        ),
        overlayColor: noOverlay,
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: scheme.primary,
        inactiveTrackColor: c.fillStrong,
        thumbColor: Colors.white,
        overlayShape: SliderComponentShape.noOverlay,
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 13,
          elevation: 3,
          pressedElevation: 5,
        ),
        valueIndicatorColor: scheme.inverseSurface,
        showValueIndicator: ShowValueIndicator.onDrag,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: c.fill,
        circularTrackColor: Colors.transparent,
        linearMinHeight: 5,
        borderRadius: BorderRadius.circular(Radii.full),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? const Color(0xFF2C2C2E) : const Color(0xFFF7F7F9),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.x2l),
        ),
        titleTextStyle: text.titleMedium,
        contentTextStyle: text.bodyMedium!.copyWith(color: scheme.onSurface),
        barrierColor: Colors.black.withValues(alpha: dark ? 0.5 : 0.25),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor: dark ? const Color(0xFF1C1C1E) : c.groupedBackground,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: dark
            ? const Color(0xFF1C1C1E)
            : c.groupedBackground,
        modalBarrierColor: Colors.black.withValues(alpha: dark ? 0.45 : 0.18),
        elevation: 0,
        modalElevation: 0,
        dragHandleColor: c.label3,
        dragHandleSize: const Size(36, 5),
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.x2l)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: dark ? const Color(0xFF2C2C2E) : const Color(0xFFF9F9FB),
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: Colors.black.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        textStyle: text.bodyLarge,
        labelTextStyle: WidgetStatePropertyAll(text.bodyLarge),
        menuPadding: EdgeInsets.zero,
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(
            dark ? const Color(0xFF2C2C2E) : const Color(0xFFF9F9FB),
          ),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.md),
            ),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark
            ? const Color(0xFF3A3A3C)
            : const Color(0xF22C2C2E),
        contentTextStyle: text.bodyMedium!.copyWith(color: Colors.white),
        actionTextColor: dark ? scheme.primary : const Color(0xFF64B5FF),
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.md),
        ),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: Color(0xFFFF3B30),
        textColor: Colors.white,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        textStyle: text.labelMedium!.copyWith(color: scheme.onInverseSurface),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: c.label2,
        collapsedIconColor: c.label2,
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(c.cellRaised),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.md),
            ),
          ),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: dark ? const Color(0xFF2C2C2E) : const Color(0xFFF7F7F9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.x2l),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: dark ? const Color(0xFF2C2C2E) : const Color(0xFFF7F7F9),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.x2l),
        ),
      ),
    );
    return theme;
  }
}
