import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../providers.dart';

/// Minimal Profile & Settings: theme + language. Student info, semester
/// management and backup come next.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final mode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.all(Space.s16),
        children: [
          Text(s.theme, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: Space.s8),
          SegmentedButton<ThemeMode>(
            segments: [
              ButtonSegment(value: ThemeMode.light, label: Text(s.themeLight)),
              ButtonSegment(value: ThemeMode.dark, label: Text(s.themeDark)),
              ButtonSegment(
                value: ThemeMode.system,
                label: Text(s.themeSystem),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (v) =>
                ref.read(themeModeProvider.notifier).set(v.first),
          ),
          const SizedBox(height: Space.s24),
          Text(s.language, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: Space.s8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'fa', label: Text('فارسی')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {locale.languageCode},
            onSelectionChanged: (v) =>
                ref.read(localeProvider.notifier).set(Locale(v.first)),
          ),
        ],
      ),
    );
  }
}
