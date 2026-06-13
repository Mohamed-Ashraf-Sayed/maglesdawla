import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/digits.dart';
import '../../../data/models/user.dart';
import '../../../data/providers/providers.dart';
import '../../../data/services/biometric_service.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;
  bool _canBiometricLogin = false;
  BiometricKind _biometricKind = BiometricKind.generic;
  bool _bioLoading = false;

  @override
  void initState() {
    super.initState();
    _checkBiometricAvailability();
  }

  Future<void> _checkBiometricAvailability() async {
    try {
      final bio = ref.read(biometricServiceProvider);
      final enabled = await bio.isEnabled();
      if (!enabled) return;
      final available = await bio.isAvailable();
      if (!available) return;
      final tokens = ref.read(tokenStorageProvider);
      final refresh = await tokens.getRefresh();
      if (refresh == null || refresh.isEmpty) return;
      final kind = await bio.biometricKind();
      if (!mounted) return;
      setState(() {
        _canBiometricLogin = true;
        _biometricKind = kind;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(authControllerProvider.notifier).login(
          toEnglishDigits(_emailCtrl.text.trim()),
          _passwordCtrl.text,
        );
    if (!ok || !mounted) return;
    // Only offer biometric to approved members — no point enabling it while
    // the account is still pending or rejected.
    final user = ref.read(authControllerProvider).user;
    if (user?.status == UserStatus.approved) {
      await _maybeOfferBiometric();
    }
    if (!mounted) return;
    context.go('/'); // router redirects to /awaiting if not yet approved
  }

  /// Show the one-time "Enable Face ID?" prompt after a fresh password login.
  Future<void> _maybeOfferBiometric() async {
    final svc = ref.read(biometricServiceProvider);
    try {
      if (await svc.wasPrompted()) return;
      if (!await svc.isAvailable()) {
        await svc.markPrompted();
        return;
      }
      if (await svc.isEnabled()) {
        await svc.markPrompted();
        return;
      }
      final kind = await svc.biometricKind();
      if (!mounted) return;
      final accepted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _BiometricOfferDialog(kind: kind),
      );
      await svc.markPrompted();
      if (accepted == true) {
        final ok =
            await svc.authenticate(reason: 'تأكيد تفعيل الدخول بالبصمة');
        if (ok) {
          await svc.setEnabled(true);
        }
      }
    } catch (_) {}
  }

  Future<void> _biometricLogin() async {
    if (_bioLoading) return;
    setState(() => _bioLoading = true);
    final ok =
        await ref.read(authControllerProvider.notifier).loginWithBiometric();
    if (!mounted) return;
    setState(() => _bioLoading = false);
    if (ok) {
      context.go('/');
    } else {
      AppSnackbar.error(context, 'تعذر الدخول بالبصمة، استخدم كلمة المرور');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 40),
                Center(
                  child: Image.asset(
                    'assets/images/logo.png',
                    height: 140,
                    width: 140,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 16),
                const Center(
                  child: Text(
                    'نادي قضاة مجلس الدولة',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(height: 8),
                const Center(
                  child: Text(
                    'دليل الأعضاء',
                    style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(height: 40),
                TextFormField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الرقم القومي',
                    prefixIcon: Icon(Icons.badge_outlined),
                    counterText: '',
                  ),
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  maxLength: 14,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'الحقل مطلوب';
                    final normalized = toEnglishDigits(v.trim());
                    if (!RegExp(r'^\d{14}$').hasMatch(normalized)) {
                      return 'الرقم القومي يجب أن يتكون من 14 رقمًا';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 6) ? 'كلمة المرور قصيرة' : null,
                ),
                if (state.error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      state.error!,
                      style: const TextStyle(color: AppColors.danger),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: state.loading ? null : _submit,
                  child: state.loading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                        )
                      : const Text('دخول'),
                ),
                if (_canBiometricLogin) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: (_bioLoading || state.loading) ? null : _biometricLogin,
                    icon: Icon(
                      _biometricKind == BiometricKind.face
                          ? Icons.face_outlined
                          : Icons.fingerprint,
                    ),
                    label: _bioLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text('الدخول بـ ${_biometricKind.arabicLabel}'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => context.push('/register'),
                  child: const Text('عضو جديد؟ سجّل هنا'),
                ),
                TextButton(
                  onPressed: () => context.push('/forgot-password'),
                  child: const Text(
                    'نسيت كلمة المرور؟',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BiometricOfferDialog extends StatelessWidget {
  final BiometricKind kind;
  const _BiometricOfferDialog({required this.kind});

  @override
  Widget build(BuildContext context) {
    final isFace = kind == BiometricKind.face;
    final label = kind.arabicLabel.isEmpty ? 'البصمة' : kind.arabicLabel;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isFace ? Icons.face_outlined : Icons.fingerprint,
                size: 44,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'دخول أسرع بـ $label',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'فعّل البصمة ولن تحتاج إلى كتابة الرقم القومي وكلمة المرور مرة أخرى',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: Icon(isFace ? Icons.face_outlined : Icons.fingerprint),
                label: Text('فعّل $label'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => Navigator.pop(context, true),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text(
                'ليس الآن',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
