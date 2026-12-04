import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../data/database.dart';
import '../providers.dart';

/// App lock (design SCR_Sup_06): a 4-digit PIN, optionally fingerprint.
///
/// Only a salted SHA-256 hash of the PIN is stored, in app_settings, which
/// lives in the app's private storage. The `lock.` keys belong to this
/// phone: they are never exported in a backup.
abstract final class LockKeys {
  static const prefix = 'lock.';
  static const pinHash = 'lock.pin_hash';
  static const salt = 'lock.salt';
  static const biometric = 'lock.biometric';
}

const pinLength = 4;

/// After this many wrong PINs in a row, input pauses for [lockoutDuration].
const maxPinAttempts = 5;
const lockoutDuration = Duration(seconds: 30);

/// Leaving the app for less than this (a file picker, a quick look at a
/// message) doesn't lock it again.
const relockAfter = Duration(seconds: 30);

String hashPin(String pin, String salt) =>
    sha256.convert(utf8.encode('$salt:$pin')).toString();

String newSalt([Random? random]) {
  final r = random ?? Random.secure();
  return base64Url.encode([for (var i = 0; i < 16; i++) r.nextInt(256)]);
}

@immutable
class LockSettings {
  const LockSettings({this.pinHash, this.salt, this.biometric = false});

  factory LockSettings.fromSettings(Map<String, String> s) => LockSettings(
    pinHash: s[LockKeys.pinHash],
    salt: s[LockKeys.salt],
    biometric: s[LockKeys.biometric] == 'true',
  );

  final String? pinHash;
  final String? salt;
  final bool biometric;

  bool get enabled => pinHash != null && salt != null;

  /// Fingerprint only counts while a PIN is set (it's the fallback).
  bool get biometricEnabled => enabled && biometric;

  bool verify(String pin) => enabled && hashPin(pin, salt!) == pinHash;
}

final lockSettingsProvider = Provider<LockSettings>(
  (ref) => LockSettings.fromSettings(
    ref.watch(settingsProvider).value ?? ref.read(initialSettingsProvider),
  ),
);

/// Saves a new PIN (turning the lock on, or changing the PIN).
Future<void> saveLockPin(AppDatabase db, String pin) {
  final salt = newSalt();
  return db.setSettings({
    LockKeys.salt: salt,
    LockKeys.pinHash: hashPin(pin, salt),
  });
}

/// Turns the lock off, fingerprint included.
Future<void> clearLock(AppDatabase db) => db.setSettings({
  LockKeys.salt: null,
  LockKeys.pinHash: null,
  LockKeys.biometric: null,
});

Future<void> setBiometricLock(AppDatabase db, bool on) =>
    db.setSetting(LockKeys.biometric, on ? 'true' : null);

/// Whether the app is currently locked. It starts locked when a PIN was
/// saved; the lock gate locks it again after time in the background.
class AppLockNotifier extends Notifier<bool> {
  @override
  bool build() =>
      LockSettings.fromSettings(ref.read(initialSettingsProvider)).enabled;

  void lock() {
    if (ref.read(lockSettingsProvider).enabled) state = true;
  }

  void unlock() => state = false;
}

final appLockedProvider = NotifierProvider<AppLockNotifier, bool>(
  AppLockNotifier.new,
);

/// The clock the lock gate uses; tests replace it.
final lockClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

// ───────────────────────── Fingerprint ─────────────────────────

/// Everything the lock needs from the platform's biometrics.
abstract class BiometricGateway {
  /// True when the phone has a fingerprint (or face) enrolled.
  Future<bool> available();

  /// Shows the system prompt. False when the user cancels or it fails.
  Future<bool> authenticate(String reason);
}

class LocalAuthBiometricGateway implements BiometricGateway {
  LocalAuthBiometricGateway();
  final _auth = LocalAuthentication();

  @override
  Future<bool> available() async {
    try {
      return await _auth.isDeviceSupported() &&
          await _auth.canCheckBiometrics &&
          (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (e) {
      debugPrint('Biometric check failed: $e');
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (e) {
      debugPrint('Biometric prompt failed: $e');
      return false;
    }
  }
}

class NoBiometricGateway implements BiometricGateway {
  const NoBiometricGateway();
  @override
  Future<bool> available() async => false;
  @override
  Future<bool> authenticate(String reason) async => false;
}

/// The real plugin is installed in `main`; tests and tools get none.
final biometricGatewayProvider = Provider<BiometricGateway>(
  (_) => const NoBiometricGateway(),
);

final biometricAvailableProvider = FutureProvider<bool>(
  (ref) => ref.watch(biometricGatewayProvider).available(),
);
