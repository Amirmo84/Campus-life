import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/utils/dates.dart';
import '../../../services/app_lock.dart';
import '../../navigation.dart';

const lockRouteName = '/lock';

/// The lock screen as a route. It sits on top of the app's own routes, so
/// the back button can't reveal what's underneath (see [LockScreen]).
Route<void> lockRoute() => PageRouteBuilder<void>(
  settings: const RouteSettings(name: lockRouteName),
  transitionDuration: const Duration(milliseconds: 200),
  reverseTransitionDuration: const Duration(milliseconds: 200),
  pageBuilder: (_, _, _) => const LockScreen(),
  transitionsBuilder: (_, animation, _, child) =>
      FadeTransition(opacity: animation, child: child),
);

/// Locks the app again after [relockAfter] in the background, and keeps
/// notification taps waiting while it's locked. Wraps the app's Navigator
/// (MaterialApp.builder).
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appUnlocked.value = !ref.read(appLockedProvider);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appUnlocked.value = true;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final now = ref.read(lockClockProvider)();
    switch (state) {
      // Not `inactive`: the fingerprint prompt and the notification shade
      // cause that without leaving the app.
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _leftAt ??= now;
      case AppLifecycleState.resumed:
        final leftAt = _leftAt;
        _leftAt = null;
        if (leftAt != null && now.difference(leftAt) >= relockAfter) {
          ref.read(appLockedProvider.notifier).lock();
        }
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appLockedProvider, (was, locked) {
      appUnlocked.value = !locked;
      if (locked && was == false) {
        appNavigatorKey.currentState?.push(lockRoute());
      }
    });
    return widget.child;
  }
}

/// Unlock screen (design SCR_Sup_06). With [verifyOnly] it just checks the
/// PIN — before changing or turning off the lock — and pops `true`.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key, this.verifyOnly = false});
  final bool verifyOnly;

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  int _failures = 0;
  int _errorTick = 0;
  bool _showError = false;
  DateTime? _lockedOutUntil;
  Timer? _countdown;

  @override
  void initState() {
    super.initState();
    // Offer the fingerprint right away when unlocking the app.
    if (!widget.verifyOnly && ref.read(lockSettingsProvider).biometricEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
    }
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  void _done() {
    if (widget.verifyOnly) {
      Navigator.of(context).pop(true);
      return;
    }
    ref.read(appLockedProvider.notifier).unlock();
    Navigator.of(context)
        .popUntil((route) => route.settings.name != lockRouteName);
  }

  Future<void> _biometric() async {
    final s = S.of(context);
    final ok = await ref
        .read(biometricGatewayProvider)
        .authenticate(s.biometricReason);
    if (ok && mounted) _done();
  }

  int get _secondsLeft {
    final until = _lockedOutUntil;
    if (until == null) return 0;
    final left = until.difference(ref.read(lockClockProvider)()).inMilliseconds;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  void _submit(String pin) {
    if (ref.read(lockSettingsProvider).verify(pin)) {
      HapticFeedback.lightImpact();
      _done();
      return;
    }
    HapticFeedback.heavyImpact();
    setState(() {
      _failures++;
      _errorTick++;
      _showError = true;
      if (_failures >= maxPinAttempts) {
        _failures = 0;
        _lockedOutUntil = ref.read(lockClockProvider)().add(lockoutDuration);
        _countdown?.cancel();
        _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted) return;
          setState(() {});
          if (_secondsLeft == 0) {
            t.cancel();
            _lockedOutUntil = null;
            _showError = false;
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final settings = ref.watch(lockSettingsProvider);
    final wait = _secondsLeft;
    final message = wait > 0
        ? Dates.digits(s.tooManyAttempts(wait), s.isFa)
        : _showError
        ? s.wrongPin
        : (widget.verifyOnly ? s.enterCurrentPin : s.enterPin);

    return PopScope(
      // Back while locked leaves the app instead of revealing it.
      canPop: widget.verifyOnly,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) SystemNavigator.pop();
      },
      child: PinEntryView(
        title: widget.verifyOnly ? s.currentPinTitle : s.lockTitle,
        message: message,
        isError: _showError || wait > 0,
        errorTick: _errorTick,
        enabled: wait == 0,
        onComplete: _submit,
        onBiometric: settings.biometricEnabled ? _biometric : null,
        onClose: widget.verifyOnly ? () => Navigator.of(context).pop() : null,
      ),
    );
  }
}

/// Choosing a PIN: enter it, then confirm it. Pops the PIN.
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key});

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  String? _first;
  bool _mismatch = false;
  int _errorTick = 0;

  void _submit(String pin) {
    final first = _first;
    if (first == null) {
      setState(() {
        _first = pin;
        _mismatch = false;
      });
    } else if (first == pin) {
      Navigator.of(context).pop(pin);
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _first = null;
        _mismatch = true;
        _errorTick++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return PinEntryView(
      title: s.setPinTitle,
      message: _mismatch
          ? s.pinMismatch
          : (_first == null ? s.choosePin : s.confirmPin),
      isError: _mismatch,
      errorTick: _errorTick,
      onComplete: _submit,
      onClose: () => Navigator.of(context).pop(),
    );
  }
}

