import 'dart:convert';

import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../data/database.dart' show SettingKeys;
import '../../providers.dart';
import '../../services/app_lock.dart';
import '../widgets/forms.dart';
import 'data_management_screen.dart';
import 'lock/lock_screen.dart';
import 'notifications/notifications_screen.dart';
import 'semesters/semesters_screen.dart';

/// Profile & settings (design SCR_06): student card, theme and language.
/// Everything is saved in the local database and restored on launch.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final mode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final profile = ref.watch(profileProvider).value ?? const StudentProfile();
    final semester = ref.watch(activeSemesterProvider).value;

    Widget sectionTitle(String text) => Padding(
      padding: const EdgeInsets.only(top: Space.s24, bottom: Space.s8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.profileTitle),
            Text(
              s.profileSubtitle,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.s16, Space.s8, Space.s16, 32),
        children: [
          _ProfileCard(
            profile: profile,
            gpa: semester?.gpa,
            photo: ref.watch(profilePhotoProvider),
            onEdit: () =>
                showFormSheet(context, ProfileFormSheet(initial: profile)),
          ),

          const SizedBox(height: Space.s12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(
                Icons.notifications_outlined,
                color: scheme.primary,
              ),
              title: Text(s.notificationsTitle),
              subtitle: Text(s.notificationSettings),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              ),
            ),
          ),
          const SizedBox(height: Space.s12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(Icons.school_outlined, color: scheme.primary),
              title: Text(s.semesters),
              subtitle: Text(semester?.title ?? s.noActiveSemester),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SemestersScreen()),
              ),
            ),
          ),
          const SizedBox(height: Space.s12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(Icons.storage_rounded, color: scheme.primary),
              title: Text(s.dataManagement),
              subtitle: Text(s.backupAndRestore),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DataManagementScreen()),
              ),
            ),
          ),

          sectionTitle(s.appearance),
          SegmentedButton<ThemeMode>(
            segments: [
              ButtonSegment(
                value: ThemeMode.light,
                icon: const Icon(Icons.light_mode_outlined),
                label: Text(s.themeLight),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: const Icon(Icons.dark_mode_outlined),
                label: Text(s.themeDark),
              ),
              ButtonSegment(
                value: ThemeMode.system,
                icon: const Icon(Icons.brightness_auto_outlined),
                label: Text(s.themeSystem),
              ),
            ],
            selected: {mode},
            showSelectedIcon: false,
            onSelectionChanged: (v) =>
                ref.read(themeModeProvider.notifier).set(v.first),
          ),

          sectionTitle(s.language),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'fa', label: Text('فارسی')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {locale.languageCode},
            showSelectedIcon: false,
            onSelectionChanged: (v) =>
                ref.read(localeProvider.notifier).set(Locale(v.first)),
          ),

          sectionTitle(s.weekStartTitle),
          SegmentedButton<WeekStart>(
            segments: [
              for (final w in WeekStart.values)
                ButtonSegment(
                  value: w,
                  label: Text(Dates.weekdayName(w.firstDay, s.isFa)),
                ),
            ],
            selected: {ref.watch(weekStartProvider)},
            showSelectedIcon: false,
            onSelectionChanged: (v) => saveWeekStart(ref, v.first),
          ),

          sectionTitle(s.securityTitle),
          const _SecurityCard(),

          const SizedBox(height: Space.s32),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_outline_rounded, size: 18, color: scheme.outline),
              const SizedBox(width: Space.s8),
              Expanded(
                child: Text(
                  s.storedLocally,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s8),
          Text(
            s.appVersion,
            style: TextStyle(color: scheme.outline, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.gpa,
    required this.photo,
    required this.onEdit,
  });
  final StudentProfile profile;
  final double? gpa;
  final Uint8List? photo;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant);

    final details = [
      ?profile.major,
      if (gpa != null) s.gpaLine(Dates.digits(gpa!.toStringAsFixed(2), fa)),
    ].join(' • ');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Row(
            children: [
              ProfileAvatar(profile: profile, photo: photo, radius: 30),
              const SizedBox(width: Space.s16),
              Expanded(
                child: profile.isEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.addYourDetails,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: Space.s4),
                          Text(s.addYourDetailsHint, style: muted),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.name ?? '—',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                          if (details.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(details, style: muted),
                          ],
                          if (profile.faculty != null)
                            Text(profile.faculty!, style: muted),
                          if (profile.studentNumber != null)
                            Text(
                              s.studentNumberLine(
                                Dates.digits(profile.studentNumber!, fa),
                              ),
                              style: muted,
                            ),
                        ],
                      ),
              ),
              Icon(Icons.edit_outlined, color: scheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class ProfileFormSheet extends ConsumerStatefulWidget {
  const ProfileFormSheet({super.key, this.initial = const StudentProfile()});
  final StudentProfile initial;

  @override
  ConsumerState<ProfileFormSheet> createState() => _ProfileFormSheetState();
}

class _ProfileFormSheetState extends ConsumerState<ProfileFormSheet> {
  late final _name = TextEditingController(text: widget.initial.name);
  late final _number = TextEditingController(
    text: widget.initial.studentNumber,
  );
  late final _major = TextEditingController(text: widget.initial.major);
  late final _faculty = TextEditingController(text: widget.initial.faculty);

  @override
  void dispose() {
    for (final c in [_name, _number, _major, _faculty]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The photo as edited in this form; until then the saved one is shown.
  bool _photoEdited = false;
  Uint8List? _photo;

  StudentProfile get _profile => StudentProfile(
    name: nullIfBlank(_name.text),
    studentNumber: nullIfBlank(_number.text),
    major: nullIfBlank(_major.text),
    faculty: nullIfBlank(_faculty.text),
  );

  Future<void> _save() async {
    await ref.read(databaseProvider).setSettings({
      ..._profile.toSettings(),
      if (_photoEdited)
        SettingKeys.photo: _photo == null ? null : base64Encode(_photo!),
    });
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickPhoto() async {
    final s = S.of(context);
    try {
      final image = await ref
          .read(photoPickerProvider)
          .pick(maxSide: profilePhotoMaxSide);
      if (image == null || !mounted) return;
      setState(() {
        _photoEdited = true;
        _photo = image;
      });
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.posterError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final photo = _photoEdited ? _photo : ref.watch(profilePhotoProvider);
    return FormSheet(
      title: s.editProfile,
      submitLabel: s.save,
      onSubmit: _save,
      children: [
        Column(
          children: [
            ListenableBuilder(
              listenable: _name,
              builder: (_, _) =>
                  ProfileAvatar(profile: _profile, photo: photo, radius: 44),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: _pickPhoto,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(photo == null ? s.addPhoto : s.changePhoto),
                ),
                if (photo != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    onPressed: () => setState(() {
                      _photoEdited = true;
                      _photo = null;
                    }),
                    icon: const Icon(Icons.no_photography_outlined),
                    label: Text(s.removePhoto),
                  ),
              ],
            ),
          ],
        ),
        TextField(
          controller: _name,
          autofocus: widget.initial.isEmpty,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: s.fullName),
        ),
        TextField(
          controller: _number,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: s.studentNumber),
        ),
        TextField(
          controller: _major,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: s.major),
        ),
        TextField(
          controller: _faculty,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(labelText: s.faculty),
        ),
      ],
    );
  }
}

