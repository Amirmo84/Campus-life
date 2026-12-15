import 'dart:convert';

import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../data/database.dart' show SettingKeys;
import '../../providers.dart';
import '../../services/app_lock.dart';
import '../widgets/apple.dart';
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
    final theme = Theme.of(context);
    final c = context.appColors;

    Widget segmented(Widget control) => Padding(
      padding: const EdgeInsets.all(Space.s12),
      child: SizedBox(width: double.infinity, child: control),
    );

    return LargeTitlePage(
      title: s.profileTitle,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            Space.s16,
            Space.s8,
            Space.s16,
            bottomClearance(context, fab: false),
          ),
          sliver: SliverList.list(
            children: [
              _ProfileCard(
                profile: profile,
                gpa: semester?.gpa,
                photo: ref.watch(profilePhotoProvider),
                onEdit: () =>
                    showFormSheet(context, ProfileFormSheet(initial: profile)),
              ),

              GroupedSection(
                dividerIndent: 60,
                children: [
                  GroupedRow(
                    icon: CupertinoIcons.bell_fill,
                    iconColor: const Color(0xFFFF3B30),
                    title: s.notificationsTitle,
                    subtitle: s.notificationSettings,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    ),
                  ),
                  GroupedRow(
                    icon: CupertinoIcons.book_fill,
                    iconColor: scheme.primary,
                    title: s.semesters,
                    subtitle: semester?.title ?? s.noActiveSemester,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const SemestersScreen(),
                      ),
                    ),
                  ),
                  GroupedRow(
                    icon: CupertinoIcons.archivebox_fill,
                    iconColor: const Color(0xFF34C759),
                    title: s.dataManagement,
                    subtitle: s.backupAndRestore,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const DataManagementScreen(),
                      ),
                    ),
                  ),
                ],
              ),

              GroupedSection(
                header: s.appearance,
                children: [
                  segmented(
                    SegmentedButton<ThemeMode>(
                      segments: [
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: const Icon(CupertinoIcons.sun_max),
                          label: Text(s.themeLight),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: const Icon(CupertinoIcons.moon),
                          label: Text(s.themeDark),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: const Icon(CupertinoIcons.circle_lefthalf_fill),
                          label: Text(s.themeSystem),
                        ),
                      ],
                      selected: {mode},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) =>
                          ref.read(themeModeProvider.notifier).set(v.first),
                    ),
                  ),
                ],
              ),

              GroupedSection(
                header: s.language,
                children: [
                  segmented(
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'fa', label: Text('فارسی')),
                        ButtonSegment(value: 'en', label: Text('English')),
                      ],
                      selected: {locale.languageCode},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => ref
                          .read(localeProvider.notifier)
                          .set(Locale(v.first)),
                    ),
                  ),
                ],
              ),

              GroupedSection(
                header: s.weekStartTitle,
                children: [
                  segmented(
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
                  ),
                ],
              ),

              GroupedSection(
                header: s.securityTitle,
                children: const [_SecurityRows()],
              ),

              const SizedBox(height: Space.s32),
              Icon(CupertinoIcons.lock_shield, size: 22, color: c.label3),
              const SizedBox(height: Space.s8),
              Text(
                s.storedLocally,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: Space.s4),
              Text(
                s.appVersion,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: c.label3),
              ),
            ],
          ),
        ),
      ],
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
    final muted = Theme.of(context).textTheme.bodySmall;

    final details = [
      ?profile.major,
      if (gpa != null) s.gpaLine(Dates.digits(gpa!.toStringAsFixed(2), fa)),
    ].join(' • ');

    final c = context.appColors;
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onEdit,
      scale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(Space.s16),
        decoration: ShapeDecoration(
          color: c.cell,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(Radii.lg),
          ),
        ),
        child: Row(
          children: [
            ProfileAvatar(profile: profile, photo: photo, radius: 32),
            const SizedBox(width: Space.s16),
            Expanded(
              child: profile.isEmpty
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.addYourDetails, style: text.titleLarge),
                        const SizedBox(height: 2),
                        Text(s.addYourDetailsHint, style: muted),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name ?? '—',
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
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
            Icon(CupertinoIcons.forward, size: 20, color: c.label3),
          ],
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
                  icon: const Icon(CupertinoIcons.camera),
                  label: Text(photo == null ? s.addPhoto : s.changePhoto),
                ),
                if (photo != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    onPressed: () => setState(() {
                      _photoEdited = true;
                      _photo = null;
                    }),
                    icon: const Icon(CupertinoIcons.trash),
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
class _SecurityRows extends ConsumerWidget {
  const _SecurityRows();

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

    Widget divider() => const Divider(indent: 60);
    return Column(
      children: [
        SwitchListTile(
          secondary: const IconBadge(
            CupertinoIcons.lock_fill,
            color: Color(0xFF8E8E93),
          ),
          title: Text(s.pinLock),
          subtitle: Text(s.pinLockHint),
          value: lock.enabled,
          onChanged: togglePin,
        ),
        if (lock.enabled) ...[
          divider(),
          GroupedRow(
            icon: CupertinoIcons.number,
            iconColor: scheme.primary,
            title: s.changePin,
            onTap: changePin,
          ),
        ],
        divider(),
        SwitchListTile(
          secondary: const IconBadge(
            Icons.fingerprint,
            color: Color(0xFFFF2D55),
          ),
          title: Text(s.biometricLock),
          subtitle: Text(biometricSubtitle),
          value: lock.biometricEnabled,
          onChanged: lock.enabled && biometricAvailable
              ? toggleBiometric
              : null,
        ),
      ],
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
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Semantics(
      image: photo != null,
      label: photo != null ? S.of(context).profilePhoto : null,
      child: CircleAvatar(
        radius: radius,
        // Contacts-style: soft gray, white initials.
        backgroundColor: const Color(0xFF9EA3AE),
        foregroundColor: Colors.white,
        foregroundImage: photo == null
            ? null
            : ResizeImage(
                MemoryImage(photo!),
                width: (radius * 2 * dpr).round(),
                policy: ResizeImagePolicy.fit,
              ),
        child: profile.initials.isEmpty
            ? Icon(CupertinoIcons.person_fill, size: radius * 1.05)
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