/// The shared layout of SCR_Sup_06: logo, title, message, PIN dots, number
/// pad, and the fingerprint pill when [onBiometric] is given.
class PinEntryView extends StatefulWidget {
  const PinEntryView({
    super.key,
    required this.title,
    required this.message,
    required this.onComplete,
    this.isError = false,
    this.errorTick = 0,
    this.enabled = true,
    this.onBiometric,
    this.onClose,
  });

  final String title;
  final String message;
  final bool isError;

  /// Changes on every wrong entry, to shake the dots.
  final int errorTick;
  final bool enabled;
  final ValueChanged<String> onComplete;
  final VoidCallback? onBiometric;
  final VoidCallback? onClose;

  @override
  State<PinEntryView> createState() => _PinEntryViewState();
}

class _PinEntryViewState extends State<PinEntryView>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );

  @override
  void didUpdateWidget(PinEntryView old) {
    super.didUpdateWidget(old);
    if (widget.errorTick != old.errorTick) _shake.forward(from: 0);
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _digit(int d) {
    if (!widget.enabled || _pin.length >= pinLength) return;
    HapticFeedback.selectionClick();
    setState(() => _pin += '$d');
    if (_pin.length == pinLength) {
      final pin = _pin;
      // Let the last dot fill before the result shows.
      Future.delayed(const Duration(milliseconds: 120), () {
        if (!mounted) return;
        setState(() => _pin = '');
        widget.onComplete(pin);
      });
    }
  }

  void _delete() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = _LockColors.of(context);

    final header = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 76,
          height: 76,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: c.card,
            border: Border.all(color: c.cardBorder),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Image.asset('assets/logo.png'),
        ),
        const SizedBox(height: 18),
        Text(
          widget.title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          widget.message,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: widget.isError ? scheme.error : c.muted,
            fontWeight: widget.isError ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        const SizedBox(height: 18),
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) => Transform.translate(
            offset: Offset(
              math.sin(_shake.value * math.pi * 6) * 10 * (1 - _shake.value),
              0,
            ),
            child: child,
          ),
          child: Semantics(
            label: '${_pin.length} / $pinLength',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              // Digits are entered left to right, like the pad (design).
              textDirection: TextDirection.ltr,
              children: [
                for (var i = 0; i < pinLength; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _pin.length ? c.dot : c.dotEmpty,
                        border: i < _pin.length
                            ? null
                            : Border.all(color: c.dotBorder, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );

    Widget key({
      required Widget child,
      required VoidCallback? onTap,
      Color? fill,
      Color? border,
      String? label,
    }) => Semantics(
      button: true,
      label: label,
      child: SizedBox.square(
        dimension: 68,
        child: Material(
          color: fill ?? Colors.transparent,
          shape: CircleBorder(
            side: border == null ? BorderSide.none : BorderSide(color: border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Center(child: child),
          ),
        ),
      ),
    );

    Widget digit(int d) => key(
      fill: c.key,
      border: c.keyBorder,
      onTap: widget.enabled ? () => _digit(d) : null,
      child: Text(
        Dates.digits(d, s.isFa),
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: widget.enabled ? c.keyText : c.muted,
        ),
      ),
    );

    Widget row(List<Widget> keys) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, k) in keys.indexed) ...[
          if (i > 0) const SizedBox(width: 32),
          k,
        ],
      ],
    );

    final pad = Directionality(
      // Number pads read left to right in every language.
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row([digit(1), digit(2), digit(3)]),
          const SizedBox(height: 16),
          row([digit(4), digit(5), digit(6)]),
          const SizedBox(height: 16),
          row([digit(7), digit(8), digit(9)]),
          const SizedBox(height: 16),
          row([
            widget.onBiometric == null
                ? const SizedBox.square(dimension: 68)
                : key(
                    fill: c.accentBg,
                    border: c.accentBorder,
                    label: s.fingerprintUnlock,
                    onTap: widget.onBiometric,
                    child: Icon(Icons.fingerprint, size: 28, color: c.accent),
                  ),
            digit(0),
            key(
              label: s.deleteDigit,
              onTap: _pin.isEmpty ? null : _delete,
              child: Icon(CupertinoIcons.delete_left, size: 22, color: c.muted),
            ),
          ]),
        ],
      ),
    );

    final content = SizedBox(
      width: 348,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          const SizedBox(height: 28),
          pad,
          if (widget.onBiometric != null) ...[
            const SizedBox(height: 28),
            SizedBox(
              width: 268,
              height: 48,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: c.accentBg,
                  foregroundColor: c.accent,
                  side: BorderSide(color: c.accentBorder),
                  shape: const StadiumBorder(),
                ),
                onPressed: widget.onBiometric,
                icon: const Icon(Icons.fingerprint, size: 20),
                label: Text(
                  s.fingerprintUnlock,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 28, 16, 36),
                // Shrinks on short screens instead of overflowing.
                child: FittedBox(fit: BoxFit.scaleDown, child: content),
              ),
            ),
            if (widget.onClose != null)
              PositionedDirectional(
                top: 4,
                start: 4,
                child: IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// SCR_Sup_06 colors, light and dark.
class _LockColors {
  const _LockColors({
    required this.card,
    required this.cardBorder,
    required this.key,
    required this.keyBorder,
    required this.keyText,
    required this.muted,
    required this.dot,
    required this.dotEmpty,
    required this.dotBorder,
    required this.accent,
    required this.accentBg,
    required this.accentBorder,
  });

  factory _LockColors.of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;

  final Color card, cardBorder, key, keyBorder, keyText, muted;
  final Color dot, dotEmpty, dotBorder, accent, accentBg, accentBorder;

  static const _light = _LockColors(
    card: Color(0xFFFFFFFF),
    cardBorder: Color(0xFFE2E8F0),
    key: Color(0xFFFFFFFF),
    keyBorder: Color(0xFFE2E8F0),
    keyText: Color(0xFF0F172A),
    muted: Color(0xFF64748B),
    dot: Color(0xFF2563EB),
    dotEmpty: Color(0xFFFFFFFF),
    dotBorder: Color(0xFFCBD5E1),
    accent: Color(0xFF2563EB),
    accentBg: Color(0xFFEFF6FF),
    accentBorder: Color(0xFFBFDBFE),
  );

  static const _dark = _LockColors(
    card: Color(0xFF131B2E),
    cardBorder: Color(0xFF303B4C),
    key: Color(0xFF171E2A),
    keyBorder: Color(0xFF303B4C),
    keyText: Color(0xFFF8FAFC),
    muted: Color(0xFF94A3B8),
    dot: Color(0xFF3B82F6),
    dotEmpty: Color(0xFF131B2E),
    dotBorder: Color(0xFF475569),
    accent: Color(0xFF60A5FA),
    accentBg: Color(0xFF17253B),
    accentBorder: Color(0xFF3B82F6),
  );
}
