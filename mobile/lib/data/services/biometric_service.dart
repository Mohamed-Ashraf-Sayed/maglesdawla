import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wraps device biometric auth (Face ID / Touch ID / fingerprint) and
/// persists whether the user has enabled it.
class BiometricService {
  static const _enabledKey = 'biometric_enabled';
  static const _promptedKey = 'biometric_prompted';

  final LocalAuthentication _auth = LocalAuthentication();

  Future<bool> isAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return false;
      final canCheck = await _auth.canCheckBiometrics;
      if (!canCheck) return false;
      final available = await _auth.getAvailableBiometrics();
      return available.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// What kind of biometric the device offers (used to label the button).
  Future<BiometricKind> biometricKind() async {
    try {
      final list = await _auth.getAvailableBiometrics();
      if (list.contains(BiometricType.face)) return BiometricKind.face;
      if (list.contains(BiometricType.fingerprint)) return BiometricKind.fingerprint;
      if (list.contains(BiometricType.iris)) return BiometricKind.iris;
      if (list.contains(BiometricType.strong) ||
          list.contains(BiometricType.weak)) {
        return BiometricKind.generic;
      }
    } catch (_) {}
    return BiometricKind.none;
  }

  Future<bool> authenticate({String? reason}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason ?? 'افتح التطبيق ببصمتك',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_enabledKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setEnabled(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, value);
    } catch (_) {}
  }

  Future<bool> wasPrompted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_promptedKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> markPrompted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_promptedKey, true);
    } catch (_) {}
  }

  Future<void> reset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_enabledKey);
      await prefs.remove(_promptedKey);
    } catch (_) {}
  }
}

enum BiometricKind { face, fingerprint, iris, generic, none }

extension BiometricKindLabel on BiometricKind {
  String get arabicLabel {
    switch (this) {
      case BiometricKind.face:
        return 'بصمة الوجه';
      case BiometricKind.fingerprint:
        return 'بصمة الإصبع';
      case BiometricKind.iris:
        return 'بصمة العين';
      case BiometricKind.generic:
        return 'البصمة';
      case BiometricKind.none:
        return '';
    }
  }
}

final biometricServiceProvider =
    Provider<BiometricService>((_) => BiometricService());
