import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/services/biometric_service.dart';

/// Tracks whether the app is currently locked behind biometric auth.
///
/// State values:
///   - `null`  → not yet determined (router waits on splash)
///   - `true`  → biometric is enabled and the user hasn't unlocked yet
///   - `false` → either biometric is disabled, or the user just unlocked /
///               logged in.
class BiometricLockController extends StateNotifier<bool?> {
  BiometricLockController(this.ref) : super(null);

  final Ref ref;

  /// Called once at app start to decide whether to lock.
  Future<void> initialize() async {
    try {
      final svc = ref.read(biometricServiceProvider);
      final enabled = await svc.isEnabled();
      if (!enabled) {
        state = false;
        return;
      }
      // Make sure the device still supports it (user may have removed
      // their fingerprints/Face ID since enabling).
      final available = await svc.isAvailable();
      state = available; // true if locked, false if can't lock
    } catch (_) {
      state = false;
    }
  }

  /// Called when user authenticates via password or biometric.
  void markUnlocked() {
    state = false;
  }

  /// Called when user logs out — reset lock state.
  void reset() {
    state = false;
  }
}

final biometricLockProvider =
    StateNotifierProvider<BiometricLockController, bool?>(
  (ref) => BiometricLockController(ref),
);
