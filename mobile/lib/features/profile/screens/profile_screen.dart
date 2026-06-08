import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/providers/providers.dart';
import '../../../data/services/biometric_service.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/image_source_sheet.dart';
import '../../../shared/widgets/member_avatar.dart';
import '../../auth/auth_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _uploading = false;
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  BiometricKind _biometricKind = BiometricKind.none;

  @override
  void initState() {
    super.initState();
    _loadBiometric();
  }

  Future<void> _loadBiometric() async {
    final svc = ref.read(biometricServiceProvider);
    final available = await svc.isAvailable();
    final kind = available ? await svc.biometricKind() : BiometricKind.none;
    final enabled = await svc.isEnabled();
    if (!mounted) return;
    setState(() {
      _biometricAvailable = available;
      _biometricKind = kind;
      _biometricEnabled = enabled;
    });
  }

  Future<void> _toggleBiometric(bool value) async {
    final svc = ref.read(biometricServiceProvider);
    if (value) {
      // Require biometric verification before enabling.
      final ok = await svc.authenticate(reason: 'تأكيد تفعيل القفل');
      if (!ok) return;
    }
    await svc.setEnabled(value);
    if (!mounted) return;
    setState(() => _biometricEnabled = value);
    AppSnackbar.success(
      context,
      value ? 'تم تفعيل القفل' : 'تم إيقاف القفل',
    );
  }

  Future<void> _pickPhoto() async {
    final file = await pickImageWithSource(
      context,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (file == null) return;
    setState(() => _uploading = true);
    try {
      await ref.read(membersRepositoryProvider).uploadPhoto(file.path);
      await ref.read(authControllerProvider.notifier).refreshMe();
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final m = state.member;
    return Scaffold(
      appBar: AppBar(
        title: const Text('بروفايلي'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/profile/edit'),
          ),
        ],
      ),
      body: m == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Stack(
                    children: [
                      MemberAvatar(photoUrl: m.photoUrl, name: m.fullNameAr, radius: 56),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: _uploading ? null : _pickPhoto,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: _uploading
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.camera_alt, size: 18, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(m.fullNameAr,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  Text(m.judicialRank,
                      style: const TextStyle(color: AppColors.primary, fontSize: 16)),
                  Text(m.currentCourt,
                      style: const TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 24),
                  if (state.user?.isAdmin == true)
                    _menuTile(
                      Icons.admin_panel_settings_outlined,
                      'لوحة الإدارة',
                      () => context.push('/admin'),
                      color: AppColors.accent,
                    ),
                  if (state.user?.isEditor != true) ...[
                    _menuTile(
                      Icons.account_tree_outlined,
                      'مجلس الإدارة',
                      () => context.push('/board'),
                    ),
                    _menuTile(
                      Icons.feedback_outlined,
                      'الاقتراحات والشكاوى',
                      () => context.push('/suggestions'),
                    ),
                  ],
                  _biometricTile(),
                  _menuTile(
                    Icons.policy_outlined,
                    'سياسة الخصوصية',
                    () => context.push('/legal/privacy'),
                  ),
                  _menuTile(
                    Icons.description_outlined,
                    'شروط الاستخدام',
                    () => context.push('/legal/terms'),
                  ),
                  _menuTile(
                    Icons.logout,
                    'تسجيل خروج',
                    () async {
                      await ref.read(authControllerProvider.notifier).logout();
                      if (context.mounted) context.go('/login');
                    },
                    color: AppColors.danger,
                  ),
                  _menuTile(
                    Icons.delete_forever_outlined,
                    'حذف الحساب',
                    () => context.push('/delete-account'),
                    color: AppColors.danger,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _biometricTile() {
    final isFace = _biometricKind == BiometricKind.face;
    final label = _biometricKind == BiometricKind.none
        ? 'تأمين التطبيق ببصمة الجهاز'
        : 'الدخول بـ ${_biometricKind.arabicLabel}';
    final subtitle = _biometricAvailable
        ? 'يقفل التطبيق ويطلب البصمة عند فتحه'
        : 'فعّل Face ID أو البصمة من إعدادات الجهاز أولاً';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: SwitchListTile(
        secondary: Icon(
          isFace ? Icons.face_outlined : Icons.fingerprint,
          color: _biometricAvailable
              ? AppColors.primary
              : AppColors.textSecondary,
        ),
        title: Text(label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: _biometricAvailable
                  ? AppColors.textPrimary
                  : AppColors.textSecondary,
            )),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
        value: _biometricEnabled,
        onChanged: _biometricAvailable ? _toggleBiometric : null,
        activeThumbColor: AppColors.primary,
      ),
    );
  }

  Widget _menuTile(IconData icon, String label, VoidCallback onTap, {Color? color}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: color ?? AppColors.primary),
        title: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
        trailing: const Icon(Icons.chevron_left),
        onTap: onTap,
      ),
    );
  }
}
