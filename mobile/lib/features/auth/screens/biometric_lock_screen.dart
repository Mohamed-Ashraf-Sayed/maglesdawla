import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/biometric_service.dart';
import '../auth_controller.dart';
import '../biometric_lock_controller.dart';

class BiometricLockScreen extends ConsumerStatefulWidget {
  const BiometricLockScreen({super.key});

  @override
  ConsumerState<BiometricLockScreen> createState() => _BiometricLockScreenState();
}

class _BiometricLockScreenState extends ConsumerState<BiometricLockScreen> {
  BiometricKind _kind = BiometricKind.generic;
  bool _authenticating = false;
  bool _autoTried = false;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  Future<void> _setup() async {
    final svc = ref.read(biometricServiceProvider);
    final kind = await svc.biometricKind();
    if (!mounted) return;
    setState(() => _kind = kind);
    // Auto-prompt once when the screen appears.
    if (!_autoTried) {
      _autoTried = true;
      _unlock();
    }
  }

  Future<void> _unlock() async {
    if (_authenticating) return;
    setState(() => _authenticating = true);
    final svc = ref.read(biometricServiceProvider);
    final ok = await svc.authenticate(reason: 'افتح التطبيق ببصمتك');
    if (!mounted) return;
    setState(() => _authenticating = false);
    if (ok) {
      ref.read(biometricLockProvider.notifier).markUnlocked();
    }
  }

  Future<void> _useDifferentAccount() async {
    // Fully clear tokens + biometric so the user can sign in fresh.
    await ref.read(authControllerProvider.notifier).hardLogout();
  }

  IconData _icon() {
    switch (_kind) {
      case BiometricKind.face:
        return Icons.face_outlined;
      case BiometricKind.fingerprint:
      case BiometricKind.iris:
      case BiometricKind.generic:
        return Icons.fingerprint;
      case BiometricKind.none:
        return Icons.lock_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = _kind == BiometricKind.none
        ? 'فتح التطبيق'
        : 'افتح بـ ${_kind.arabicLabel}';
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(_icon(), size: 56, color: AppColors.primary),
              ),
              const SizedBox(height: 28),
              const Text(
                'نادي قضاة مجلس الدولة',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'التطبيق مُقفَل، استخدم بصمتك للدخول',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: Icon(_icon()),
                  label: Text(label),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _authenticating ? null : _unlock,
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _useDifferentAccount,
                child: const Text(
                  'الدخول بحساب مختلف',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