/// "Security & sign-in" (design SCR_06): PIN lock and fingerprint unlock.
class _SecurityCard extends ConsumerWidget {
  const _SecurityCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final lock = ref.watch(lockSettingsProvider);
    final biometricAvailable =
        ref.watch(biometricAvailableProvider).value ?? false;
    final db = ref.read(databaseProvider);

    void snack(String text) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

    Future<String?> choosePin() => Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const PinSetupScreen()));

    Future<bool> confirmCurrentPin() async =>
        await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => const LockScreen(verifyOnly: true)),
        ) ==
        true;

    Future<void> togglePin(bool on) async {
      if (on) {
        final pin = await choosePin();
        if (pin == null) return;
        await saveLockPin(db, pin);
        if (context.mounted) snack(s.lockOn);
      } else {
        if (!await confirmCurrentPin()) return;
        await clearLock(db);
        if (context.mounted) snack(s.lockOff);
      }
    }

    Future<void> changePin() async {
      if (!await confirmCurrentPin()) return;
      final pin = await choosePin();
      if (pin == null) return;
      await saveLockPin(db, pin);
      if (context.mounted) snack(s.pinChanged);
    }

    Future<void> toggleBiometric(bool on) async {
      // Check the fingerprint works before relying on it.
      if (on &&
          !await ref
              .read(biometricGatewayProvider)
              .authenticate(s.biometricReason)) {
        return;
      }
      await setBiometricLock(db, on);
    }

    final String biometricSubtitle;
    if (!lock.enabled) {
      biometricSubtitle = s.biometricNeedsPin;
    } else if (!biometricAvailable) {
      biometricSubtitle = s.biometricUnavailable;
    } else {
      biometricSubtitle = s.biometricHint;
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SwitchListTile(
            secondary: Icon(Icons.pin_outlined, color: scheme.primary),
            title: Text(s.pinLock),
            subtitle: Text(s.pinLockHint),
            value: lock.enabled,
            onChanged: togglePin,
          ),
          if (lock.enabled)
            ListTile(
              leading: Icon(Icons.password_rounded, color: scheme.primary),
              title: Text(s.changePin),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: changePin,
            ),
          SwitchListTile(
            secondary: Icon(Icons.fingerprint, color: scheme.primary),
            title: Text(s.biometricLock),
            subtitle: Text(biometricSubtitle),
            value: lock.biometricEnabled,
            onChanged: lock.enabled && biometricAvailable
                ? toggleBiometric
                : null,
          ),
        ],
      ),
    );
  }
}

/// The student's photo, or their initials, or a person icon.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.profile,
    required this.photo,
    required this.radius,
  });
  final StudentProfile profile;
  final Uint8List? photo;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Semantics(
      image: photo != null,
      label: photo != null ? S.of(context).profilePhoto : null,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        foregroundImage: photo == null
            ? null
            : ResizeImage(
                MemoryImage(photo!),
                width: (radius * 2 * dpr).round(),
                policy: ResizeImagePolicy.fit,
              ),
        child: profile.initials.isEmpty
            ? Icon(Icons.person_rounded, size: radius * 1.05)
            : Text(
                profile.initials,
                style: TextStyle(
                  fontSize: radius * 0.66,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}
