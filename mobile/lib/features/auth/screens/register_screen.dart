import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/digits.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/image_source_sheet.dart';
import '../auth_controller.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ctrls = <String, TextEditingController>{
    'nationalId': TextEditingController(),
    'password': TextEditingController(),
    'fullNameAr': TextEditingController(),
    'fullNameEn': TextEditingController(),
    'judicialRank': TextEditingController(),
    'workPlace': TextEditingController(),
    'accountingUnit': TextEditingController(),
    'mobile': TextEditingController(),
    'secondaryMobile': TextEditingController(),
    'homePhone': TextEditingController(),
    'whatsapp': TextEditingController(),
    'address': TextEditingController(),
    'correspondenceAddress': TextEditingController(),
    'governorate': TextEditingController(),
  };

  File? _idFront;
  File? _idBack;
  File? _membershipCard;
  File? _profilePhoto;
  bool _showPassword = false;

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage(String which) async {
    final file = await pickImageWithSource(
      context,
      maxWidth: 2000,
      imageQuality: 85,
    );
    if (file == null) return;
    setState(() {
      if (which == 'idFront') _idFront = File(file.path);
      if (which == 'idBack') _idBack = File(file.path);
      if (which == 'card') _membershipCard = File(file.path);
      if (which == 'profile') _profilePhoto = File(file.path);
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_idFront == null || _idBack == null) {
      AppSnackbar.warning(context, 'لازم ترفع صورة وش وضهر البطاقة');
      return;
    }
    final body = <String, dynamic>{
      for (final e in _ctrls.entries)
        if (e.value.text.trim().isNotEmpty)
          e.key: _isPhoneOrIdField(e.key)
              ? toEnglishDigits(e.value.text.trim())
              : e.value.text.trim(),
    };
    // workPlace doubles as currentCourt for backwards compat with backend
    if (body['workPlace'] != null) {
      body['currentCourt'] = body['workPlace'];
    }
    final ok = await ref.read(authControllerProvider.notifier).register(
          body,
          idFrontPath: _idFront!.path,
          idBackPath: _idBack!.path,
          membershipCardPath: _membershipCard?.path,
          profilePhotoPath: _profilePhoto?.path,
        );
    if (ok && mounted) context.go('/awaiting');
  }

  Widget _imagePickerTile(String label, File? file, String which, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _pickImage(which),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: file != null
                ? AppColors.primary.withValues(alpha: 0.05)
                : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: file != null
                  ? AppColors.primary.withValues(alpha: 0.3)
                  : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              file != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(file, width: 60, height: 60, fit: BoxFit.cover),
                    )
                  : Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.add_photo_alternate_outlined,
                          color: AppColors.primary),
                    ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          label,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                        if (required)
                          const Text(' *', style: TextStyle(color: Colors.red, fontSize: 13)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      file != null ? 'تم الاختيار - اضغط للتغيير' : 'اضغط لرفع الصورة',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (file != null)
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () {
                    setState(() {
                      if (which == 'idFront') _idFront = null;
                      if (which == 'idBack') _idBack = null;
                      if (which == 'card') _membershipCard = null;
                    });
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    String key,
    String label, {
    bool required = false,
    TextInputType? keyboard,
    bool obscure = false,
    String? Function(String?)? validator,
    String? hint,
    int? maxLength,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _ctrls[key],
        obscureText: obscure && !_showPassword,
        keyboardType: keyboard,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          counterText: '',
          suffixIcon: obscure
              ? IconButton(
                  icon: Icon(
                    _showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                )
              : null,
        ),
        validator: validator ??
            (required
                ? (v) => (v == null || v.trim().isEmpty) ? 'الحقل مطلوب' : null
                : null),
      ),
    );
  }

  bool _isPhoneOrIdField(String key) => const {
        'nationalId',
        'mobile',
        'secondaryMobile',
        'homePhone',
        'whatsapp',
      }.contains(key);

  String? _validateFullName(String? v) {
    if (v == null || v.trim().isEmpty) return 'الحقل مطلوب';
    final words = v.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.length < 4) return 'الاسم لازم يكون رباعي (4 أسماء على الأقل)';
    return null;
  }

  // Mirrors the server password rules so the user is told immediately
  // instead of failing after uploading all the documents.
  String? _validatePassword(String? v) {
    if (v == null || v.isEmpty) return 'الحقل مطلوب';
    if (v.length < 8) return 'كلمة المرور لازم 8 حروف على الأقل';
    if (!RegExp(r'[a-zA-Z]').hasMatch(v)) return 'لازم تحتوي على حرف إنجليزي';
    if (!RegExp(r'\d').hasMatch(v)) return 'لازم تحتوي على رقم';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('تسجيل عضوية جديدة')),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Column(
                    children: [
                      InkWell(
                        onTap: () => _pickImage('profile'),
                        borderRadius: BorderRadius.circular(60),
                        child: Stack(
                          alignment: Alignment.bottomLeft,
                          children: [
                            CircleAvatar(
                              radius: 50,
                              backgroundColor:
                                  AppColors.primary.withValues(alpha: 0.08),
                              backgroundImage: _profilePhoto != null
                                  ? FileImage(_profilePhoto!)
                                  : null,
                              child: _profilePhoto == null
                                  ? const Icon(
                                      Icons.person,
                                      size: 48,
                                      color: AppColors.primary,
                                    )
                                  : null,
                            ),
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Icon(
                                Icons.camera_alt,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _profilePhoto == null
                            ? 'صورة شخصية (اختياري)'
                            : 'تم اختيار الصورة',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _section('البيانات الأساسية'),
                _field(
                  'fullNameAr',
                  'الاسم بالكامل',
                  required: true,
                  validator: _validateFullName,
                  hint: 'مثال: أحمد محمد علي حسن',
                ),
                _field(
                  'fullNameEn',
                  'اسم الشهرة',
                  required: true,
                  hint: 'الاسم اللي بتُعرف بيه',
                ),
                _section('بيانات الدخول'),
                _field(
                  'nationalId',
                  'الرقم القومي',
                  required: true,
                  keyboard: TextInputType.number,
                  hint: '14 رقم',
                  maxLength: 14,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'الحقل مطلوب';
                    final normalized = toEnglishDigits(v.trim());
                    if (!RegExp(r'^\d{14}$').hasMatch(normalized)) {
                      return 'الرقم القومي لازم يكون 14 رقم';
                    }
                    return null;
                  },
                ),
                _field(
                  'password',
                  'كلمة المرور',
                  required: true,
                  obscure: true,
                  validator: _validatePassword,
                  hint: '8 حروف على الأقل، تحتوي على حرف ورقم',
                ),
                _section('البيانات الوظيفية'),
                _field('judicialRank', 'الدرجة الوظيفية', required: true, hint: 'مثال: مستشار'),
                _field('workPlace', 'جهة العمل', required: true, hint: 'مثال: محكمة القضاء الإداري'),
                _field('accountingUnit', 'الوحدة الحسابية التابع لها', required: true),
                _section('بيانات التواصل'),
                _field('mobile', 'رقم الهاتف', required: true, keyboard: TextInputType.phone),
                _field('secondaryMobile', 'رقم هاتف آخر (اختياري)', keyboard: TextInputType.phone),
                _field('whatsapp', 'رقم واتساب', required: true, keyboard: TextInputType.phone),
                _field('homePhone', 'رقم تليفون المنزل (اختياري)', keyboard: TextInputType.phone),
                _section('بيانات الإقامة'),
                _field('governorate', 'المحافظة'),
                _field('address', 'محل الإقامة (تفصيلاً)', required: true, hint: 'الشارع، المدينة، رقم العقار'),
                _field('correspondenceAddress', 'عنوان المراسلات', hint: 'لو يختلف عن محل الإقامة'),
                _section('صور المستندات'),
                _imagePickerTile('صورة وش البطاقة', _idFront, 'idFront', required: true),
                _imagePickerTile('صورة ضهر البطاقة', _idBack, 'idBack', required: true),
                _imagePickerTile('صورة الكارنيه (اختياري)', _membershipCard, 'card'),
                if (state.error != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(state.error!, style: const TextStyle(color: AppColors.danger)),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: state.loading ? null : _submit,
                  child: state.loading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                        )
                      : const Text('تسجيل الطلب'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'الطلب هيتراجع من إدارة النادي قبل التفعيل',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'بالتسجيل، أنت توافق على ',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                    InkWell(
                      onTap: () => context.push('/legal/terms'),
                      child: const Text(
                        'شروط الاستخدام',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.primary,
                          decoration: TextDecoration.underline,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Text(
                      ' و ',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                    InkWell(
                      onTap: () => context.push('/legal/privacy'),
                      child: const Text(
                        'سياسة الخصوصية',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.primary,
                          decoration: TextDecoration.underline,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
      );
}
