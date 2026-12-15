import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers.dart';

/// First-launch onboarding (design SCR_Sup_01 / SCR_Sup_02): a welcome page,
/// then language and theme. Choices apply live; "skip" keeps the defaults.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(onboardingDoneProvider.notifier).complete();
    // Now that the user is in, ask for notification permission (once).
    await requestNotificationPermissionOnce(
      ref.read(databaseProvider),
      ref.read(notificationGatewayProvider),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pages,
                children: [
                  _WelcomePage(
                    onStart: () => _pages.animateToPage(
                      1,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    ),
                    onSkip: _finish,
                  ),
                  _LanguageThemePage(onFinish: _finish),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s16),
              child: SmoothPageIndicator(
                controller: _pages,
                count: 2,
                textDirection: Directionality.of(context),
                effect: ExpandingDotsEffect(
                  dotHeight: 8,
                  dotWidth: 8,
                  spacing: 6,
                  activeDotColor: scheme.primary,
                  dotColor: scheme.outlineVariant,
                ),
                onDotClicked: (i) => _pages.animateToPage(
                  i,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({required this.onStart, required this.onSkip});
  final VoidCallback onStart;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 16),
      child: Column(
        children: [
          Container(
            width: 130,
            height: 130,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(36),
            ),
            child: Image.asset('assets/logo.png'),
          ),
          const SizedBox(height: Space.s24),
          Text(
            s.appNameLocal,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: Space.s12),
          Text(
            s.onboardingTagline,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.primary,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: Space.s16),
          Text(
            s.onboardingBody,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant, height: 1.6),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              onPressed: onStart,
              child: Text(s.start),
            ),
          ),
          const SizedBox(height: Space.s8),
          TextButton(onPressed: onSkip, child: Text(s.skipSetup)),
        ],
      ),
    );
  }
}

class _LanguageThemePage extends ConsumerWidget {
  const _LanguageThemePage({required this.onFinish});
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = ref.watch(localeProvider).languageCode;
    final mode = ref.watch(themeModeProvider);
    void setLang(String code) =>
        ref.read(localeProvider.notifier).set(Locale(code));

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
      children: [
        Text(
          s.languageAndTheme,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: Space.s8),
        Text(
          s.languageAndThemeHint,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: Space.s20),
        // Each option describes itself in its own language, as in the design.
        _LanguageOption(
          title: 'فارسی',
          subtitle: 'تقویم شمسی • راست‌چین',
          direction: TextDirection.rtl,
          selected: locale == 'fa',
          onTap: () => setLang('fa'),
        ),
        const SizedBox(height: Space.s12),
        _LanguageOption(
          title: 'English',
          subtitle: 'Gregorian calendar • LTR',
          direction: TextDirection.ltr,
          selected: locale == 'en',
          onTap: () => setLang('en'),
        ),
        const SizedBox(height: Space.s24),
        Text(
          s.appThemeLabel,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: Space.s12),
        Row(
          children: [
            for (final (m, label, icon) in [
              (ThemeMode.light, s.themeLight, CupertinoIcons.sun_max),
              (ThemeMode.dark, s.themeDark, CupertinoIcons.moon),
              (ThemeMode.system, s.themeSystem, CupertinoIcons.circle_lefthalf_fill),
            ]) ...[
              if (m != ThemeMode.light) const SizedBox(width: Space.s8),
              Expanded(
                child: _ThemeOption(
                  mode: m,
                  label: label,
                  icon: icon,
                  selected: mode == m,
                  onTap: () => ref.read(themeModeProvider.notifier).set(m),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: Space.s32),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: onFinish,
          child: Text(s.startUsing),
        ),
      ],
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.title,
    required this.subtitle,
    required this.direction,
    required this.selected,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final TextDirection direction;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.lg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(
                selected
                    ? CupertinoIcons.largecircle_fill_circle
                    : CupertinoIcons.circle,
                color: selected ? scheme.primary : scheme.outline,
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      textDirection: direction,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: selected
                            ? scheme.onPrimaryContainer
                            : scheme.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      textDirection: direction,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small preview card per theme: light, dark, or half-and-half (system).
class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.mode,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final ThemeMode mode;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  static const _lightBg = Color(0xFFFFFFFF);
  static const _lightFg = Color(0xFF0F172A);
  static const _darkBg = Color(0xFF171E2A);
  static const _darkFg = Color(0xFFF1F5F9);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (mode) {
      ThemeMode.dark => (_darkBg, _darkFg),
      _ => (_lightBg, _lightFg),
    };
    return Material(
      color: bg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 90,
          child: Stack(
            children: [
              // "System" previews both themes side by side.
              if (mode == ThemeMode.system)
                const Positioned.fill(
                  child: Row(
                    // Stretch: the halves have no content to size them.
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: ColoredBox(color: _lightBg)),
                      Expanded(child: ColoredBox(color: _darkBg)),
                    ],
                  ),
                ),
              Center(
                child: Container(
                  // A chip keeps the label readable over both halves.
                  padding: mode == ThemeMode.system
                      ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
                      : EdgeInsets.zero,
                  decoration: mode == ThemeMode.system
                      ? BoxDecoration(
                          color: _lightBg,
                          borderRadius: BorderRadius.circular(Radii.md),
                          border: Border.all(color: scheme.outlineVariant),
                        )
                      : null,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: selected ? scheme.primary : fg),
                      const SizedBox(height: Space.s4),
                      Text(
                        label,
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
