import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/digits.dart';
import '../../../data/providers/providers.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../auth/auth_controller.dart';

class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _ctrls;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final m = ref.read(authControllerProvider).member;
    _ctrls = {
      'fullNameAr': TextEditingController(text: m?.fullNameAr ?? ''),
      'fullNameEn': TextEditingController(text: m?.fullNameEn ?? ''),
      'judicialRank': TextEditingController(text: m?.judicialRank ?? ''),
      'workPlace': TextEditingController(text: m?.workPlace ?? ''),
      'accountingUnit': TextEditingController(text: m?.accountingUnit ?? ''),
      'currentCourt': TextEditingController(text: m?.currentCourt ?? ''),
      'currentPosition': TextEditingController(text: m?.currentPosition ?? ''),
      'mobile': TextEditingController(text: m?.mobile ?? ''),
      'secondaryMobile': TextEditingController(text: m?.secondaryMobile ?? ''),
      'whatsapp': TextEditingController(text: m?.whatsapp ?? ''),
      'homePhone': TextEditingController(text: m?.homePhone ?? ''),
      'emailSecondary': TextEditingController(text: m?.emailSecondary ?? ''),
      'governorate': TextEditingController(text: m?.governorate ?? ''),
      'address': TextEditingController(text: m?.address ?? ''),
      'correspondenceAddress': TextEditingController(text: m?.correspondenceAddress ?? ''),
    };
  }

  bool _isPhoneField(String key) => const {
        'mobile',
        'secondaryMobile',
        'whatsapp',
        'homePhone',
      }.contains(key);

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      const requiredKeys = {
        'fullNameAr',
        'judicialRank',
        'currentCourt',
        'mobile',
        'whatsapp',
      };
      final data = <String, dynamic>{};
      for (final e in _ctrls.entries) {
        final raw = e.value.text.trim();
        final value = _isPhoneField(e.key) ? toEnglishDigits(raw) : raw;
        if (value.isEmpty && !requiredKeys.contains(e.key)) {
          data[e.key] = null;
        } else {
          data[e.key] = value;
        }
      }
      await ref.read(membersRepositoryProvider).updateMine(data);
      await ref.read(authControllerProvider.notifier).refreshMe();
      if (mounted) {
        AppSnackbar.success(context, 'تم حفظ التعديلات');
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context, 'فشل الحفظ، حاول مرة أخرى');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تعديل البيانات')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ..._ctrls.entries.map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: e.value,
                    keyboardType:
                        _isPhoneField(e.key) ? TextInputType.phone : null,
                    decoration: InputDecoration(
                      labelText: _label(e.key),
                      hintText: _hint(e.key),
                    ),
                    validator: _validatorFor(e.key),
                  ),
                )),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: Colors.white),
                    )
                  : const Text('حفظ التعديلات'),
            ),
          ],
        ),
      ),
    );
  }

  String _label(String key) {
    return const {
      'fullNameAr': 'الاسم بالكامل',
      'fullNameEn': 'اسم الشهرة',
      'judicialRank': 'الدرجة الوظيفية',
      'workPlace': 'جهة العمل',
      'accountingUnit': 'الوحدة الحسابية',
      'currentCourt': 'المحكمة الحالية',
      'currentPosition': 'المنصب الحالي',
      'mobile': 'رقم الهاتف',
      'secondaryMobile': 'رقم هاتف آخر',
      'whatsapp': 'رقم واتساب',
      'homePhone': 'تليفون المنزل',
      'emailSecondary': 'إيميل بديل',
      'governorate': 'المحافظة',
      'address': 'محل الإقامة',
      'correspondenceAddress': 'عنوان المراسلات',
    }[key] ??
        key;
  }

  String? _hint(String key) {
    return const {
      'fullNameAr': 'مثال: أحمد محمد علي حسن',
      'fullNameEn': 'الاسم اللي بيعرفك بيه الزملاء',
    }[key];
  }

  String? Function(String?)? _validatorFor(String key) {
    if (key == 'fullNameAr') {
      return (v) {
        if (v == null || v.trim().isEmpty) return 'مطلوب';
        final words =
            v.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
        if (words.length < 4) return 'الاسم لازم يكون رباعي';
        return null;
      };
    }
    const required = {
      'judicialRank',
      'workPlace',
      'accountingUnit',
      'currentCourt',
      'mobile',
      'whatsapp',
      'address',
    };
    if (required.contains(key)) {
      return (v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null;
    }
    return null;
  }
}
